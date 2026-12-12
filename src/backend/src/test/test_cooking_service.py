# pylint: disable=duplicate-code
"""Unit tests for the read-only cooking preview service."""

from __future__ import annotations

from contextlib import nullcontext
from dataclasses import dataclass, field
from datetime import UTC, date, datetime, timedelta
from typing import cast
from uuid import UUID

import pytest
from sqlalchemy.ext.asyncio import AsyncSession

from src.model.enum_model import (
    ExpirationSource,
    InventoryBatchStatus,
    InventoryBatchType,
    InventorySource,
    MealPlanItemStatus,
    MealSlot,
    MeasurementUnit,
    StorageMode,
)
from src.model.inventory_batch_model import InventoryBatchModel
from src.model.master_ingredient_model import MasterIngredientModel
from src.model.meal_plan_item_model import MealPlanItemModel
from src.model.recipe_ingredient_model import RecipeIngredientModel
from src.model.recipe_model import RecipeModel
from src.module.cooking.cooking_dto import (
    CookingPreviewRequestDTO,
    RecipeAvailabilityRequestDTO,
)
from src.module.cooking.cooking_helper import MealPlanItemNotFoundError
from src.module.cooking.cooking_service import CookingService
from src.service.fefo_service import FEFOService

USER_ID = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5a011")
RECIPE_ID = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5a012")
RECIPE_INGREDIENT_ID = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5a013")
INGREDIENT_ID = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5a014")
CATEGORY_ID = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5a015")
BATCH_ID = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5a016")
MEAL_PLAN_ID = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5a017")
MEAL_PLAN_ITEM_ID = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5a018")


@dataclass
class FakeRecipeResult:
    """Expose the scalar recipe result consumed by CookingService."""

    recipe: MealPlanItemModel | RecipeModel | dict[str, object] | None

    def scalar_one_or_none(
        self,
    ) -> MealPlanItemModel | RecipeModel | dict[str, object] | None:
        """Return the configured recipe result."""
        return self.recipe


@dataclass
class FakeIngredientResult:
    """Expose joined recipe-ingredient rows consumed by CookingService."""

    rows: list[tuple[RecipeIngredientModel, MasterIngredientModel]]

    def tuples(self) -> FakeIngredientResult:
        """Return the tuple-shaped result wrapper."""
        return self

    def all(self) -> list[tuple[RecipeIngredientModel, MasterIngredientModel]]:
        """Return all configured joined rows."""
        return self.rows


@dataclass
class FakeBatchResult:
    """Expose inventory batch rows consumed by CookingService."""

    batches: list[InventoryBatchModel]

    def scalars(self) -> FakeBatchResult:
        """Return the scalar-shaped result wrapper."""
        return self

    def all(self) -> list[InventoryBatchModel]:
        """Return all configured inventory batches."""
        return self.batches


@dataclass
class FakeDatabaseSession:
    """Read-only subset of AsyncSession used by cooking preview unit tests."""

    results: list[FakeRecipeResult | FakeIngredientResult | FakeBatchResult]
    execution_count: int = 0
    rollback_count: int = 0
    write_method_called: bool = field(default=False)
    statements: list[object] = field(default_factory=list)
    no_autoflush = nullcontext()

    async def execute(
        self,
        _statement: object,
    ) -> FakeRecipeResult | FakeIngredientResult | FakeBatchResult:
        """Return queued query results in the service query order."""
        self.statements.append(_statement)
        self.execution_count += 1
        return self.results.pop(0)

    async def rollback(self) -> None:
        """Record rollback calls made only after a database failure."""
        self.rollback_count += 1

    def add(self, _record: object) -> None:
        """Record an unexpected write attempt."""
        self.write_method_called = True

    async def commit(self) -> None:
        """Record an unexpected commit attempt."""
        self.write_method_called = True

    async def flush(self) -> None:
        """Record an unexpected flush attempt."""
        self.write_method_called = True


def build_recipe() -> RecipeModel:
    """Build a seeded recipe that needs 500 ml of milk for two servings."""
    return RecipeModel(
        id=RECIPE_ID,
        name="Fresh milk smoothie",
        description="Seeded preview recipe.",
        instructions={"steps": ["Blend"]},
        default_servings=2.0,
        estimated_cooking_minutes=5,
        estimated_cost=18000.0,
        total_calories=122.0,
        total_protein_g=6.4,
        total_fat_g=6.6,
        total_carbs_g=9.6,
        total_sugar_g=9.6,
        other_nutrients={"calcium_mg": 226.0},
        tags={"values": ["quick"]},
    )


def build_meal_plan_item() -> MealPlanItemModel:
    """Build the owned plan item that is the preview contract input."""
    return MealPlanItemModel(
        id=MEAL_PLAN_ITEM_ID,
        meal_plan_id=MEAL_PLAN_ID,
        recipe_id=RECIPE_ID,
        recommendation_run_id=None,
        planned_for=date(2026, 8, 31),
        meal_slot=MealSlot.LUNCH,
        servings=2.0,
        status=MealPlanItemStatus.PLANNED,
    )


def build_recipe_ingredient() -> tuple[RecipeIngredientModel, MasterIngredientModel]:
    """Build the recipe ingredient and its canonical catalog record."""
    recipe_ingredient = RecipeIngredientModel(
        id=RECIPE_INGREDIENT_ID,
        recipe_id=RECIPE_ID,
        master_ingredient_id=INGREDIENT_ID,
        required_quantity=500.0,
        unit=MeasurementUnit.ML,
        is_optional=False,
    )
    ingredient = MasterIngredientModel(
        id=INGREDIENT_ID,
        name="Fresh milk",
        description="Seeded milk ingredient.",
        category_id=CATEGORY_ID,
        canonical_unit=MeasurementUnit.ML,
        other_nutrients={},
        default_storage_mode=StorageMode.REFRIGERATED,
    )
    return recipe_ingredient, ingredient


def build_batch() -> InventoryBatchModel:
    """Build an eligible one-liter batch owned by the authenticated user."""
    now = datetime.now(UTC)
    return InventoryBatchModel(
        id=BATCH_ID,
        user_id=USER_ID,
        master_ingredient_id=INGREDIENT_ID,
        batch_type=InventoryBatchType.RAW_INGREDIENT,
        initial_quantity=1.0,
        current_quantity=1.0,
        unit=MeasurementUnit.LITER,
        storage_mode=StorageMode.REFRIGERATED,
        status=InventoryBatchStatus.ACTIVE,
        expires_at=now + timedelta(days=1),
        expiration_source=ExpirationSource.MANUFACTURER,
        source=InventorySource.MANUAL,
        created_at=now,
        updated_at=now,
    )


@pytest.mark.anyio
async def test_preview_scales_recipe_and_does_not_write_inventory() -> None:
    """Preview returns a converted FEFO proposal without calling write methods."""
    recipe = build_recipe()
    recipe_ingredient, ingredient = build_recipe_ingredient()
    database = FakeDatabaseSession(
        results=[
            FakeRecipeResult(build_meal_plan_item()),
            FakeRecipeResult({}),
            FakeRecipeResult(recipe),
            FakeIngredientResult([(recipe_ingredient, ingredient)]),
            FakeBatchResult([build_batch()]),
        ],
    )
    service = CookingService(cast(AsyncSession, database), FEFOService())

    response = await service.preview(
        USER_ID,
        CookingPreviewRequestDTO(meal_plan_item_id=MEAL_PLAN_ITEM_ID),
    )

    assert response.recipe_id == RECIPE_ID
    assert response.servings == 2.0
    assert response.scaled_ingredients[0].required_quantity == 500.0
    assert response.proposed_deductions[0].batch_id == BATCH_ID
    assert response.proposed_deductions[0].quantity == 0.5
    assert response.proposed_deductions[0].unit is MeasurementUnit.LITER
    assert response.proposed_deductions[0].recipe_quantity == 500.0
    assert not response.missing_ingredients
    # Ingredient-level nutrition is absent; the stale recipe total is not evidence.
    assert response.nutrition_estimate.calories is None
    assert database.rollback_count == 0
    assert not database.write_method_called
    profile_query = str(database.statements[1].compile())
    assert "users.preferences" in profile_query
    assert "FOR UPDATE" not in profile_query


@pytest.mark.anyio
async def test_preview_returns_not_found_for_an_unowned_meal_plan_item() -> None:
    """Plan-item ownership fails before reading recipe or inventory data."""
    database = FakeDatabaseSession(results=[FakeRecipeResult(None)])
    service = CookingService(cast(AsyncSession, database), FEFOService())

    with pytest.raises(MealPlanItemNotFoundError):
        await service.preview(
            USER_ID,
            CookingPreviewRequestDTO(meal_plan_item_id=MEAL_PLAN_ITEM_ID),
        )

    assert database.execution_count == 1
    assert database.rollback_count == 0
    assert not database.write_method_called


@pytest.mark.anyio
async def test_recipe_availability_is_read_only_and_scales_servings() -> None:
    line, ingredient = build_recipe_ingredient()
    batch = build_batch()
    database = FakeDatabaseSession(
        results=[
            FakeRecipeResult({}),
            FakeRecipeResult(build_recipe()),
            FakeIngredientResult([(line, ingredient)]),
            FakeBatchResult([batch]),
        ]
    )
    service = CookingService(cast(AsyncSession, database), FEFOService())
    result = await service.recipe_availability(
        USER_ID, RecipeAvailabilityRequestDTO(recipe_id=RECIPE_ID, servings=6)
    )
    assert result.state == "shortage"
    assert result.items[0].required_quantity == 1500
    assert result.items[0].available_quantity == 1000
    assert result.items[0].missing_quantity == 500
    assert batch.current_quantity == 1
    assert not database.write_method_called
    profile_query = str(database.statements[0].compile())
    assert "users.preferences" in profile_query
    assert "FOR UPDATE" not in profile_query
    batch_query = database.statements[-1].compile()
    assert USER_ID in batch_query.params.values()
    assert "inventory_batches.user_id" in str(batch_query)
    assert result.proposed_deductions[0].batch_id == batch.id
    assert result.proposed_deductions[0].quantity == 1
    assert result.proposed_deductions[0].recipe_quantity == 1000


def test_availability_shared_batches_expiry_and_incompatible_units() -> None:
    first, ingredient = build_recipe_ingredient()
    second, _ = build_recipe_ingredient()
    second.id = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5a019")
    second.required_quantity = 600
    batch = build_batch()
    expired = build_batch()
    expired.id = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5a020")
    expired.expires_at = datetime.now(UTC) - timedelta(days=1)
    helper = CookingService(
        cast(AsyncSession, FakeDatabaseSession([])), FEFOService()
    ).helper
    result = helper.build_availability(
        build_recipe(), [(first, ingredient), (second, ingredient)], [batch, expired], 2
    )
    assert [item.state for item in result.items] == ["sufficient", "shortage"]
    assert result.items[1].available_quantity == 500
    assert result.items[1].missing_quantity == 100
    batch.unit = MeasurementUnit.GRAM
    unknown = helper.build_availability(
        build_recipe(), [(first, ingredient)], [batch], 2
    )
    assert unknown.state == "unknown"
    assert unknown.items[0].available_quantity is None
    assert unknown.items[0].missing_quantity is None


@pytest.mark.parametrize(("code", "expected"), [("20002", "sufficient"), ("broth", "shortage")])
def test_only_drinking_water_is_available_without_inventory(code, expected) -> None:
    line, ingredient = build_recipe_ingredient()
    ingredient.source_code = code
    helper = CookingService(cast(AsyncSession, FakeDatabaseSession([])), FEFOService()).helper
    check = helper.build_availability(build_recipe(), [(line, ingredient)], [], 4)
    assert check.state == check.items[0].state == expected
    assert check.items[0].missing_quantity == (0 if code == "20002" else 1000)
    assert not check.proposed_deductions


@pytest.mark.parametrize(("stored", "stock", "required", "need", "expected", "deduct"), [
    (MeasurementUnit.GRAM, 350, MeasurementUnit.PIECE, 3, "sufficient", 165),
    (MeasurementUnit.KG, 0.11, MeasurementUnit.PIECE, 2, "sufficient", 0.11),
    (MeasurementUnit.PIECE, 2, MeasurementUnit.GRAM, 165, "shortage", 2),
    (MeasurementUnit.PIECE, 2, MeasurementUnit.KG, 0.055, "sufficient", 1),
    (MeasurementUnit.PACK, 1, MeasurementUnit.GRAM, 55, "unknown", 0),
])
def test_egg_availability_preserves_batch_units(stored, stock, required, need, expected, deduct) -> None:
    line, egg = build_recipe_ingredient()
    egg.name, egg.source_code = "Trứng gà", "9001"
    line.required_quantity, line.unit = need, required
    batch = build_batch()
    batch.unit, batch.current_quantity = stored, stock
    helper = CookingService(cast(AsyncSession, FakeDatabaseSession([])), FEFOService()).helper
    result = helper.build_availability(build_recipe(), [(line, egg)], [batch], 2)
    assert result.items[0].state == expected
    assert sum(d.quantity for d in result.proposed_deductions) == pytest.approx(deduct)
    if expected == "shortage":
        assert result.items[0].missing_quantity == pytest.approx(55)


def test_egg_availability_combines_piece_and_gram_batches_in_expiry_order() -> None:
    line, egg = build_recipe_ingredient()
    egg.name, egg.source_code = "Trứng gà", "9001"
    line.required_quantity, line.unit = 165, MeasurementUnit.GRAM
    first, second = build_batch(), build_batch()
    first.current_quantity, first.unit = 2, MeasurementUnit.PIECE
    second.id = UUID(int=2)
    second.expires_at = first.expires_at + timedelta(days=1)
    second.current_quantity, second.unit = 100, MeasurementUnit.GRAM
    helper = CookingService(cast(AsyncSession, FakeDatabaseSession([])), FEFOService()).helper
    result = helper.build_availability(build_recipe(), [(line, egg)], [second, first], 2)
    assert result.state == "sufficient"
    assert [(d.batch_id, d.quantity) for d in result.proposed_deductions] == [(first.id, 2), (second.id, 55)]


def test_availability_rejects_nonfinite_and_extra_input() -> None:
    from pydantic import ValidationError

    for servings in (0, -1, float("nan"), float("inf")):
        with pytest.raises(ValidationError):
            RecipeAvailabilityRequestDTO(recipe_id=RECIPE_ID, servings=servings)
    with pytest.raises(ValidationError):
        RecipeAvailabilityRequestDTO.model_validate(
            {"recipe_id": str(RECIPE_ID), "servings": 2, "unexpected": True}
        )


@pytest.mark.parametrize("quantity", [None, 0, -1, float("nan")])
def test_availability_unknown_for_indeterminate_required_quantity(quantity) -> None:
    line, ingredient = build_recipe_ingredient()
    line.required_quantity = quantity
    helper = CookingService(
        cast(AsyncSession, FakeDatabaseSession([])), FEFOService()
    ).helper
    result = helper.build_availability(
        build_recipe(), [(line, ingredient)], [build_batch()], 2
    )
    assert result.state == "unknown"
    assert result.items[0].state == "unknown"
    assert result.items[0].required_quantity is None
    assert result.items[0].available_quantity is None
    assert result.items[0].missing_quantity is None


def test_availability_unknown_when_no_evaluable_lines() -> None:
    helper = CookingService(
        cast(AsyncSession, FakeDatabaseSession([])), FEFOService()
    ).helper
    assert helper.build_availability(build_recipe(), [], [], 2).state == "unknown"
    line, ingredient = build_recipe_ingredient()
    line.ai_attributes = {"nutrition_scope": "excluded"}
    assert (
        helper.build_availability(build_recipe(), [(line, ingredient)], [], 2).state
        == "unknown"
    )


def test_optional_unknown_does_not_hide_required_shortage() -> None:
    optional, ingredient = build_recipe_ingredient()
    optional.is_optional = True
    optional.required_quantity = None
    required, _ = build_recipe_ingredient()
    required.id = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5a019")
    helper = CookingService(
        cast(AsyncSession, FakeDatabaseSession([])), FEFOService()
    ).helper
    result = helper.build_availability(
        build_recipe(), [(optional, ingredient), (required, ingredient)], [], 2
    )
    assert result.items[0].is_optional
    assert result.items[0].state == "unknown"
    assert result.items[1].state == "shortage"
    assert result.state == "shortage"


@pytest.mark.anyio
async def test_availability_proposals_use_shared_batch_once_without_writes() -> None:
    first, ingredient = build_recipe_ingredient()
    second, _ = build_recipe_ingredient()
    second.id = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5a019")
    batch = build_batch()
    database = FakeDatabaseSession(
        results=[
            FakeRecipeResult({}),
            FakeRecipeResult(build_recipe()),
            FakeIngredientResult([(first, ingredient), (second, ingredient)]),
            FakeBatchResult([batch]),
        ]
    )
    service = CookingService(cast(AsyncSession, database), FEFOService())
    result = await service.recipe_availability(
        USER_ID,
        RecipeAvailabilityRequestDTO(recipe_id=RECIPE_ID, servings=2),
    )
    assert result.state == "sufficient"
    assert [
        (item.recipe_ingredient_id, item.batch_id, item.quantity)
        for item in result.proposed_deductions
    ] == [
        (first.id, batch.id, 0.5),
        (second.id, batch.id, 0.5),
    ]
    assert all(
        item.master_ingredient_id == ingredient.id
        for item in result.proposed_deductions
    )
    assert all(
        item.unit == MeasurementUnit.LITER for item in result.proposed_deductions
    )
    assert all(
        item.recipe_unit == MeasurementUnit.ML for item in result.proposed_deductions
    )
    assert all(item.recipe_quantity == 500 for item in result.proposed_deductions)
    assert batch.current_quantity == 1
    assert not database.write_method_called
