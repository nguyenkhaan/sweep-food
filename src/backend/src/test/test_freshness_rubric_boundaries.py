"""Regression tests verifying distinct sensory rubrics and boundary safety."""

import json
import subprocess
import sys
from collections.abc import Sequence
from datetime import UTC, datetime
from pathlib import Path
from types import SimpleNamespace
from typing import cast
from uuid import NAMESPACE_URL, UUID, uuid5

import pytest
from sqlalchemy.ext.asyncio import AsyncSession

from src.model.enum_model import StorageMode
from src.module.freshness.freshness_dto import FreshnessPreviewRequestDTO
from src.module.freshness.freshness_service import (
    FreshCheckAssessmentInputError,
    FreshnessQuestionService,
)
from src.service.freshcheck_mapping_service import parse_mapping_manifest

NOW = datetime(2026, 10, 22, 10, 0, 0, tzinfo=UTC)

# Match the importer's canonical code-based identity, not legacy name hashes.
PORK_BELLY_MASTER_ID = uuid5(NAMESPACE_URL, "sweep-food:master-ingredient:7018")
WHOLE_FISH_MASTER_ID = uuid5(NAMESPACE_URL, "sweep-food:master-ingredient:8022")
FISH_FILLET_MASTER_ID = uuid5(NAMESPACE_URL, "sweep-food:master-ingredient:8063")
SHRIMP_MASTER_ID = uuid5(NAMESPACE_URL, "sweep-food:master-ingredient:8051")
SQUID_MASTER_ID = uuid5(NAMESPACE_URL, "sweep-food:master-ingredient:8040")
POULTRY_MASTER_ID = uuid5(NAMESPACE_URL, "sweep-food:master-ingredient:7013")
BEEF_MASTER_ID = uuid5(NAMESPACE_URL, "sweep-food:master-ingredient:7005")


class _FakeScalarResult:
    def __init__(self, rows: Sequence[object]) -> None:
        self._rows = list(rows)

    def all(self) -> list[object]:
        return self._rows


class _InMemoryFreshCheckSession:
    """Session serving the active KB artifact and reviewed manifest mappings."""

    def __init__(
        self, kb_data: dict[str, object], mappings_by_id: dict[UUID, str]
    ) -> None:
        self.kb_version = str(kb_data["kb_version"])
        self.kb_data = kb_data
        self.mappings_by_id = mappings_by_id
        self.added: list[object] = []
        self.executed: list[object] = []
        self.committed = False

    async def scalar(self, statement: object) -> object | None:
        stmt_str = str(statement)
        if "freshcheck_kb_versions" in stmt_str:
            return SimpleNamespace(
                kb_version=self.kb_version,
                artifact=self.kb_data,
            )
        if "master_ingredient_freshcheck_mappings" in stmt_str:
            # Extract queried master_ingredient_id from compiled statement parameters if available
            return None
        return None

    async def scalars(self, statement: object) -> _FakeScalarResult:
        stmt_str = str(statement)
        if "freshcheck_archetypes" in stmt_str:
            rows = [
                SimpleNamespace(
                    archetype_id=arch_id,
                    sensory_tiers=arch["sensory_tiers"],
                    inspection_rubric=arch["inspection_rubric"],
                    preservation_protocols=arch.get("preservation_protocols", {}),
                )
                for arch_id, arch in self.kb_data.get("archetypes", {}).items()
            ]
            return _FakeScalarResult(rows)
        if "freshcheck_ingredients" in stmt_str:
            rows = [
                SimpleNamespace(
                    freshcheck_ingredient_id=ing_id,
                    archetype_id=ing["archetype"],
                    base_shelf_life_hours=ing["base_shelf_life_hours"],
                )
                for ing_id, ing in self.kb_data.get("ingredients", {}).items()
            ]
            return _FakeScalarResult(rows)
        return _FakeScalarResult([])


@pytest.fixture(scope="module")
def built_kb_data() -> dict[str, object]:
    repo_root = Path(__file__).resolve().parents[4]
    kb_path = repo_root / "data_freshness" / "build" / "freshcheck_kb.json"
    if not kb_path.is_file():
        build_script = repo_root / "data_freshness" / "scripts" / "build_kb.py"
        subprocess.run(
            [sys.executable, str(build_script)],
            cwd=repo_root / "data_freshness",
            check=True,
        )
    assert kb_path.is_file(), f"Built artifact not found at {kb_path}"
    return json.loads(kb_path.read_text(encoding="utf-8"))


@pytest.fixture(scope="module")
def reviewed_manifest() -> dict[UUID, str]:
    manifest_path = (
        Path(__file__).resolve().parents[4]
        / "data_freshness"
        / "mappings"
        / "master_ingredient_freshcheck_mappings.yaml"
    )
    import yaml

    payload = yaml.safe_load(manifest_path.read_text(encoding="utf-8"))
    manifest = parse_mapping_manifest(payload)
    return {
        m.master_ingredient_id: m.freshcheck_ingredient_id for m in manifest.mappings
    }


def _make_service(
    kb_data: dict[str, object],
    reviewed_manifest: dict[UUID, str],
    target_master_id: UUID | None = None,
) -> FreshnessQuestionService:
    session = _InMemoryFreshCheckSession(kb_data, reviewed_manifest)

    # Wrap scalar to look up reviewed mapping accurately
    async def scalar_lookup(statement: object) -> object | None:
        stmt_str = str(statement)
        if "freshcheck_kb_versions" in stmt_str:
            return SimpleNamespace(
                kb_version=session.kb_version,
                artifact=session.kb_data,
            )
        if "master_ingredient_freshcheck_mappings" in stmt_str:
            if target_master_id and target_master_id in reviewed_manifest:
                fc_id = reviewed_manifest[target_master_id]
                return SimpleNamespace(
                    master_ingredient_id=target_master_id,
                    kb_version=session.kb_version,
                    freshcheck_ingredient_id=fc_id,
                )
            return None
        return None

    session.scalar = scalar_lookup  # type: ignore[method-assign]
    return FreshnessQuestionService(cast(AsyncSession, session))


def test_release_has_one_distinct_food_rubric_per_ingredient(
    built_kb_data: dict[str, object],
) -> None:
    ingredients = built_kb_data["ingredients"]
    archetypes = built_kb_data["archetypes"]
    assert len(ingredients) == 100
    assert len(archetypes) == 100
    ids = [ingredient["archetype"] for ingredient in ingredients.values()]
    assert len(set(ids)) == 100
    assert set(ids) == set(archetypes)
    assert all(identifier.startswith("FOOD_") for identifier in ids)
    for archetype in archetypes.values():
        rubric = archetype["inspection_rubric"]
        assert 3 <= len(rubric) <= 5
        assert any(
            option.get("hard_stop") is True
            for axis in rubric
            for option in axis["options"]
        )
        assert all(
            any(option["value"] == "not_observed" for option in axis["options"])
            for axis in rubric
        )


@pytest.mark.anyio
async def test_representative_foods_have_distinct_mapped_profiles(
    built_kb_data: dict[str, object],
    reviewed_manifest: dict[UUID, str],
) -> None:
    profiles = {}
    for master_id, expected in (
        (PORK_BELLY_MASTER_ID, "FOOD_7018"),
        (BEEF_MASTER_ID, "FOOD_7005"),
        (POULTRY_MASTER_ID, "FOOD_7013"),
        (WHOLE_FISH_MASTER_ID, "FOOD_8022"),
        (FISH_FILLET_MASTER_ID, "FOOD_8063"),
        (SHRIMP_MASTER_ID, "FOOD_8051"),
        (SQUID_MASTER_ID, "FOOD_8040"),
    ):
        service = _make_service(built_kb_data, reviewed_manifest, master_id)
        profile = await service.questions(master_id)
        assert profile.archetype_id == expected
        profiles[expected] = tuple(
            question.question_vi for question in profile.questions
        )
    assert len(set(profiles.values())) == len(profiles)


@pytest.mark.anyio
async def test_pork_hard_stop_and_missing_observation(
    built_kb_data: dict[str, object],
    reviewed_manifest: dict[UUID, str],
) -> None:
    service = _make_service(built_kb_data, reviewed_manifest, PORK_BELLY_MASTER_ID)
    rubric = built_kb_data["archetypes"]["FOOD_7018"]["inspection_rubric"]
    stop_axis, stop_option = next(
        (axis["axis"], option["value"])
        for axis in rubric
        for option in axis["options"]
        if option.get("hard_stop") is True
    )
    incomplete = await service.preview(
        FreshnessPreviewRequestDTO(
            master_ingredient_id=PORK_BELLY_MASTER_ID,
            storage_mode=StorageMode.REFRIGERATED,
            purchased_at=NOW,
            answers={},
        ),
        now=NOW,
    )
    assert incomplete.reason_code == "incomplete_observation"
    assert incomplete.score is None and incomplete.expires_at is None
    spoiled = await service.preview(
        FreshnessPreviewRequestDTO(
            master_ingredient_id=PORK_BELLY_MASTER_ID,
            storage_mode=StorageMode.REFRIGERATED,
            purchased_at=NOW,
            answers={stop_axis: stop_option},
        ),
        now=NOW,
    )
    assert spoiled.blocked and spoiled.tier == "tier_4_spoiled"
    assert spoiled.expires_at == NOW


@pytest.mark.anyio
async def test_invalid_cross_food_answers_rejected(
    built_kb_data: dict[str, object],
    reviewed_manifest: dict[UUID, str],
) -> None:
    service = _make_service(built_kb_data, reviewed_manifest, PORK_BELLY_MASTER_ID)
    pork = built_kb_data["archetypes"]["FOOD_7018"]["inspection_rubric"]
    fish = built_kb_data["archetypes"]["FOOD_8022"]["inspection_rubric"]
    allowed = {
        axis["axis"]: {option["value"] for option in axis["options"]} for axis in pork
    }
    axis, value = next(
        (axis["axis"], option["value"])
        for axis in fish
        for option in axis["options"]
        if option["value"] not in allowed.get(axis["axis"], set())
    )
    request = FreshnessPreviewRequestDTO(
        master_ingredient_id=PORK_BELLY_MASTER_ID,
        storage_mode=StorageMode.REFRIGERATED,
        purchased_at=NOW,
        answers={axis: value},
    )
    with pytest.raises(FreshCheckAssessmentInputError):
        await service.preview(request, now=NOW)
