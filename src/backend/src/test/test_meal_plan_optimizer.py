"""Focused regression tests for proposal constraints and accounting."""
from datetime import date

import pytest
from pydantic import ValidationError

from AI.meal_planning.optimizer import Stock, requirements, solve
from src.module.meal_plans.meal_plan_dto import MealPlanProposalRequestDTO


def test_request_rejects_duplicate_slots_and_nonfinite_servings():
    with pytest.raises(ValidationError):
        MealPlanProposalRequestDTO(starts_on="2026-01-01", days=1, slots=["LUNCH", "LUNCH"], servings=1)
    with pytest.raises(ValidationError):
        MealPlanProposalRequestDTO(starts_on="2026-01-01", days=1, slots=["LUNCH"], servings=float("inf"))


def test_unknown_ingredient_conversion_fails_closed():
    recipe = {"default_servings": 1}
    assert requirements(recipe, [{"master_ingredient_code": "x", "required_quantity": 1, "unit": "OTHER"}], 1) is None
    assert requirements(recipe, [{"required_quantity": 1, "unit": "GRAM"}], 1) is None


def test_expired_stock_and_quantity_are_not_reused():
    candidates = [{"id": "a", "name": "A"}, {"id": "b", "name": "B"}]
    needs = [{("x", "GRAM"): 1000}, {("y", "GRAM"): 1000}]
    status, items = solve(candidates, needs, [0, 0], [Stock("x", "GRAM", 1, date(2026, 1, 2)), Stock("y", "GRAM", 1, date(2026, 1, 3))], date(2026, 1, 1), 2, ["LUNCH"], 1)
    assert status in {"OPTIMAL", "FEASIBLE"}
    assert len(items) == 2
    assert [item["recipe_id"] for item in items] == ["a", "b"]
    def reused(plan):
        remaining = {"a": 1, "b": 1}
        expiry = {"a": date(2026, 1, 2), "b": date(2026, 1, 3)}
        total = 0
        for day, recipe_id in plan:
            if remaining[recipe_id] and day < expiry[recipe_id]:
                remaining[recipe_id] -= 1
                total += 1
        return total

    baseline = [(date(2026, 1, 1), "b"), (date(2026, 1, 2), "b")]
    actual = [(item["planned_for"], item["recipe_id"]) for item in items]
    assert reused(actual) > reused(baseline)


def test_can_select_multiple_real_recipes_per_slot():
    candidates = [{"id": "a", "name": "A"}, {"id": "b", "name": "B"}]
    needs = [{("x", "GRAM"): 1000}, {("y", "GRAM"): 1000}]
    stocks = [Stock("x", "GRAM", 1, date(2026, 1, 3)), Stock("y", "GRAM", 1, date(2026, 1, 3))]
    status, items = solve(candidates, needs, [1, 1], stocks, date(2026, 1, 1), 1, ["DINNER"], 1)
    assert status in {"OPTIMAL", "FEASIBLE"}
    assert {item["recipe_id"] for item in items} == {"a", "b"}


def test_planned_dates_and_variety_high_and_soft_targets():
    candidates = [
        {"id": "a", "name": "A"},
        {"id": "b", "name": "B"},
        {"id": "c", "name": "C"},
    ]
    needs = [{("x", "GRAM"): 500}, {("y", "GRAM"): 500}, {("z", "GRAM"): 500}]
    stocks = [Stock("x", "GRAM", 2, date(2026, 1, 10))]
    chosen_dates = [date(2026, 1, 1), date(2026, 1, 3)]
    status, items = solve(
        candidates,
        needs,
        [1.0, 1.0, 1.0],
        stocks,
        date(2026, 1, 1),
        7,
        ["LUNCH"],
        1,
        planned_dates=chosen_dates,
        repeat_preference="variety_high",
        target_daily_kcal=1800,
        target_daily_protein_g=100,
        recipe_nutrition=[(600, 40), (700, 45), None],
    )
    assert status in {"OPTIMAL", "FEASIBLE"}
    assert {item["planned_for"] for item in items} == set(chosen_dates)
