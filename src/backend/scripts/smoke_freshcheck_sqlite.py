"""Exercise all 100 FreshCheck questionnaires through real ASGI routes on SQLite.

PostgreSQL-only DDL is adapted locally. The database is in memory; this script
never opens the configured application database or changes a shared KB release.
"""

from __future__ import annotations

import argparse
import asyncio
from datetime import UTC, datetime
import json
from pathlib import Path
import sys
from uuid import NAMESPACE_URL, UUID, uuid5

# Ensure backend root is on sys.path
BACKEND_ROOT = Path(__file__).resolve().parents[1]
if str(BACKEND_ROOT) not in sys.path:
    sys.path.insert(0, str(BACKEND_ROOT))

import httpx
from sqlalchemy.dialects.postgresql import JSONB as pgJSONB, UUID as pgUUID
from sqlalchemy.dialects.sqlite.base import SQLiteDDLCompiler
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker, create_async_engine
from sqlalchemy.ext.compiler import compiles
from sqlalchemy.schema import CheckConstraint, Index
import yaml

# --- 1. SQLite compilation adaptors for PostgreSQL-only types ---

@compiles(pgUUID, "sqlite")
def _compile_pg_uuid_sqlite(_type, _compiler, **_kw):
    return "TEXT"


@compiles(pgJSONB, "sqlite")
def _compile_pg_jsonb_sqlite(_type, _compiler, **_kw):
    return "TEXT"


def _custom_default_string(self, column):
    if column.server_default is not None:
        text = str(column.server_default.arg)
        if "::jsonb" in text:
            text = text.replace("::jsonb", "")
        return text
    return None


SQLiteDDLCompiler.get_column_default_string = _custom_default_string


@compiles(CheckConstraint, "sqlite")
def _compile_check_constraint_sqlite(element, compiler, **_kw):
    text = str(element.sqltext)
    if "~" in text or "::" in text:
        return None
    name_str = f"CONSTRAINT {compiler.preparer.format_constraint(element)} " if element.name else ""
    return f"{name_str}CHECK ({text})"


@compiles(Index, "sqlite")
def _compile_index_sqlite(element, compiler, **_kw):
    if element.name == "uq_freshcheck_kb_versions_active":
        return f"CREATE UNIQUE INDEX {element.name} ON {element.table.name} (status) WHERE status = 'ACTIVE'"
    if element.name == "uq_master_ingredients_source_code":
        return f"CREATE UNIQUE INDEX {element.name} ON {element.table.name} (source_code) WHERE source_code IS NOT NULL"
    return compiler.visit_create_index(element)


# --- 2. Imports after compilation adaptors are active ---

from src.app import app
from src.db import get_db_session
from src.middleware.auth_middleware import AuthenticatedUser, require_authentication
from src.model.base import Base
from src.model.enum_model import MeasurementUnit, UserRole
from src.model.freshcheck_assessment_model import FreshCheckAssessmentModel
from src.model.freshcheck_mapping_model import MasterIngredientFreshCheckMappingModel
from src.model.freshcheck_model import (
    FreshCheckArchetypeModel,
    FreshCheckClaimModel,
    FreshCheckIngredientModel,
    FreshCheckKBVersionModel,
    FreshCheckSourceModel,
)
from src.model.ingredient_category_model import IngredientCategoryModel
from src.model.master_ingredient_model import MasterIngredientModel
from src.service.freshcheck_mapping_service import (
    FreshCheckMappingSeedService,
    parse_mapping_manifest,
)
from src.service.freshcheck_sync_service import (
    FreshCheckSyncService,
    parse_freshcheck_artifact,
)

REPO_ROOT = BACKEND_ROOT.parents[1]
KB_ARTIFACT_PATH = REPO_ROOT / "data_freshness" / "build" / "freshcheck_kb.json"
MAPPINGS_PATH = REPO_ROOT / "data_freshness" / "mappings" / "master_ingredient_freshcheck_mappings.yaml"

TABLES = [
    FreshCheckSourceModel.__table__,
    FreshCheckClaimModel.__table__,
    FreshCheckKBVersionModel.__table__,
    FreshCheckArchetypeModel.__table__,
    FreshCheckIngredientModel.__table__,
    IngredientCategoryModel.__table__,
    MasterIngredientModel.__table__,
    MasterIngredientFreshCheckMappingModel.__table__,
    FreshCheckAssessmentModel.__table__,
]


async def run_smoke(acceptable_report: Path | None = None) -> int:
    artifact = parse_freshcheck_artifact(
        json.loads(KB_ARTIFACT_PATH.read_text(encoding="utf-8"))
    )
    manifest = parse_mapping_manifest(
        yaml.safe_load(MAPPINGS_PATH.read_text(encoding="utf-8"))
    )
    assert len(artifact.ingredients) == len(artifact.archetypes) == 100
    assert manifest.reviewed_only and len(manifest.mappings) == 100
    engine = create_async_engine("sqlite+aiosqlite:///:memory:", echo=False)
    sessions = async_sessionmaker(engine, expire_on_commit=False)
    category_id = uuid5(NAMESPACE_URL, "freshcheck-smoke:curated")
    masters = {
        item["code"]: uuid5(NAMESPACE_URL, f"freshcheck-smoke:master:{item['code']}")
        for item in artifact.ingredients.values()
    }

    async def get_session():
        async with sessions() as session:
            yield session

    old_session = app.dependency_overrides.get(get_db_session)
    old_auth = app.dependency_overrides.get(require_authentication)
    app.dependency_overrides[get_db_session] = get_session
    app.dependency_overrides[require_authentication] = lambda: AuthenticatedUser(
        UUID("00000000-0000-0000-0000-000000000099"), (UserRole.USER,)
    )
    try:
        async with engine.begin() as connection:
            await connection.run_sync(Base.metadata.create_all, tables=TABLES)
        async with sessions() as session, session.begin():
            sync = FreshCheckSyncService(session)
            await sync.stage(artifact, actor="isolated-smoke")
            session.add(IngredientCategoryModel(id=category_id, name="FreshCheck smoke"))
            await session.flush()
            for item in artifact.ingredients.values():
                session.add(
                    MasterIngredientModel(
                        id=masters[item["code"]],
                        name=item["names_vi"][0],
                        category_id=category_id,
                        canonical_unit=MeasurementUnit.GRAM,
                        source_code=item["code"],
                    )
                )
            await session.flush()
            inserted = await FreshCheckMappingSeedService(session).seed(manifest)
            assert inserted == 100
            assert await FreshCheckMappingSeedService(session).seed(manifest) == 0
            await sync.activate(artifact, actor="isolated-smoke")

        now = datetime.now(UTC).isoformat()
        transport = httpx.ASGITransport(app=app)
        async with httpx.AsyncClient(transport=transport, base_url="http://testserver") as client:
            for ingredient_id, item in artifact.ingredients.items():
                expected = artifact.archetypes[item["archetype"]]["inspection_rubric"]
                master_id = str(masters[item["code"]])
                response = await client.get(
                    "/api/freshness/questions",
                    params={"master_ingredient_id": master_id},
                )
                assert response.status_code == 200, (item["code"], response.text)
                questions = response.json()
                assert questions["kb_version"] == artifact.kb_version
                assert questions["freshcheck_ingredient_id"] == ingredient_id
                assert questions["archetype_id"] == item["archetype"]
                guide = questions["storage_guide"]
                assert guide["scope"] and guide["source"] and guide["url"].startswith("https://")
                if ingredient_id == "dua_leo":
                    assert "4–6 ngày" in guide["REFRIGERATED"] and "Không khuyến nghị" in guide["FROZEN"]
                    assert "remind_FROZEN" not in guide
                if ingredient_id == "rau_muong":
                    assert "REFRIGERATED" not in guide and "sau khi cắt" in guide["prepared"]
                if ingredient_id == "thit_nac_heo_bam":
                    assert guide["remind_REFRIGERATED"] == "P1D" and guide["remind_FROZEN"] == "P3M"
                assert [q["question_vi"] for q in questions["questions"]] == [
                    axis["question_vi"] for axis in expected
                ]
                answers = {
                    axis["axis"]: next(
                        option["value"]
                        for option in axis["options"]
                        if option["value"] != "not_observed"
                        and not option.get("hard_stop", False)
                        and option["penalty"] == 0
                    )
                    for axis in expected
                }
                body = {
                    "master_ingredient_id": master_id,
                    "storage_mode": "REFRIGERATED",
                    "purchased_at": now,
                    "answers": answers,
                }
                preview = await client.post("/api/freshness/previews", json=body)
                assert preview.status_code == 200, (item["code"], preview.text)
                outcome = preview.json()
                assert outcome["blocked"] is False, (item["code"], outcome)
                assert outcome["score"] == 10
                assert outcome["expires_at"] is not None
                assert outcome["remaining_hours_min"] > 0 or guide.get("REFRIGERATED", "").startswith("Không khuyến nghị")
                hard_stop_axis, hard_stop = next(
                    (axis, option)
                    for axis in expected
                    for option in axis["options"]
                    if option.get("hard_stop") is True
                )
                stop_body = {
                    **body,
                    "answers": {hard_stop_axis["axis"]: hard_stop["value"]},
                }
                stopped = await client.post("/api/freshness/previews", json=stop_body)
                assert stopped.status_code == 200, (item["code"], stopped.text)
                assert stopped.json()["blocked"] is True
                assert stopped.json()["tier"] == "tier_4_spoiled"

            unknown = await client.get(
                "/api/freshness/questions",
                params={"master_ingredient_id": str(uuid5(NAMESPACE_URL, "out-of-scope-garlic"))},
            )
            assert unknown.status_code == 422
            incomplete = await client.post(
                "/api/freshness/previews",
                json={
                    "master_ingredient_id": str(masters["7013"]),
                    "storage_mode": "REFRIGERATED",
                    "purchased_at": now,
                    "answers": {},
                },
            )
            assert incomplete.status_code == 200
            assert incomplete.json()["score"] is None
            assert incomplete.json()["expires_at"] is None
            cross_food = await client.post(
                "/api/freshness/previews",
                json={
                    "master_ingredient_id": str(masters["7013"]),
                    "storage_mode": "REFRIGERATED",
                    "purchased_at": now,
                    "answers": {"gills": "slimy"},
                },
            )
            assert cross_food.status_code == 422
            if acceptable_report is not None:
                from freshcheck_acceptable_matrix import write_matrix

                if not await write_matrix(client, artifact, masters, acceptable_report):
                    return 1
        print("PASS: 100 distinct API questionnaires, 100 sensory assessments,")
        print("100 hard-stop decisions, idempotent mapping seed, scope and uncertainty.")
        return 0
    finally:
        if old_session is None:
            app.dependency_overrides.pop(get_db_session, None)
        else:
            app.dependency_overrides[get_db_session] = old_session
        if old_auth is None:
            app.dependency_overrides.pop(require_authentication, None)
        else:
            app.dependency_overrides[require_authentication] = old_auth
        await engine.dispose()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--acceptable-report", type=Path, help="Test every discrete tier-2 answer combination in every storage mode and write a per-case CSV.")
    sys.exit(asyncio.run(run_smoke(parser.parse_args().acceptable_report)))
