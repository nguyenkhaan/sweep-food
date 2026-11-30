"""Shared schema, validation, and parsing for user nutrition preferences."""

from __future__ import annotations

from collections.abc import Iterator
from dataclasses import dataclass

DEFAULT_HOUSEHOLD_SIZE = 4
MIN_HOUSEHOLD_SIZE = 1
MAX_HOUSEHOLD_SIZE = 10
MAX_DISLIKED_INGREDIENTS = 50
MAX_DISLIKED_INGREDIENT_LENGTH = 100

DEFAULT_DIET = "balanced"
VEGETARIAN_DIET = "vegetarian"
VEGETARIAN_SCENARIO = "an_chay"

VALID_DIETS: frozenset[str] = frozenset(
    {
        "balanced",
        "high_protein",
        "low_calorie",
        "more_veg",
        "vegetarian",
    }
)

VALID_HEALTH_CONDITIONS: frozenset[str] = frozenset(
    {
        "nguoi_tieu_duong",
        "nguoi_cao_huyet_ap",
        "nguoi_benh_gout",
        "nguoi_dau_da_day",
        "an_kieng_keto_lowcarb",
    }
)

VALID_ALLERGIES: frozenset[str] = frozenset(
    {
        "shellfish",
        "fish",
        "peanut",
        "egg",
        "dairy",
        "soy",
        "gluten",
        "sesame",
    }
)


@dataclass(frozen=True, slots=True)
class UserNutritionProfile:
    """Typed nutrition profile extracted from `users.preferences` JSONB."""

    household_size: int = DEFAULT_HOUSEHOLD_SIZE
    diet: str = DEFAULT_DIET
    health_conditions: tuple[str, ...] = ()
    allergies: tuple[str, ...] = ()
    disliked_ingredients: tuple[str, ...] = ()

    def scenario_types(self) -> list[str]:
        """Return ordered hard-filter scenarios for the AI engine."""
        scenarios: list[str] = []
        if self.diet == VEGETARIAN_DIET:
            scenarios.append(VEGETARIAN_SCENARIO)
        for condition in self.health_conditions:
            if condition not in scenarios:
                scenarios.append(condition)
        return scenarios

    def primary_scenario_type(self) -> str:
        """Return single-scenario fallback for backwards compatibility."""
        scenarios = self.scenario_types()
        return scenarios[0] if scenarios else "custom"


def validate_preferences_patch(
    preferences: dict[str, object],
) -> dict[str, object]:
    """Validate and normalize known nutrition profile keys in a profile patch."""
    normalized: dict[str, object] = dict(preferences)

    if "household_size" in normalized:
        normalized["household_size"] = _validate_household_size(
            normalized["household_size"]
        )
    if "diet" in normalized:
        normalized["diet"] = _validate_diet(normalized["diet"])
    if "health_conditions" in normalized:
        normalized["health_conditions"] = _normalize_enum_list(
            normalized["health_conditions"],
            VALID_HEALTH_CONDITIONS,
            field_name="health_conditions",
            strict=True,
        )
    if "allergies" in normalized:
        normalized["allergies"] = _normalize_enum_list(
            normalized["allergies"],
            VALID_ALLERGIES,
            field_name="allergies",
            strict=True,
        )
    if "disliked_ingredients" in normalized:
        normalized["disliked_ingredients"] = _normalize_disliked_ingredients(
            normalized["disliked_ingredients"], strict=True
        )

    return normalized


def parse_nutrition_profile(
    preferences: dict[str, object] | None,
) -> UserNutritionProfile:
    """Tolerantly read a typed nutrition profile from stored JSONB preferences."""
    if not isinstance(preferences, dict):
        return UserNutritionProfile()

    household_size = _parse_household_size(preferences.get("household_size"))
    diet = _parse_diet(preferences)
    health_conditions = tuple(
        _normalize_enum_list(
            preferences.get("health_conditions"),
            VALID_HEALTH_CONDITIONS,
            field_name="health_conditions",
            strict=False,
        )
    )
    allergies = tuple(
        _normalize_enum_list(
            preferences.get("allergies"),
            VALID_ALLERGIES,
            field_name="allergies",
            strict=False,
        )
    )
    disliked_ingredients = tuple(
        _normalize_disliked_ingredients(preferences.get("disliked_ingredients"), strict=False)
    )

    return UserNutritionProfile(
        household_size=household_size,
        diet=diet,
        health_conditions=health_conditions,
        allergies=allergies,
        disliked_ingredients=disliked_ingredients,
    )


def _validate_household_size(value: object) -> int:
    if isinstance(value, bool) or not isinstance(value, int):
        raise ValueError("household_size must be an integer between 1 and 10")
    if value < MIN_HOUSEHOLD_SIZE or value > MAX_HOUSEHOLD_SIZE:
        raise ValueError("household_size must be an integer between 1 and 10")
    return value


def _validate_diet(value: object) -> str:
    if not isinstance(value, str):
        raise ValueError("diet must be a valid diet option")
    cleaned = value.strip().lower()
    if cleaned not in VALID_DIETS:
        raise ValueError(f"Unsupported diet value: {value}")
    return cleaned


def _string_items(value: object, field_name: str, *, strict: bool) -> Iterator[str]:
    """Reject malformed patch input; skip malformed stored preferences."""
    if not isinstance(value, list):
        if strict:
            raise ValueError(f"{field_name} must be a list of strings")
        return
    for item in value:
        if isinstance(item, str):
            yield item
        elif strict:
            raise ValueError(f"{field_name} must contain only strings")


def _normalize_enum_list(
    value: object,
    allowed: frozenset[str],
    *,
    field_name: str,
    strict: bool,
) -> list[str]:
    ordered: dict[str, None] = {}
    for item in _string_items(value, field_name, strict=strict):
        cleaned = item.strip().lower()
        if cleaned in allowed:
            ordered[cleaned] = None
        elif strict:
            raise ValueError(f"Unsupported {field_name} value: {item}")
    return list(ordered)


def _normalize_disliked_ingredients(value: object, *, strict: bool) -> list[str]:
    first_spelling: dict[str, str] = {}
    for item in _string_items(value, "disliked_ingredients", strict=strict):
        cleaned = item.strip()
        if not cleaned:
            continue
        if len(cleaned) > MAX_DISLIKED_INGREDIENT_LENGTH:
            if not strict:
                continue
            raise ValueError(
                f"disliked_ingredients item exceeds "
                f"{MAX_DISLIKED_INGREDIENT_LENGTH} characters"
            )
        first_spelling.setdefault(cleaned.lower(), cleaned)
        if not strict and len(first_spelling) >= MAX_DISLIKED_INGREDIENTS:
            break
    if len(first_spelling) > MAX_DISLIKED_INGREDIENTS:
        raise ValueError(
            f"disliked_ingredients cannot exceed {MAX_DISLIKED_INGREDIENTS} items"
        )
    return list(first_spelling.values())


def _parse_household_size(value: object) -> int:
    if (
        not isinstance(value, bool)
        and isinstance(value, int)
        and MIN_HOUSEHOLD_SIZE <= value <= MAX_HOUSEHOLD_SIZE
    ):
        return value
    return DEFAULT_HOUSEHOLD_SIZE


def _parse_diet(preferences: dict[str, object]) -> str:
    raw = preferences.get("diet")
    if not isinstance(raw, str):
        raw = preferences.get("dietary_preference")
    if isinstance(raw, str):
        cleaned = raw.strip().lower()
        if cleaned in VALID_DIETS:
            return cleaned
    return DEFAULT_DIET
