"""Offline regressions for DB catalog projection, content revisions, and cache age."""

import asyncio
from copy import deepcopy
from decimal import Decimal
from types import SimpleNamespace
from typing import Any, cast
from unittest.mock import AsyncMock
from uuid import UUID

import pytest
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.sql.elements import TextClause

from AI.catalog import snapshot as snapshot_module
from AI.catalog.errors import CatalogNotLoadedError
from AI.catalog.importer import transform_masters
from AI.catalog.snapshot import (
    get_catalog_snapshot,
    invalidate_catalog_snapshot,
    load_snapshot,
    warm_up,
)
from src.model.enum_model import MeasurementUnit


class _Rows:
    def __init__(self, rows: list[Any]) -> None:
        self.rows = rows

    def one(self) -> Any:
        return self.rows[0]

    def scalars(self) -> "_Rows":
        return self

    def all(self) -> list[SimpleNamespace]:
        return self.rows


class _CatalogSession:
    """Return local ORM-shaped rows without opening a database connection."""

    def __init__(self, rows: dict[str, list[SimpleNamespace]]) -> None:
        self.rows = rows
        self.queries: list[str] = []

    async def execute(self, statement: Any) -> _Rows:
        if isinstance(statement, TextClause):
            self.queries.append("fingerprint")
            await asyncio.sleep(0)
            return _Rows([(len(self.rows["RecipeModel"]), hash(repr(self.rows)))])
        entity = statement.column_descriptions[0]["entity"].__name__
        self.queries.append(entity)
        await asyncio.sleep(0)
        return _Rows(self.rows[entity])

    def as_async_session(self) -> AsyncSession:
        return cast(AsyncSession, self)


@pytest.fixture(autouse=True)
def isolated_snapshot_cache(monkeypatch: pytest.MonkeyPatch):
    invalidate_catalog_snapshot()
    monkeypatch.setattr(snapshot_module, "_SNAPSHOT_LOCK", asyncio.Lock())
    yield
    invalidate_catalog_snapshot()


@pytest.fixture
def clock(monkeypatch: pytest.MonkeyPatch) -> list[float]:
    now = [1000.0]
    monkeypatch.setattr(snapshot_module, "monotonic", lambda: now[0])
    return now


@pytest.fixture
def catalog_rows() -> dict[str, list[SimpleNamespace]]:
    recipe_id = UUID(int=101)
    master_id = UUID(int=301)
    return {
        "RecipeModel": [
            SimpleNamespace(
                id=recipe_id,
                name="Canh rau",
                source_platform="internal",
                source_url="",
                default_servings=Decimal(4),
                estimated_cooking_minutes=20,
                total_calories=Decimal(160),
                total_protein_g=Decimal(12),
                total_fat_g=Decimal(5),
                total_carbs_g=Decimal(15),
                total_sugar_g=Decimal(2),
                ai_features={
                    "name": "Canh rau",
                    "total_calories": 160,
                    "dish_type": "Soup",
                },
            )
        ],
        "RecipeIngredientModel": [
            SimpleNamespace(
                id=UUID(int=201),
                recipe_id=recipe_id,
                master_ingredient_id=master_id,
                required_quantity=Decimal(100),
                unit=MeasurementUnit.GRAM,
                is_optional=False,
                ai_attributes={
                    "required_quantity": "100",
                    "unit": "GRAM",
                    "master_ingredient_code": "RAU001",
                    "estimated_weight_g": "100",
                },
            )
        ],
        "MasterIngredientModel": [
            SimpleNamespace(
                id=master_id,
                source_code="RAU001",
                category=SimpleNamespace(name="Rau"),
                name="Rau cải",
                calories=Decimal("23.5"),
                protein_g=Decimal("2.3"),
                fat_g=Decimal("0.4"),
                carbs_g=Decimal("3.1"),
                sugar_g=None,
                sodium_mg=Decimal(0),
                other_nutrients={"aliases": "cải xanh", "fiber_g": 1.5},
            )
        ],
        "IngredientAliasModel": [
            SimpleNamespace(
                id=UUID(int=401),
                master_ingredient_id=master_id,
                alias="rau xanh",
            )
        ],
    }


@pytest.mark.anyio
async def test_db_snapshot_restores_imported_primary_nutrients(catalog_rows) -> None:
    imported = transform_masters(
        [
            {
                "code": "RAU001",
                "name_vi": "Rau cải",
                "category_vi": "Rau",
                "energy_kcal": "23.5",
                "protein_g": "2.3",
                "fat_g": "0.4",
                "carbs_g": "3.1",
                "sugar_g": "",
                "sodium_mg": "0",
                "fiber_g": "1.5",
                "aliases": "cải xanh",
            },
        ],
        {"Rau": UUID(int=501)},
    )[0]
    catalog_rows["MasterIngredientModel"] = [SimpleNamespace(**imported, category=SimpleNamespace(name="Rau"))]
    catalog_rows["RecipeIngredientModel"][0].master_ingredient_id = imported["id"]
    catalog_rows["IngredientAliasModel"][0].master_ingredient_id = imported["id"]

    snapshot = await load_snapshot(_CatalogSession(catalog_rows).as_async_session())
    master = snapshot.master_by_code["RAU001"]
    assert master["energy_kcal"] == 23.5
    assert master["protein_g"] == 2.3
    assert master["fat_g"] == 0.4
    assert master["carbs_g"] == 3.1
    assert master["sugar_g"] is None
    assert master["sodium_mg"] == 0.0
    assert master["fiber_g"] == 1.5
    assert master["aliases"] == "cải xanh;rau xanh"


@pytest.mark.anyio
async def test_master_metadata_cannot_replace_authoritative_fields(
    catalog_rows,
) -> None:
    master = catalog_rows["MasterIngredientModel"][0]
    master.other_nutrients = {
        "id": "forged-id",
        "code": "FORGED",
        "name_vi": "Forged name",
        "energy_kcal": 999,
        "protein_g": 999,
        "fat_g": 999,
        "carbs_g": 999,
        "sugar_g": 999,
        "sodium_mg": 999,
        "aliases": "cải xanh",
    }
    snapshot = await load_snapshot(_CatalogSession(catalog_rows).as_async_session())
    row = snapshot.master_by_code["RAU001"]
    assert row["id"] == str(master.id)
    assert row["code"] == "RAU001"
    assert row["name_vi"] == "Rau cải"
    assert row["energy_kcal"] == 23.5
    assert row["protein_g"] == 2.3
    assert row["fat_g"] == 0.4
    assert row["carbs_g"] == 3.1
    assert row["sugar_g"] is None
    assert row["sodium_mg"] == 0.0
    assert row["aliases"] == "cải xanh;rau xanh"

    master.source_code = None
    snapshot = await load_snapshot(_CatalogSession(catalog_rows).as_async_session())
    assert snapshot.master_rows[0]["code"] == ""
    assert "FORGED" not in snapshot.master_by_code


@pytest.mark.anyio
async def test_snapshot_keeps_canonical_and_culinary_display_quantities(
    catalog_rows,
) -> None:
    ingredient = catalog_rows["RecipeIngredientModel"][0]
    ingredient.required_quantity = Decimal(150)
    ingredient.unit = MeasurementUnit.GRAM
    ingredient.display_quantity = Decimal(2)
    ingredient.display_unit = "quả"
    ingredient.ai_attributes["required_quantity"] = "1"
    snapshot = await load_snapshot(_CatalogSession(catalog_rows).as_async_session())
    row = snapshot.ingredients[0]
    assert row["required_quantity"] == 150
    assert row["unit"] == "GRAM"
    assert row["display_quantity"] == 2
    assert row["display_unit"] == "quả"


@pytest.mark.anyio
@pytest.mark.parametrize(("allergen", "master_name"), [
    ("fish", "Cá hố"),
    ("sesame", "Mè trắng"),
])
async def test_db_master_name_is_used_to_block_known_allergen(catalog_rows, allergen, master_name) -> None:
    from AI.recommendation.scenario_rules import candidate_is_safe

    catalog_rows["MasterIngredientModel"][0].name = master_name
    catalog_rows["RecipeIngredientModel"][0].ai_attributes.update({
        "cleaned_name": "nguyên liệu",
        "master_ingredient_name": "không rõ",
    })
    snapshot = await load_snapshot(_CatalogSession(catalog_rows).as_async_session())
    row = snapshot.ingredients[0]
    assert row["master_ingredient_name"] == master_name
    decisions = []
    assert not candidate_is_safe(snapshot.recipes[0], [row], {}, {"allergies": [allergen]}, decisions)
    assert decisions[0].status == "CONFLICT"
    assert decisions[0].ingredient_text == master_name


@pytest.mark.anyio
async def test_db_primary_edits_override_stale_metadata_and_change_revision(
    catalog_rows,
) -> None:
    session = _CatalogSession(catalog_rows).as_async_session()
    before = await load_snapshot(session)
    recipe = catalog_rows["RecipeModel"][0]
    ingredient = catalog_rows["RecipeIngredientModel"][0]
    recipe.name = "Canh rau mới"
    recipe.total_calories = Decimal(240)
    ingredient.required_quantity = Decimal(150)
    ingredient.unit = MeasurementUnit.OTHER

    after = await load_snapshot(session)
    assert after.recipes[0]["name"] == "Canh rau mới"
    assert after.recipes[0]["total_calories"] == 240.0
    assert after.ingredients[0]["required_quantity"] == 150.0
    assert after.ingredients[0]["unit"] == MeasurementUnit.OTHER.value
    assert after.revision != before.revision


@pytest.mark.anyio
@pytest.mark.parametrize(
    ("entity", "field", "value"),
    [
        ("RecipeModel", "name", "New dish name"),
        ("RecipeModel", "default_servings", Decimal(2)),
        ("RecipeModel", "estimated_cooking_minutes", 40),
        ("RecipeModel", "source_url", "local-reference"),
        ("RecipeModel", "total_calories", Decimal(300)),
        ("RecipeModel", "total_protein_g", Decimal(18)),
        ("RecipeModel", "total_fat_g", Decimal(8)),
        ("RecipeModel", "total_carbs_g", Decimal(25)),
        ("RecipeModel", "total_sugar_g", Decimal(6)),
        ("RecipeIngredientModel", "required_quantity", Decimal(250)),
        ("RecipeIngredientModel", "unit", MeasurementUnit.OTHER),
        ("RecipeIngredientModel", "ai_attributes", {"estimated_weight_g": "250"}),
        ("MasterIngredientModel", "name", "New master name"),
        ("MasterIngredientModel", "source_code", "RAU002"),
        ("MasterIngredientModel", "calories", Decimal(42)),
        ("MasterIngredientModel", "protein_g", Decimal(4)),
        ("MasterIngredientModel", "fat_g", Decimal(2)),
        ("MasterIngredientModel", "carbs_g", Decimal(10)),
        ("MasterIngredientModel", "sugar_g", Decimal(0)),
        ("MasterIngredientModel", "sodium_mg", Decimal(5)),
        (
            "MasterIngredientModel",
            "other_nutrients",
            {"aliases": "new alias", "fiber_g": 1.5},
        ),
        (
            "MasterIngredientModel",
            "other_nutrients",
            {"aliases": "cải xanh", "fiber_g": 3},
        ),
        ("IngredientAliasModel", "alias", "new database alias"),
    ],
)
async def test_revision_tracks_semantic_snapshot_changes(
    catalog_rows, entity, field, value
) -> None:
    session = _CatalogSession(catalog_rows).as_async_session()
    before = await load_snapshot(session)
    setattr(catalog_rows[entity][0], field, value)
    after = await load_snapshot(session)
    assert after.revision != before.revision


@pytest.mark.anyio
async def test_revision_is_independent_of_row_and_json_key_order(catalog_rows) -> None:
    for rows in catalog_rows.values():
        second = deepcopy(rows[0])
        second.id = UUID(int=second.id.int + 1000)
        rows.append(second)
    catalog_rows["IngredientAliasModel"][1].alias = "another alias"
    catalog_rows["RecipeModel"][0].ai_features["nested"] = {"a": 1, "b": 2}
    before = await load_snapshot(_CatalogSession(catalog_rows).as_async_session())

    reordered = {
        entity: list(reversed(deepcopy(rows))) for entity, rows in catalog_rows.items()
    }
    for rows in reordered.values():
        for row in rows:
            for field in ("ai_features", "ai_attributes", "other_nutrients"):
                if hasattr(row, field):
                    setattr(
                        row, field, dict(reversed(list(getattr(row, field).items())))
                    )
    reordered["RecipeModel"][1].ai_features["nested"] = {"b": 2, "a": 1}
    after = await load_snapshot(_CatalogSession(reordered).as_async_session())
    assert after.revision == before.revision


@pytest.mark.anyio
async def test_cached_snapshot_refreshes_at_sixty_seconds(catalog_rows, clock) -> None:
    session = _CatalogSession(catalog_rows)
    before = await get_catalog_snapshot(session.as_async_session())
    catalog_rows["RecipeModel"][0].name = "Updated by another process"
    clock[0] += 59.999
    assert await get_catalog_snapshot(session.as_async_session()) is before
    assert before.recipes[0]["name"] == "Canh rau"
    assert len(session.queries) == 5

    clock[0] = 1060.0
    after = await get_catalog_snapshot(session.as_async_session())
    assert after is not before
    assert after.recipes[0]["name"] == "Updated by another process"
    assert after.revision != before.revision
    assert len(session.queries) == 10
    assert await get_catalog_snapshot(session.as_async_session()) is after
    assert len(session.queries) == 10

    clock[0] += 600
    assert await get_catalog_snapshot() is after
    assert len(session.queries) == 10


@pytest.mark.anyio
async def test_expired_concurrent_requests_share_one_refresh(
    catalog_rows, clock
) -> None:
    session = _CatalogSession(catalog_rows)
    before = await get_catalog_snapshot(session.as_async_session())
    clock[0] += 60
    catalog_rows["MasterIngredientModel"][0].protein_g = Decimal(9)
    snapshots = await asyncio.gather(
        *[get_catalog_snapshot(session.as_async_session()) for _ in range(5)]
    )
    assert all(snapshot is snapshots[0] for snapshot in snapshots)
    assert snapshots[0] is not before
    assert snapshots[0].master_by_code["RAU001"]["protein_g"] == 9.0
    assert snapshots[0].revision != before.revision
    assert len(session.queries) == 10


@pytest.mark.anyio
async def test_refresh_failure_propagates_without_renewing_age(
    catalog_rows, clock, monkeypatch
) -> None:
    session = _CatalogSession(catalog_rows).as_async_session()
    before = await get_catalog_snapshot(session)
    clock[0] += 60
    catalog_rows["RecipeModel"][0].name = "Changed so a reload is required"
    failing_loader = AsyncMock(side_effect=RuntimeError("catalog refresh failed"))
    monkeypatch.setattr(snapshot_module, "load_snapshot", failing_loader)
    for _ in range(2):
        with pytest.raises(RuntimeError):
            await get_catalog_snapshot(session)
    assert failing_loader.await_count == 2
    assert await get_catalog_snapshot() is before


@pytest.mark.anyio
async def test_empty_catalog_refresh_is_not_hidden(catalog_rows, clock) -> None:
    session = _CatalogSession(catalog_rows).as_async_session()
    await get_catalog_snapshot(session)
    catalog_rows["RecipeModel"].clear()
    clock[0] += 60
    with pytest.raises(CatalogNotLoadedError):
        await get_catalog_snapshot(session)


@pytest.mark.anyio
async def test_warmup_sets_age_and_invalidation_clears_it(catalog_rows, clock) -> None:
    session = _CatalogSession(catalog_rows)
    await warm_up(session.as_async_session())
    warmed = await get_catalog_snapshot()
    clock[0] += 59
    assert await get_catalog_snapshot(session.as_async_session()) is warmed
    assert len(session.queries) == 5
    clock[0] += 1
    assert await get_catalog_snapshot(session.as_async_session()) is warmed
    assert len(session.queries) == 6

    invalidate_catalog_snapshot()
    with pytest.raises(CatalogNotLoadedError):
        await get_catalog_snapshot()
    assert await get_catalog_snapshot(session.as_async_session()) is not warmed
    assert len(session.queries) == 11


@pytest.mark.anyio
async def test_snapshot_refresh_skips_reload_when_fingerprint_unchanged(
    catalog_rows, clock
) -> None:
    session = _CatalogSession(catalog_rows)
    first = await get_catalog_snapshot(session.as_async_session())
    clock[0] += 61
    assert await get_catalog_snapshot(session.as_async_session()) is first
    assert session.queries[5:] == ["fingerprint"]
    clock[0] += 30
    assert await get_catalog_snapshot(session.as_async_session()) is first
    assert len(session.queries) == 6


@pytest.mark.anyio
async def test_snapshot_refresh_reloads_when_fingerprint_changes(
    catalog_rows, clock
) -> None:
    session = _CatalogSession(catalog_rows)
    first = await get_catalog_snapshot(session.as_async_session())
    catalog_rows["IngredientAliasModel"][0].alias = "rau tươi"
    clock[0] += 61
    second = await get_catalog_snapshot(session.as_async_session())
    assert second is not first
    assert session.queries[5] == "fingerprint"
    assert len(session.queries) == 10


@pytest.mark.anyio
async def test_fingerprint_failure_propagates_without_renewing_age(
    catalog_rows, clock, monkeypatch
) -> None:
    session = _CatalogSession(catalog_rows).as_async_session()
    before = await get_catalog_snapshot(session)
    clock[0] += 60
    failing = AsyncMock(side_effect=RuntimeError("fingerprint failed"))
    monkeypatch.setattr(snapshot_module, "catalog_fingerprint", failing)
    for _ in range(2):
        with pytest.raises(RuntimeError):
            await get_catalog_snapshot(session)
    assert failing.await_count == 2
    assert await get_catalog_snapshot() is before


@pytest.mark.anyio
async def test_missing_primary_nutrients_remain_unknown(catalog_rows) -> None:
    recipe = catalog_rows["RecipeModel"][0]
    master = catalog_rows["MasterIngredientModel"][0]
    for field in (
        "total_calories",
        "total_protein_g",
        "total_fat_g",
        "total_carbs_g",
        "total_sugar_g",
    ):
        delattr(recipe, field)
    for field in ("calories", "protein_g", "fat_g", "carbs_g", "sugar_g", "sodium_mg"):
        delattr(master, field)
    snapshot = await load_snapshot(_CatalogSession(catalog_rows).as_async_session())
    assert snapshot.recipes[0]["total_calories"] is None
    assert snapshot.recipes[0]["total_protein_g"] is None
    assert snapshot.master_by_code["RAU001"]["energy_kcal"] is None
    assert snapshot.master_by_code["RAU001"]["protein_g"] is None
    assert snapshot.master_by_code["RAU001"]["sodium_mg"] is None


@pytest.mark.anyio
async def test_warm_up_stays_lazy_when_catalog_is_empty(catalog_rows, clock) -> None:
    catalog_rows["RecipeModel"].clear()
    session = _CatalogSession(catalog_rows)
    await warm_up(session.as_async_session())
    assert snapshot_module._SNAPSHOT_CACHE is None
    assert snapshot_module._SNAPSHOT_FINGERPRINT is None
    with pytest.raises(CatalogNotLoadedError):
        await get_catalog_snapshot()
