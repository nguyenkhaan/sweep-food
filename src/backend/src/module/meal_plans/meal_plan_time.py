"""Meal-slot availability in the product's Vietnam local time."""
from datetime import date, datetime, time, timedelta, timezone

from src.model.enum_model import MealSlot

_VIETNAM = timezone(timedelta(hours=7))
_SCHEDULED = {
    MealSlot.BREAKFAST: time(7),
    MealSlot.LUNCH: time(12),
    MealSlot.DINNER: time(18, 30),
    # An untimed snack has no promised cooking hour. Do not promise stock
    # expiring during that day; cooking now still uses the actual clock.
    MealSlot.SNACK: time.max,
}


def planned_use_at(day: date, slot: MealSlot, now: datetime | None = None) -> datetime:
    scheduled = datetime.combine(day, _SCHEDULED[slot], _VIETNAM)
    return max(scheduled, now) if now is not None else scheduled


def meal_plan_now() -> datetime:
    return datetime.now(_VIETNAM)


def slot_is_past(day: date, slot: MealSlot, now: datetime | None = None) -> bool:
    current = (now or meal_plan_now()).astimezone(_VIETNAM)
    if day != current.date():
        return day < current.date()
    if slot is MealSlot.BREAKFAST:
        return current.time() >= time(12)
    if slot is MealSlot.LUNCH:
        return current.time() >= time(18, 30)
    return False  # Dinner and snacks remain open until the date changes.
