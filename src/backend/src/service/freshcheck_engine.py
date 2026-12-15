"""Pure FreshCheck inference over a versioned knowledge-base snapshot."""

from __future__ import annotations

import calendar
import re
from collections.abc import Mapping
from dataclasses import dataclass, field
from datetime import UTC, datetime, timedelta
from math import floor
from zoneinfo import ZoneInfo

from src.model.enum_model import StorageMode

RULE_VERSION = "freshcheck-infer-v1.5"
_LOWER_BOUND_FACTOR = 0.6
_LONG_REFERENCE_FALLBACK_HOURS = 15.0 * 24
_TIER_MAX_HOURS = {
    "tier_2_acceptable": 48.0,
    "tier_3_warning": 24.0,
}
_FROZEN_TIER_MAX_HOURS = {
    "tier_3_warning": 24.0,
}
_GUIDE_TIMEZONE = ZoneInfo("Asia/Ho_Chi_Minh")
_STORAGE_KEYS = {
    StorageMode.ROOM_TEMPERATURE: "room_temp_25_30c",
    StorageMode.REFRIGERATED: "fridge_2_4c",
    StorageMode.FROZEN: "freezer_-18c",
    StorageMode.DRY_SHELF: "room_temp_25_30c",
}
_TIER_ORDER = (
    "tier_1_fresh",
    "tier_2_acceptable",
    "tier_3_warning",
    "tier_4_spoiled",
)

JsonRecord = Mapping[str, object]


@dataclass(frozen=True)
class FreshCheckArchetype:
    """The sensory rules needed to assess ingredients of one archetype."""

    archetype_id: str
    sensory_tiers: Mapping[str, JsonRecord]
    inspection_rubric: tuple[JsonRecord, ...]
    preservation_protocols: JsonRecord


@dataclass(frozen=True)
class FreshCheckIngredient:
    """The shelf-life reference for one FreshCheck ingredient."""

    freshcheck_ingredient_id: str
    archetype_id: str
    base_shelf_life_hours: JsonRecord


@dataclass(frozen=True)
class FreshCheckKnowledgeBase:
    """An immutable, already-validated knowledge-base release."""

    kb_version: str
    archetypes: Mapping[str, FreshCheckArchetype]
    ingredients: Mapping[str, FreshCheckIngredient]


@dataclass(frozen=True)
class FreshCheckAxisScore:
    """A validated free-text axis score; only server-side inference supplies it."""

    score: float
    hard_stop: bool
    reason_vi: str


@dataclass(frozen=True)
class FreshCheckAssessmentRequest:
    """All inputs required for one deterministic FreshCheck assessment."""

    freshcheck_ingredient_id: str
    storage_mode: StorageMode | None
    purchased_at: datetime | None
    answers: Mapping[str, str]
    now: datetime
    manufacturer_expires_at: datetime | None = None
    other_scores: Mapping[str, FreshCheckAxisScore] = field(default_factory=dict)


@dataclass(frozen=True)
class FreshCheckAssessmentResult:
    """A safe assessment result with the KB and rule versions used."""

    kb_version: str
    rule_version: str
    freshcheck_ingredient_id: str | None
    archetype_id: str | None
    storage_key: str | None
    blocked: bool
    tier: str | None
    score: float | None
    remaining_hours_min: float | None
    remaining_hours_max: float | None
    remaining_days_min: int | None
    remaining_days_max: int | None
    manufacturer_expires_at: datetime | None
    reason_code: str | None
    reasons_vi: tuple[str, ...]
    storage_tips_vi: tuple[str, ...]
    claims: tuple[str, ...]


@dataclass(frozen=True)
class _HourWindow:
    """One already-capped lower and upper bound for a safe estimate."""

    minimum: float
    maximum: float


class FreshCheckEngine:
    """Apply FreshCheck rules without file or database access."""

    def assess(
        self,
        knowledge_base: FreshCheckKnowledgeBase,
        request: FreshCheckAssessmentRequest,
    ) -> FreshCheckAssessmentResult:
        """Return a conservative expiry window for one validated KB snapshot."""
        if not _has_timezone(request.now) or not _has_timezone(
            request.manufacturer_expires_at
        ):
            return _blocked_result(knowledge_base, request, "timezone")
        ingredient = knowledge_base.ingredients.get(request.freshcheck_ingredient_id)
        if ingredient is None:
            return _blocked_result(knowledge_base, request, "ingredient")
        archetype = knowledge_base.archetypes.get(ingredient.archetype_id)
        if archetype is None:
            return _blocked_result(knowledge_base, request, "ingredient")
        hard_stop = _sensory_hard_stop(knowledge_base, request, archetype)
        if hard_stop is not None:
            return hard_stop
        if any(
            (axis_name := _string_value(axis.get("axis"))) is None
            or (
                axis_name not in request.other_scores
                and (
                    (option := _selected_option(axis, request.answers)) is None
                    or option.get("value") == "not_observed"
                )
            )
            for axis in archetype.inspection_rubric
        ):
            return _blocked_result(
                knowledge_base,
                request,
                "incomplete_observation",
                archetype.archetype_id,
                _STORAGE_KEYS.get(request.storage_mode),
                reasons=("Chưa quan sát đủ các tiêu chí để đánh giá.",),
            )
        return self._assess_sensory_state(
            knowledge_base,
            request,
            archetype,
        )

    def _assess_sensory_state(
        self,
        knowledge_base: FreshCheckKnowledgeBase,
        request: FreshCheckAssessmentRequest,
        archetype: FreshCheckArchetype,
    ) -> FreshCheckAssessmentResult:
        score = 10.0
        reasons: list[str] = []
        claims: list[str] = []
        storage_key = _STORAGE_KEYS[request.storage_mode]
        for axis in archetype.inspection_rubric:
            axis_name = _string_value(axis.get("axis"))
            inferred = request.other_scores.get(axis_name) if axis_name else None
            if inferred is not None:
                score *= inferred.score / 10.0
                if inferred.score < 10.0:
                    reasons.append(inferred.reason_vi)
                continue
            option = _selected_option(axis, request.answers)
            if option is None:
                continue
            claim = _string_value(option.get("claim"))
            if claim is not None:
                claims.append(claim)
            penalty = _number_value(option.get("penalty")) or 0.0
            score *= 1.0 - penalty
            if penalty > 0:
                reasons.append(_option_reason(option))

        tier = _tier_for_score(archetype, score)
        if tier == "tier_4_spoiled":
            return _blocked_result(
                knowledge_base,
                request,
                "tier_4",
                archetype.archetype_id,
                storage_key,
                tier,
                score,
                tuple(reasons),
                _protocol_tips(archetype, "bad"),
                claims,
            )

        if request.manufacturer_expires_at is not None:
            return _manufacturer_result(knowledge_base, request)
        if not _has_timezone(request.purchased_at):
            return _blocked_result(knowledge_base, request, "timezone")
        if request.purchased_at is None:
            return _blocked_result(knowledge_base, request, "timing")
        shelf_life_hours, lower_factor, shelf_life_claim, storage_note = _storage_basis(
            knowledge_base.ingredients[request.freshcheck_ingredient_id].base_shelf_life_hours,
            archetype.preservation_protocols, request.storage_mode, request.purchased_at,
        )
        if shelf_life_claim is not None:
            claims.append(shelf_life_claim)
        elapsed_hours = max(
            0.0,
            (
                request.now.astimezone(UTC) - request.purchased_at.astimezone(UTC)
            ).total_seconds()
            / 3600,
        )
        prep_tips = _protocol_tips(archetype, "prep")
        if storage_note and storage_note not in prep_tips:
            prep_tips = (storage_note, *prep_tips)
        if shelf_life_hours == 0:
            return _numeric_result(
                knowledge_base, request, archetype.archetype_id, storage_key, tier, score,
                _exact_window(0), (*reasons, "Không nên bảo quản thực phẩm ở ngăn đã chọn."),
                prep_tips, claims,
            )
        remaining_hours = shelf_life_hours - elapsed_hours
        if remaining_hours <= 0:
            return _blocked_result(
                knowledge_base,
                request,
                "elapsed",
                archetype.archetype_id,
                storage_key,
                tier,
                score,
                tuple(reasons),
                prep_tips,
                claims,
            )
        maximum_hours = remaining_hours * score / 10
        tier_caps = (
            _FROZEN_TIER_MAX_HOURS
            if request.storage_mode is StorageMode.FROZEN
            else _TIER_MAX_HOURS
        )
        maximum_hours = min(maximum_hours, tier_caps.get(tier, maximum_hours))
        if tier == "tier_3_warning":
            reasons.append(
                "Có dấu hiệu cảnh báo về chất lượng; kiểm tra kỹ trước khi sử dụng."
            )
        return _numeric_result(
            knowledge_base,
            request,
            archetype.archetype_id,
            storage_key,
            tier,
            score,
            _HourWindow(maximum_hours * lower_factor, maximum_hours),
            tuple(reasons),
            prep_tips,
            claims,
        )


def _manufacturer_result(
    knowledge_base: FreshCheckKnowledgeBase,
    request: FreshCheckAssessmentRequest,
) -> FreshCheckAssessmentResult:
    """Return the printed expiry without interpreting FreshCheck sensory answers."""
    assert request.manufacturer_expires_at is not None
    remaining_hours = max(
        0.0,
        (
            request.manufacturer_expires_at.astimezone(UTC)
            - request.now.astimezone(UTC)
        ).total_seconds()
        / 3600,
    )
    return _numeric_result(
        knowledge_base,
        request,
        None,
        _STORAGE_KEYS.get(request.storage_mode),
        None,
        None,
        _exact_window(remaining_hours),
        ("Dùng hạn in sẵn của nhà sản xuất",),
        (),
        (),
    )


def _numeric_result(
    knowledge_base: FreshCheckKnowledgeBase,
    request: FreshCheckAssessmentRequest,
    archetype_id: str | None,
    storage_key: str | None,
    tier: str | None,
    score: float | None,
    hour_window: _HourWindow,
    reasons: tuple[str, ...],
    storage_tips: tuple[str, ...],
    claims: list[str],
) -> FreshCheckAssessmentResult:
    minimum_hours = round(hour_window.minimum, 1)
    maximum_hours = round(hour_window.maximum, 1)
    return FreshCheckAssessmentResult(
        kb_version=knowledge_base.kb_version,
        rule_version=RULE_VERSION,
        freshcheck_ingredient_id=request.freshcheck_ingredient_id,
        archetype_id=archetype_id,
        storage_key=storage_key,
        blocked=False,
        tier=tier,
        score=score,
        remaining_hours_min=minimum_hours,
        remaining_hours_max=maximum_hours,
        remaining_days_min=floor(minimum_hours / 24),
        remaining_days_max=floor(maximum_hours / 24),
        manufacturer_expires_at=request.manufacturer_expires_at,
        reason_code=None,
        reasons_vi=reasons,
        storage_tips_vi=storage_tips,
        claims=tuple(sorted(set(claims))),
    )


def _blocked_result(
    knowledge_base: FreshCheckKnowledgeBase,
    request: FreshCheckAssessmentRequest,
    reason_code: str,
    archetype_id: str | None = None,
    storage_key: str | None = None,
    tier: str | None = None,
    score: float | None = None,
    reasons: tuple[str, ...] = (),
    storage_tips: tuple[str, ...] = (),
    claims: list[str] | None = None,
) -> FreshCheckAssessmentResult:
    """Build one result that deliberately withholds an unsafe estimate."""
    return FreshCheckAssessmentResult(
        kb_version=knowledge_base.kb_version,
        rule_version=RULE_VERSION,
        freshcheck_ingredient_id=request.freshcheck_ingredient_id,
        archetype_id=archetype_id,
        storage_key=storage_key,
        blocked=True,
        tier=tier,
        score=score,
        remaining_hours_min=None,
        remaining_hours_max=None,
        remaining_days_min=None,
        remaining_days_max=None,
        manufacturer_expires_at=request.manufacturer_expires_at,
        reason_code=reason_code,
        reasons_vi=reasons,
        storage_tips_vi=storage_tips,
        claims=tuple(sorted(set(claims or []))),
    )


_INTERVAL = re.compile(r"P([1-9]\d*)([DWMY])")
_PLAIN_DURATION = re.compile(r"([1-9]\d*)(?:[–-][1-9]\d*)? (giờ|ngày|tuần|tháng|năm)")
_LEADING_FROZEN_DURATION = re.compile(
    r"^([1-9]\d*)(?:[–-][1-9]\d*)? (giờ|ngày|tuần|tháng|năm)(?:\s*[·,]\s*(.+))?$"
)
_TIME_UNITS = {"giờ": "H", "ngày": "D", "tuần": "W", "tháng": "M", "năm": "Y"}


def _storage_basis(
    base_hours: JsonRecord, protocols: JsonRecord, mode: StorageMode, start: datetime,
) -> tuple[float, float, str | None, str | None]:
    """Maximum hours, lower-bound factor, evidence, and optional prep note."""
    guide = protocols.get("household_storage")
    if isinstance(guide, Mapping):
        description = guide.get(mode.value)
        shelf = guide.get("DRY_SHELF") if mode is StorageMode.ROOM_TEMPERATURE else description
        if isinstance(shelf, str) and shelf.startswith(("Không cất trên kệ", "Không khuyến nghị")):
            return 0.0, 1.0, None, None
        interval = guide.get(f"remind_{mode.value}")
        match = _INTERVAL.fullmatch(interval) if isinstance(interval, str) else None
        note: str | None = None
        if match is None and isinstance(description, str):
            # Standalone durations apply to all modes; freezer guides with a leading
            # duration plus a prep qualifier (e.g. "2 tháng · Chỉ khi sơ chế...")
            # honor the freezer shelf life while surfacing the prep warning.
            match = _PLAIN_DURATION.fullmatch(description)
            if match is None and mode is StorageMode.FROZEN:
                leading = _LEADING_FROZEN_DURATION.match(description.strip())
                if leading is not None:
                    match = leading
                    raw_note = leading[3]
                    if isinstance(raw_note, str) and raw_note.strip():
                        note = raw_note.strip()
        if match is not None:
            n = int(match[1])
            unit = _TIME_UNITS.get(match[2], match[2])
            if (
                (unit == "H" and n > 30 * 24)
                or (unit == "D" and n > 30)
                or (unit == "W" and n * 7 > 30)
                or (unit == "M" and n > 1)
                or unit == "Y"
            ):
                return _LONG_REFERENCE_FALLBACK_HOURS, 1.0, None, note
            if unit in ("M", "Y"):
                start = start.astimezone(_GUIDE_TIMEZONE)
                year, month = divmod(start.year * 12 + start.month - 1 + n * (12 if unit == "Y" else 1), 12)
                end = start.replace(year=year, month=month + 1, day=min(start.day, calendar.monthrange(year, month + 1)[1]))
                return (end - start).total_seconds() / 3600, 1.0, None, note
            return float(n * {"H": 1, "D": 24, "W": 168}[unit]), 1.0, None, note
    hours, claim = _shelf_life_value(base_hours.get(_STORAGE_KEYS[mode]))
    if hours is not None and hours > 30 * 24:
        return _LONG_REFERENCE_FALLBACK_HOURS, 1.0, claim, None
    return (
        (hours, _LOWER_BOUND_FACTOR, claim, None)
        if hours is not None
        else (72.0, 1.0, None, None)
    )


def unchecked_expiry(base_hours: JsonRecord, protocols: JsonRecord, mode: StorageMode, start: datetime) -> datetime:
    """Use the best-tier estimate without recording an unobserved assessment."""
    hours, factor, _, _ = _storage_basis(base_hours, protocols, mode, start)
    return start + timedelta(hours=round(hours * factor, 1))


def _exact_window(hours: float) -> _HourWindow:
    return _HourWindow(hours, hours)


def _has_timezone(value: datetime | None) -> bool:
    return value is None or (value.tzinfo is not None and value.utcoffset() is not None)


def _shelf_life_value(value: object) -> tuple[float | None, str | None]:
    if isinstance(value, Mapping):
        return _number_value(value.get("value")), _string_value(value.get("claim"))
    return _number_value(value), None


def _selected_option(
    axis: JsonRecord,
    answers: Mapping[str, str],
) -> JsonRecord | None:
    axis_name = _string_value(axis.get("axis"))
    selected_value = answers.get(axis_name) if axis_name is not None else None
    options = axis.get("options")
    if selected_value is None or not isinstance(options, list):
        return None
    for option in options:
        if isinstance(option, Mapping) and option.get("value") == selected_value:
            return option
    return None


def _sensory_hard_stop(
    knowledge_base: FreshCheckKnowledgeBase,
    request: FreshCheckAssessmentRequest,
    archetype: FreshCheckArchetype,
) -> FreshCheckAssessmentResult | None:
    """Spoilage wins even when the batch has a printed manufacturer expiry."""
    for axis in archetype.inspection_rubric:
        axis_name = _string_value(axis.get("axis"))
        inferred = request.other_scores.get(axis_name) if axis_name else None
        option = _selected_option(axis, request.answers)
        if inferred is not None and inferred.hard_stop:
            reason, claim = inferred.reason_vi, None
        elif option is not None and _is_hard_stop(axis, option):
            reason, claim = _option_reason(option), _string_value(option.get("claim"))
        else:
            continue
        return _blocked_result(
            knowledge_base,
            request,
            "hard_stop",
            archetype.archetype_id,
            _STORAGE_KEYS.get(request.storage_mode),
            "tier_4_spoiled",
            0.0,
            (reason,),
            _protocol_tips(archetype, "bad"),
            [claim] if claim is not None else [],
        )
    return None


def _is_hard_stop(axis: JsonRecord, option: JsonRecord) -> bool:
    if option.get("hard_stop") is True:
        return True
    stop_if = axis.get("stop_if")
    return isinstance(stop_if, list) and option.get("value") in stop_if


def _option_reason(option: JsonRecord) -> str:
    return (
        _string_value(option.get("reason_vi"))
        or _string_value(option.get("label_vi"))
        or "Có dấu hiệu cần kiểm tra ngay"
    )


def _tier_for_score(archetype: FreshCheckArchetype, score: float) -> str:
    for tier in _TIER_ORDER:
        tier_rules = archetype.sensory_tiers.get(tier)
        if tier_rules is None:
            continue
        score_range = tier_rules.get("score_range")
        if (
            isinstance(score_range, list)
            and len(score_range) == 2
            and (minimum := _number_value(score_range[0])) is not None
            and (maximum := _number_value(score_range[1])) is not None
            and minimum <= score <= maximum
        ):
            return tier
    return "tier_4_spoiled"


def _protocol_tips(archetype: FreshCheckArchetype, key: str) -> tuple[str, ...]:
    values = archetype.preservation_protocols.get(key)
    if not isinstance(values, list):
        return ()
    return tuple(value for value in values if isinstance(value, str))


def _string_value(value: object) -> str | None:
    return value if isinstance(value, str) and value else None


def _number_value(value: object) -> float | None:
    return (
        float(value)
        if isinstance(value, (int, float)) and not isinstance(value, bool)
        else None
    )
