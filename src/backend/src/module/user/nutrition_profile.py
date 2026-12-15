"""Shared schema, validation, and parsing for user nutrition preferences."""

from __future__ import annotations

from collections.abc import Iterator
from dataclasses import dataclass

DEFAULT_HOUSEHOLD_SIZE = 4
MIN_HOUSEHOLD_SIZE = 1
MAX_HOUSEHOLD_SIZE = 10
MAX_DISLIKED_INGREDIENTS = 50
MAX_DISLIKED_INGREDIENT_LENGTH = 100
INVALID_STORED_SAFETY_VALUE = "__invalid_stored_profile__"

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
        "nguoi_soi_than",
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

VALID_PRIMARY_GOALS: frozenset[str] = frozenset(
    {
        "reduce_waste",
        "save_money",
        "stop_deciding",
        "eat_healthier",
        "lose_weight",
        "build_muscle",
        "unsure",
    }
)

VALID_COOKING_STYLES: frozenset[str] = frozenset(
    {
        "home_rice",
        "quick_easy",
        "batch_cooking",
        "spicy_bold",
        "light_veggie",
        "eat_clean",
        "noodle_soup",
        "budget_friendly",
    }
)

VALID_ACTIVITY_LEVELS: frozenset[str] = frozenset(
    {
        "sedentary",
        "lightly_active",
        "moderately_active",
        "very_active",
        "athlete",
    }
)

VALID_REPEAT_PREFERENCES: frozenset[str] = frozenset(
    {"variety_high", "balanced", "batch_heavy"}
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


@dataclass(frozen=True, slots=True)
class PersonalizationContext:
    """Optional Stage 2 ranking & adaptation preferences from `users.preferences`."""

    primary_goal: str | None = None
    cooking_styles: tuple[str, ...] = ()
    loved_ingredients: tuple[str, ...] = ()
    target_daily_kcal: int | None = None
    target_daily_protein_g: int | None = None
    meal_plan_completed: bool = False
    allow_vegetarian_seasoning_swap: bool = True

    def as_dict(self) -> dict[str, object]:
        return {
            "primary_goal": self.primary_goal,
            "cooking_styles": list(self.cooking_styles),
            "loved_ingredients": list(self.loved_ingredients),
            "target_daily_kcal": self.target_daily_kcal,
            "target_daily_protein_g": self.target_daily_protein_g,
            "meal_plan_completed": self.meal_plan_completed,
            "allow_vegetarian_seasoning_swap": self.allow_vegetarian_seasoning_swap,
        }


def parse_personalization_context(
    preferences: dict[str, object] | None,
) -> PersonalizationContext:
    """Tolerantly extract Stage 2 personalization signals from JSONB preferences."""
    if not isinstance(preferences, dict):
        return PersonalizationContext()

    p1 = preferences.get("personalization_v1")
    mp = preferences.get("meal_plan_profile")
    p1_dict = p1 if isinstance(p1, dict) else {}
    mp_dict = mp if isinstance(mp, dict) else {}

    raw_goal = p1_dict.get("primary_goal")
    primary_goal = (
        raw_goal.strip().lower()
        if isinstance(raw_goal, str) and raw_goal.strip().lower() in VALID_PRIMARY_GOALS
        else None
    )

    raw_styles = p1_dict.get("cooking_styles")
    if raw_styles is None:
        raw_styles = mp_dict.get("cooking_styles")
    styles = tuple(
        _normalize_enum_list(
            raw_styles, VALID_COOKING_STYLES, field_name="cooking_styles", strict=False
        )[:3]
    )

    raw_loved = p1_dict.get("loved_ingredients")
    if raw_loved is None:
        raw_loved = mp_dict.get("loved_ingredients")
    loved = tuple(_normalize_disliked_ingredients(raw_loved, strict=False))

    targets = mp_dict.get("targets")
    targets_dict = targets if isinstance(targets, dict) else {}
    raw_kcal = targets_dict.get("daily_kcal")
    target_kcal = (
        raw_kcal
        if not isinstance(raw_kcal, bool)
        and isinstance(raw_kcal, int)
        and 1000 <= raw_kcal <= 4500
        else None
    )
    raw_protein = targets_dict.get("daily_protein_g")
    target_protein = (
        raw_protein
        if not isinstance(raw_protein, bool)
        and isinstance(raw_protein, int)
        and 40 <= raw_protein <= 250
        else None
    )
    completed = mp_dict.get("completed") is True

    return PersonalizationContext(
        primary_goal=primary_goal,
        cooking_styles=styles,
        loved_ingredients=loved,
        target_daily_kcal=target_kcal,
        target_daily_protein_g=target_protein,
        meal_plan_completed=completed,
        allow_vegetarian_seasoning_swap=True,
    )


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
    if "dietary_preference" in normalized:
        normalized["dietary_preference"] = _validate_diet(
            normalized["dietary_preference"]
        )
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
    if "personalization_v1" in normalized:
        normalized["personalization_v1"] = _validate_personalization_v1(
            normalized["personalization_v1"]
        )
    if "meal_plan_profile" in normalized:
        normalized["meal_plan_profile"] = _validate_meal_plan_profile(
            normalized["meal_plan_profile"]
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
        _stored_safety_values(preferences, "health_conditions", VALID_HEALTH_CONDITIONS)
    )
    allergies = tuple(_stored_safety_values(preferences, "allergies", VALID_ALLERGIES))
    disliked_ingredients = tuple(
        _normalize_disliked_ingredients(
            preferences.get("disliked_ingredients"), strict=False
        )
    )
    return UserNutritionProfile(
        household_size=household_size,
        diet=diet,
        health_conditions=health_conditions,
        allergies=allergies,
        disliked_ingredients=disliked_ingredients,
    )


def _stored_safety_values(
    preferences: dict[str, object], key: str, allowed: frozenset[str]
) -> list[str]:
    """Keep unsupported stored values visible to downstream fail-closed filters."""
    if key not in preferences:
        return []
    value = preferences[key]
    if not isinstance(value, list):
        return [INVALID_STORED_SAFETY_VALUE]
    values: dict[str, None] = {}
    for item in value:
        if not isinstance(item, str) or not item.strip():
            values[INVALID_STORED_SAFETY_VALUE] = None
        else:
            normalized = item.strip().lower()
            values[
                normalized if normalized in allowed else INVALID_STORED_SAFETY_VALUE
            ] = None
    return list(values)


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
    if "diet" in preferences:
        raw = preferences["diet"]
    elif "dietary_preference" in preferences:
        raw = preferences["dietary_preference"]
    else:
        return DEFAULT_DIET
    if isinstance(raw, str):
        cleaned = raw.strip().lower()
        if cleaned in VALID_DIETS:
            return cleaned
    return INVALID_STORED_SAFETY_VALUE


def _validate_personalization_v1(value: object) -> dict[str, object]:
    if not isinstance(value, dict):
        raise ValueError("personalization_v1 must be an object")
    out: dict[str, object] = dict(value)
    if "primary_goal" in out:
        goal = str(out["primary_goal"]).strip().lower()
        if goal not in VALID_PRIMARY_GOALS:
            raise ValueError(f"Unsupported primary_goal: {out['primary_goal']}")
        out["primary_goal"] = goal
    if "cooking_styles" in out:
        styles = _normalize_enum_list(
            out["cooking_styles"],
            VALID_COOKING_STYLES,
            field_name="cooking_styles",
            strict=True,
        )
        if len(styles) > 3:
            raise ValueError("cooking_styles cannot exceed 3 items")
        out["cooking_styles"] = styles
    if "loved_ingredients" in out:
        out["loved_ingredients"] = _normalize_disliked_ingredients(
            out["loved_ingredients"], strict=True
        )
    return out


def _validate_meal_plan_profile(value: object) -> dict[str, object]:
    if not isinstance(value, dict):
        raise ValueError("meal_plan_profile must be an object")
    out: dict[str, object] = dict(value)
    bio = out.get("biometrics")
    if isinstance(bio, dict):
        age = bio.get("age")
        if age is not None and (
            isinstance(age, bool) or not isinstance(age, int) or not 14 <= age <= 85
        ):
            raise ValueError("biometrics.age must be between 14 and 85")
        height = bio.get("height_cm")
        if height is not None and (
            isinstance(height, bool)
            or not isinstance(height, int)
            or not 120 <= height <= 230
        ):
            raise ValueError("biometrics.height_cm must be between 120 and 230")
        weight = bio.get("weight_kg")
        if weight is not None and (
            isinstance(weight, bool)
            or not isinstance(weight, int)
            or not 30 <= weight <= 200
        ):
            raise ValueError("biometrics.weight_kg must be between 30 and 200")
        act = bio.get("activity_level")
        if act is not None and str(act).strip().lower() not in VALID_ACTIVITY_LEVELS:
            raise ValueError(f"Unsupported activity_level: {act}")
    targets = out.get("targets")
    if isinstance(targets, dict):
        kcal = targets.get("daily_kcal")
        if kcal is not None and (
            isinstance(kcal, bool)
            or not isinstance(kcal, int)
            or not 1000 <= kcal <= 4500
        ):
            raise ValueError("targets.daily_kcal must be between 1000 and 4500")
        protein = targets.get("daily_protein_g")
        if protein is not None and (
            isinstance(protein, bool)
            or not isinstance(protein, int)
            or not 40 <= protein <= 250
        ):
            raise ValueError("targets.daily_protein_g must be between 40 and 250")
    sched = out.get("schedule")
    if isinstance(sched, dict):
        weekdays = sched.get("planned_weekdays")
        if weekdays is not None and (
            not isinstance(weekdays, list)
            or not all(
                not isinstance(d, bool) and isinstance(d, int) and 1 <= d <= 7
                for d in weekdays
            )
        ):
            raise ValueError("schedule.planned_weekdays must contain integers 1..7")
        skipped = sched.get("skipped_slots_by_weekday", {})
        if not isinstance(skipped, dict) or not all(
            day in {"1", "2", "3", "4", "5", "6", "7"}
            and isinstance(slots, list)
            and all(slot in ("BREAKFAST", "LUNCH", "DINNER", "SNACK") for slot in slots)
            for day, slots in skipped.items()
        ):
            raise ValueError("schedule.skipped_slots_by_weekday must map weekdays to meal slots")
        rep = sched.get("repeat_preference")
        if rep is not None and str(rep).strip().lower() not in VALID_REPEAT_PREFERENCES:
            raise ValueError(f"Unsupported repeat_preference: {rep}")
    return out
