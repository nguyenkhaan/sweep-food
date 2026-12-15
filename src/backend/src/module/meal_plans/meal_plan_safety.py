# Shared profile loading and recipe gating for meal-plan write paths.
from datetime import date
from uuid import UUID

from fastapi import HTTPException
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from AI.catalog.snapshot import get_catalog_snapshot
from AI.recommendation.restriction_decisions import RestrictionDecision, safety_detail
from AI.recommendation.scenario_rules import candidate_is_safe
from src.model.enum_model import MealSlot
from src.model.user_model import UserModel
from src.module.user.nutrition_profile import (
    parse_nutrition_profile,
    parse_personalization_context,
    validate_preferences_patch,
)


async def load_plan_profile(
    session: AsyncSession, user_id: UUID, *, lock: bool = False
) -> dict:
    query = select(UserModel.preferences).where(UserModel.id == user_id)
    if lock:
        query = query.with_for_update()
    raw = (await session.execute(query)).scalar_one_or_none()
    if not isinstance(raw, dict):
        raise HTTPException(409, "Nutrition profile unavailable")
    try:
        profile = parse_nutrition_profile(validate_preferences_patch(raw))
    except (ValueError, TypeError) as exc:
        raise HTTPException(409, "Invalid nutrition profile") from exc
    ctx = parse_personalization_context(raw)
    meal_profile = raw.get("meal_plan_profile") or {}
    return {
        "scenario_type": profile.primary_scenario_type(),
        "scenario_types": profile.scenario_types(),
        "diet": profile.diet,
        "dietary_restrictions": [profile.diet],
        "allergies": list(profile.allergies),
        "disliked_ingredients": list(profile.disliked_ingredients),
        "household_size": profile.household_size,
        "schedule": meal_profile.get("schedule", {}) if meal_profile.get("completed") else None,
        "personalization_context": ctx.as_dict(),
    }


def slot_allowed(profile: dict, day: date, slot: MealSlot) -> bool:
    schedule = profile.get("schedule")
    if schedule is None:
        return True  # No saved meal schedule: retain unrestricted manual planning.
    weekday = day.isoweekday()
    if weekday not in schedule.get("planned_weekdays", range(1, 8)):
        return False
    if slot.value in schedule.get("skipped_slots_by_weekday", {}).get(str(weekday), ()):
        return False
    if slot is MealSlot.SNACK:
        return bool(schedule.get("include_morning_snack") or schedule.get("include_afternoon_snack"))
    return slot.value in schedule.get("meal_slots", ("LUNCH", "DINNER"))


async def ensure_plan_recipe_allowed(
    session: AsyncSession,
    user_id: UUID,
    recipe_id: UUID,
    *,
    lock_profile: bool = True,
    destination: tuple[date, MealSlot] | None = None,
) -> None:
    """Reject a recipe that violates the user's saved restrictions.

    Write paths keep ``lock_profile`` so the profile cannot change before
    commit; read-only previews pass ``False`` to avoid locking the user row.
    """
    profile = await load_plan_profile(session, user_id, lock=lock_profile)
    if destination and not slot_allowed(profile, *destination):
        raise HTTPException(409, "Meal slot is disabled in the saved schedule")
    if not (
        profile["scenario_types"]
        or profile["allergies"]
        or profile["disliked_ingredients"]
    ):
        return
    snapshot = await get_catalog_snapshot(session)
    recipe = snapshot.recipes_by_id.get(str(recipe_id))
    rows = snapshot.ingredients_by_recipe.get(str(recipe_id), [])
    categories = {
        code: str(row.get("category_vi") or "")
        for code, row in snapshot.master_by_code.items()
    }
    decisions: list[RestrictionDecision] = []
    if recipe is None or not candidate_is_safe(
        recipe, rows, categories, profile, decisions
    ):
        detail = (
            safety_detail(str(recipe_id), decisions)
            if decisions
            else "Recipe no longer satisfies current profile or catalog"
        )
        raise HTTPException(409, detail)
