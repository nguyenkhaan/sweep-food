"""Unit tests for pure FreshCheck rule evaluation."""

from datetime import UTC, datetime, timedelta

import pytest

from src.model.enum_model import StorageMode
from src.service.freshcheck_engine import (
    RULE_VERSION,
    FreshCheckArchetype,
    FreshCheckAssessmentRequest,
    FreshCheckEngine,
    FreshCheckIngredient,
    FreshCheckKnowledgeBase,
    unchecked_expiry,
)

NOW = datetime(2026, 10, 16, 9, 0, tzinfo=UTC)


def _knowledge_base() -> FreshCheckKnowledgeBase:
    """Build one deterministic KB without reading an artifact file."""
    archetype = FreshCheckArchetype(
        archetype_id="LEAFY_VEG",
        sensory_tiers={
            "tier_1_fresh": {"score_range": [8.5, 10.0]},
            "tier_2_acceptable": {"score_range": [6.0, 8.5]},
            "tier_3_warning": {"score_range": [3.0, 6.0]},
            "tier_4_spoiled": {"score_range": [0.0, 3.0]},
        },
        inspection_rubric=(
            {
                "axis": "appearance",
                "options": [
                    {
                        "value": "not_observed",
                        "label_vi": "Chưa quan sát",
                        "penalty": 0.0,
                    },
                    {"value": "fresh", "label_vi": "Tươi", "penalty": 0.0},
                    {
                        "value": "acceptable",
                        "label_vi": "Chấp nhận được",
                        "penalty": 0.2,
                        "reason_vi": "Có dấu hiệu giảm chất lượng",
                    },
                    {
                        "value": "warning",
                        "label_vi": "Cảnh báo",
                        "penalty": 0.6,
                        "reason_vi": "Nên nấu ngay",
                    },
                    {
                        "value": "spoiled",
                        "label_vi": "Hỏng",
                        "penalty": 1.0,
                        "reason_vi": "Tình trạng rất kém",
                    },
                    {
                        "value": "mold",
                        "label_vi": "Mốc",
                        "penalty": 1.0,
                        "hard_stop": True,
                        "reason_vi": "Có nấm mốc",
                    },
                ],
            },
        ),
        preservation_protocols={"prep": ["Bảo quản lạnh"], "bad": ["Không nếm thử"]},
    )
    ingredient = FreshCheckIngredient(
        freshcheck_ingredient_id="rau_muong",
        archetype_id=archetype.archetype_id,
        base_shelf_life_hours={"fridge_2_4c": {"value": 72.0, "claim": "C-1"}},
    )
    return FreshCheckKnowledgeBase(
        kb_version="0.3.0",
        archetypes={archetype.archetype_id: archetype},
        ingredients={ingredient.freshcheck_ingredient_id: ingredient},
    )


def _request(
    *,
    freshcheck_ingredient_id: str = "rau_muong",
    storage_mode: StorageMode = StorageMode.REFRIGERATED,
    purchased_at: datetime = NOW,
    answers: dict[str, str] | None = None,
    manufacturer_expires_at: datetime | None = None,
) -> FreshCheckAssessmentRequest:
    """Build one deterministic assessment request."""
    return FreshCheckAssessmentRequest(
        freshcheck_ingredient_id=freshcheck_ingredient_id,
        storage_mode=storage_mode,
        purchased_at=purchased_at,
        answers=answers or {},
        now=NOW,
        manufacturer_expires_at=manufacturer_expires_at,
    )


@pytest.mark.parametrize(
    ("answer", "tier", "remaining_hours_max"),
    [
        ("fresh", "tier_1_fresh", 72.0),
        ("acceptable", "tier_2_acceptable", 48.0),
        ("warning", "tier_3_warning", 24.0),
        ("spoiled", "tier_4_spoiled", None),
    ],
)
def test_assessment_applies_each_sensory_tier(
    answer: str,
    tier: str,
    remaining_hours_max: float | None,
) -> None:
    """Every score tier has the expected safe time-window behavior."""
    result = FreshCheckEngine().assess(
        _knowledge_base(), _request(answers={"appearance": answer})
    )

    assert result.kb_version == "0.3.0"
    assert result.rule_version == RULE_VERSION
    assert result.tier == tier
    assert result.remaining_hours_max == remaining_hours_max
    assert result.blocked is (tier == "tier_4_spoiled")


def test_assessment_preserves_manufacturer_expiry() -> None:
    """A printed expiry is reported without applying FreshCheck penalties."""
    manufacturer_expiry = NOW + timedelta(days=2)

    result = FreshCheckEngine().assess(
        _knowledge_base(),
        _request(
            answers={"appearance": "fresh"},
            manufacturer_expires_at=manufacturer_expiry,
        ),
    )

    assert result.manufacturer_expires_at == manufacturer_expiry
    assert result.remaining_hours_min == 48.0
    assert result.remaining_hours_max == 48.0
    assert result.blocked is False


@pytest.mark.parametrize("answer", ["mold", "spoiled"])
def test_printed_expiry_never_overrides_spoiled_rubric(answer: str) -> None:
    result = FreshCheckEngine().assess(_knowledge_base(), _request(
        answers={"appearance": answer}, manufacturer_expires_at=NOW + timedelta(days=4),
    ))
    assert result.blocked and result.tier == "tier_4_spoiled"
    assert result.remaining_hours_max is None


def test_hard_stop_blocks_a_numeric_estimate() -> None:
    """A hard-stop answer has priority over shelf-life arithmetic."""
    result = FreshCheckEngine().assess(
        _knowledge_base(), _request(answers={"appearance": "mold"})
    )

    assert result.blocked is True
    assert result.tier == "tier_4_spoiled"
    assert result.remaining_hours_min is None
    assert result.reasons_vi == ("Có nấm mốc",)


@pytest.mark.parametrize(
    ("ingredient_id", "storage_mode", "purchased_at", "reason"),
    [
        ("missing", StorageMode.REFRIGERATED, NOW, "ingredient"),
        ("rau_muong", StorageMode.REFRIGERATED, NOW.replace(tzinfo=None), "timezone"),
    ],
)
def test_assessment_rejects_unavailable_or_ambiguous_inputs(
    ingredient_id: str,
    storage_mode: StorageMode,
    purchased_at: datetime,
    reason: str,
) -> None:
    """Unknown ingredient/storage and naive timestamps never produce an estimate."""
    result = FreshCheckEngine().assess(
        _knowledge_base(),
        _request(
            freshcheck_ingredient_id=ingredient_id,
            storage_mode=storage_mode,
            purchased_at=purchased_at,
            answers={"appearance": "fresh"},
        ),
    )

    assert result.blocked is True
    assert result.reason_code == reason
    assert result.remaining_hours_max is None


@pytest.mark.parametrize("answers", [{}, {"appearance": "not_observed"}])
def test_incomplete_observation_withholds_even_printed_expiry(
    answers: dict[str, str],
) -> None:
    result = FreshCheckEngine().assess(
        _knowledge_base(),
        _request(answers=answers, manufacturer_expires_at=NOW + timedelta(days=2)),
    )
    assert result.reason_code == "incomplete_observation"
    assert result.score is None
    assert result.tier is None
    assert result.remaining_hours_max is None


def test_missing_storage_basis_starts_at_three_days_and_changes_with_observations() -> None:
    from dataclasses import replace

    kb = _knowledge_base()
    ingredient = kb.ingredients["rau_muong"]
    kb = replace(
        kb, ingredients={"rau_muong": replace(ingredient, base_shelf_life_hours={})}
    )
    result = FreshCheckEngine().assess(kb, _request(answers={"appearance": "fresh"}))
    assert not result.blocked
    assert result.tier == "tier_1_fresh"
    assert result.score == 10
    assert result.remaining_hours_min == 72
    warning = FreshCheckEngine().assess(kb, _request(answers={"appearance": "warning"}))
    assert warning.remaining_hours_min == 24


def test_ground_pork_uses_its_compartment_and_calendar_months() -> None:
    protocols = {"household_storage": {
        "remind_REFRIGERATED": "P1D", "remind_FROZEN": "P3M",
        "DRY_SHELF": "Không cất trên kệ; giữ lạnh kể cả khi định nấu hôm nay.",
    }}
    start = datetime(2027, 11, 30, 17, tzinfo=UTC)
    assert unchecked_expiry({}, protocols, StorageMode.REFRIGERATED, start) == start + timedelta(days=1)
    assert unchecked_expiry({}, protocols, StorageMode.FROZEN, start) == start + timedelta(days=15)
    assert unchecked_expiry({}, protocols, StorageMode.ROOM_TEMPERATURE, start) == start
    plain = {"household_storage": {"REFRIGERATED": "12–24 giờ"}}
    assert unchecked_expiry({}, plain, StorageMode.REFRIGERATED, start) == start + timedelta(hours=12)


@pytest.mark.parametrize(
    ("interval", "days"),
    [
        ("P30D", 30),
        ("P31D", 15),
        ("P4W", 28),
        ("P5W", 15),
        ("P2M", 15),
        ("P1Y", 15),
    ],
)
def test_long_reference_fallback_respects_interval_threshold(interval: str, days: int) -> None:
    protocols = {"household_storage": {"remind_FROZEN": interval}}
    assert unchecked_expiry({}, protocols, StorageMode.FROZEN, NOW) == NOW + timedelta(days=days)


def test_single_month_reference_keeps_calendar_duration() -> None:
    start = datetime(2028, 1, 31, 9, tzinfo=UTC)
    protocols = {"household_storage": {"remind_FROZEN": "P1M"}}
    assert unchecked_expiry({}, protocols, StorageMode.FROZEN, start) == start.replace(month=2, day=29)


def test_long_frozen_reference_scales_fallback_and_accounts_for_elapsed_time() -> None:
    from dataclasses import replace

    kb = _knowledge_base()
    archetype = replace(
        kb.archetypes["LEAFY_VEG"],
        preservation_protocols={"household_storage": {"remind_FROZEN": "P1Y"}},
    )
    kb = replace(kb, archetypes={archetype.archetype_id: archetype})
    engine = FreshCheckEngine()
    fresh = engine.assess(kb, _request(storage_mode=StorageMode.FROZEN, answers={"appearance": "fresh"}))
    assert fresh.remaining_hours_min == fresh.remaining_hours_max == 15 * 24

    acceptable = engine.assess(kb, _request(storage_mode=StorageMode.FROZEN, answers={"appearance": "acceptable"}))
    assert acceptable.remaining_hours_min == acceptable.remaining_hours_max == 12 * 24

    elapsed = engine.assess(kb, _request(
        storage_mode=StorageMode.FROZEN,
        purchased_at=NOW - timedelta(days=5),
        answers={"appearance": "acceptable"},
    ))
    assert elapsed.remaining_hours_min == elapsed.remaining_hours_max == 8 * 24

    expired = engine.assess(kb, _request(
        storage_mode=StorageMode.FROZEN,
        purchased_at=NOW - timedelta(days=15),
        answers={"appearance": "fresh"},
    ))
    assert expired.blocked
    assert expired.reason_code == "elapsed"


def test_long_base_shelf_life_uses_same_fallback() -> None:
    base = {"freezer_-18c": {"value": 31 * 24, "claim": "C-1"}}
    assert unchecked_expiry(base, {}, StorageMode.FROZEN, NOW) == NOW + timedelta(days=15)


def test_hard_stop_wins_over_missing_axis_and_printed_expiry() -> None:
    from dataclasses import replace

    kb = _knowledge_base()
    archetype = kb.archetypes["LEAFY_VEG"]
    archetype = replace(
        archetype,
        inspection_rubric=archetype.inspection_rubric
        + ({"axis": "smell", "options": [{"value": "not_observed", "penalty": 0}]},),
    )
    kb = replace(kb, archetypes={archetype.archetype_id: archetype})
    result = FreshCheckEngine().assess(
        kb,
        _request(
            answers={"appearance": "mold"},
            manufacturer_expires_at=NOW + timedelta(days=2),
        ),
    )
    assert result.blocked
    assert result.tier == "tier_4_spoiled"
    assert result.remaining_hours_max is None


def test_frozen_mode_honors_freezer_guide_and_prep_note_without_48h_cap() -> None:
    """Freezer acceptable tier keeps freezer scale and surfaces prep warning."""
    from dataclasses import replace

    kb = _knowledge_base()
    prep_note = (
        "Chỉ khi sơ chế phù hợp để đông từng loại; "
        "không áp dụng mặc định cho rau quả sống bỏ thẳng vào ngăn đông."
    )
    archetype = replace(
        kb.archetypes["LEAFY_VEG"],
        preservation_protocols={
            "prep": ["Giữ sản phẩm sạch."],
            "bad": ["Không nếm thử"],
            "household_storage": {
                "FROZEN": f"2 tháng · {prep_note}",
                "REFRIGERATED": "3 ngày",
            },
        },
    )
    ingredient = replace(kb.ingredients["rau_muong"], base_shelf_life_hours={})
    kb = replace(
        kb,
        archetypes={archetype.archetype_id: archetype},
        ingredients={ingredient.freshcheck_ingredient_id: ingredient},
    )

    acceptable = FreshCheckEngine().assess(
        kb,
        _request(storage_mode=StorageMode.FROZEN, answers={"appearance": "acceptable"}),
    )
    assert not acceptable.blocked
    assert acceptable.tier == "tier_2_acceptable"
    assert acceptable.remaining_days_max == 12
    assert acceptable.remaining_days_min == 12
    assert prep_note in acceptable.storage_tips_vi

    warning = FreshCheckEngine().assess(
        kb,
        _request(storage_mode=StorageMode.FROZEN, answers={"appearance": "warning"}),
    )
    assert not warning.blocked
    assert warning.tier == "tier_3_warning"
    assert warning.remaining_hours_max == 24.0


def test_frozen_mode_ignores_mid_sentence_prose_and_disrecommended_items() -> None:
    """Mid-sentence durations are never parsed; 'Không khuyến nghị' stays 0h."""
    start = datetime(2026, 10, 16, 9, 0, tzinfo=UTC)
    prose = {
        "household_storage": {
            "FROZEN": "Nếu chưa định dùng trong 2 ngày: gói kín và cấp đông sớm."
        }
    }
    assert unchecked_expiry({}, prose, StorageMode.FROZEN, start) == start + timedelta(hours=72)
    not_recommended = {
        "household_storage": {"FROZEN": "Không khuyến nghị cho dạng thực phẩm này."}
    }
    assert unchecked_expiry({}, not_recommended, StorageMode.FROZEN, start) == start
