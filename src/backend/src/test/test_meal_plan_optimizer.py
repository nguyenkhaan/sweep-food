"""Focused regression tests for proposal constraints and accounting."""

from datetime import UTC, date, datetime

import pytest
from pydantic import ValidationError

from AI.meal_planning.optimizer import requirements, solve
from AI.meal_planning.pantry import ProjectedPantry, Stock
from src.module.meal_plans.meal_plan_dto import MealPlanProposalRequestDTO


def test_request_rejects_duplicate_slots_and_nonfinite_servings():
    with pytest.raises(ValidationError):
        MealPlanProposalRequestDTO(
            starts_on="2026-01-01", days=1, slots=["LUNCH", "LUNCH"], servings=1
        )
    with pytest.raises(ValidationError):
        MealPlanProposalRequestDTO(
            starts_on="2026-01-01", days=1, slots=["LUNCH"], servings=float("inf")
        )


def test_request_rejects_dates_outside_planning_range():
    with pytest.raises(ValidationError):
        MealPlanProposalRequestDTO(
            starts_on="2026-01-01",
            days=2,
            slots=["LUNCH"],
            servings=1,
            planned_dates=["2026-01-03"],
        )


def test_self_managed_breakfast_validates_slots_and_original_target_bounds():
    with pytest.raises(ValidationError):
        MealPlanProposalRequestDTO(
            starts_on="2026-01-01",
            days=1,
            slots=["BREAKFAST"],
            servings=1,
            breakfast_self_managed=True,
        )
    with pytest.raises(ValidationError):
        MealPlanProposalRequestDTO(
            starts_on="2026-01-01",
            days=1,
            slots=["LUNCH"],
            servings=1,
            breakfast_self_managed=True,
            target_daily_kcal=999,
        )
    with pytest.raises(ValidationError):
        MealPlanProposalRequestDTO(
            starts_on="2026-01-01",
            days=1,
            slots=["LUNCH"],
            servings=1,
            target_daily_protein_g=251,
        )


def test_lunch_preference_is_slot_specific_and_pantry_wins():
    candidates = [{"id": "warm", "name": "Warm"}, {"id": "cold", "name": "Cold"}]
    needs = [{("x", "GRAM"): 1000}, {("y", "GRAM"): 1000}]
    stock = [Stock("x", "GRAM", 1, datetime(2026, 1, 3, tzinfo=UTC))]
    status, items = solve(
        candidates,
        needs,
        [0, 0.07],
        stock,
        date(2026, 1, 1),
        1,
        ["LUNCH"],
        1,
        lunch_scores=[0, 1],
    )
    assert status in {"OPTIMAL", "FEASIBLE"}
    assert [item["recipe_id"] for item in items] == ["warm"]


def test_unknown_nutrition_is_not_penalized_as_zero():
    candidates = [
        {"id": "known", "name": "Known"},
        {"id": "unknown", "name": "Unknown"},
    ]
    needs = [{("x", "GRAM"): 1000}, {("x", "GRAM"): 1000}]
    status, items = solve(
        candidates,
        needs,
        [0, 0.01],
        [],
        date(2026, 1, 1),
        1,
        ["LUNCH"],
        1,
        target_daily_kcal=1000,
        recipe_nutrition=[(500, 20), None],
    )
    assert status in {"OPTIMAL", "FEASIBLE"}
    assert [item["recipe_id"] for item in items] == ["unknown"]


def test_unknown_ingredient_conversion_fails_closed():
    recipe = {"default_servings": 1}
    assert (
        requirements(
            recipe,
            [{"master_ingredient_code": "x", "required_quantity": 1, "unit": "OTHER"}],
            1,
        )
        is None
    )
    assert requirements(recipe, [{"required_quantity": 1, "unit": "GRAM"}], 1) is None


def test_expired_stock_and_quantity_are_not_reused():
    candidates = [{"id": "a", "name": "A"}, {"id": "b", "name": "B"}]
    needs = [{("x", "GRAM"): 1000}, {("y", "GRAM"): 1000}]
    status, items = solve(
        candidates,
        needs,
        [0, 0],
        [
            Stock("x", "GRAM", 1, datetime(2026, 1, 2, tzinfo=UTC)),
            Stock("y", "GRAM", 1, datetime(2026, 1, 3, tzinfo=UTC)),
        ],
        date(2026, 1, 1),
        2,
        ["LUNCH"],
        1,
    )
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
    stocks = [
        Stock("x", "GRAM", 1, datetime(2026, 1, 3, tzinfo=UTC)),
        Stock("y", "GRAM", 1, datetime(2026, 1, 3, tzinfo=UTC)),
    ]
    status, items = solve(
        candidates, needs, [1, 1], stocks, date(2026, 1, 1), 1, ["DINNER"], 1
    )
    assert status in {"OPTIMAL", "FEASIBLE"}
    assert {item["recipe_id"] for item in items} == {"a", "b"}


def test_planned_dates_and_variety_high_and_soft_targets():
    candidates = [
        {"id": "a", "name": "A"},
        {"id": "b", "name": "B"},
        {"id": "c", "name": "C"},
    ]
    needs = [{("x", "GRAM"): 500}, {("y", "GRAM"): 500}, {("z", "GRAM"): 500}]
    stocks = [Stock("x", "GRAM", 2, datetime(2026, 1, 10, tzinfo=UTC))]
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


def test_weekly_stock_selection_respects_expiry_and_batch_quantity():
    start = date(2026, 1, 1)
    candidates = [{"id": name, "name": name} for name in ("early", "late", "other")]
    needs = [{(name, "GRAM"): 1000} for name in ("early", "late", "other")]
    stock = [
        Stock("early", "GRAM", 1, datetime(2026, 1, 2, tzinfo=UTC)),
        Stock("late", "GRAM", 1, datetime(2026, 1, 8, tzinfo=UTC)),
    ]
    status, items = solve(candidates, needs, [0, 0, 2], stock, start, 7, ["LUNCH"], 1)

    assert status == "OPTIMAL"
    early = [item for item in items if item["recipe_id"] == "early"]
    late = [item for item in items if item["recipe_id"] == "late"]
    assert [item["planned_for"] for item in early] == [start]
    assert len(late) == 1
    assert late[0]["planned_for"] < date(2026, 1, 8)
    assert len(items) == 7


def test_weekly_repeat_preference_changes_variety():
    candidates = [
        {"id": "preferred", "name": "Preferred"},
        {"id": "alternative", "name": "Alternative"},
    ]
    args = (candidates, [{}, {}], [2, -1], [], date(2026, 1, 1), 7, ["LUNCH"], 1)
    batch_status, batch = solve(*args, repeat_preference="batch_heavy")
    variety_status, variety = solve(*args, repeat_preference="variety_high")

    assert batch_status == variety_status == "OPTIMAL"
    assert {item["recipe_id"] for item in batch} == {"preferred"}
    assert {item["recipe_id"] for item in variety} == {"preferred", "alternative"}
    assert len(batch) == len(variety) == 7


def test_weekly_unknown_nutrition_is_not_treated_as_zero():
    candidates = [
        {"id": "known", "name": "Known"},
        {"id": "unknown", "name": "Unknown"},
    ]
    status, items = solve(
        candidates,
        [{}, {}],
        [-1, -0.99],
        [],
        date(2026, 1, 1),
        7,
        ["LUNCH"],
        1,
        target_daily_kcal=1000,
        target_daily_protein_g=100,
        recipe_nutrition=[(500, 50), None],
    )

    assert status == "OPTIMAL"
    assert len(items) == 7
    assert {item["recipe_id"] for item in items} == {"unknown"}


def test_weekly_nutrition_targets_apply_to_each_day_not_each_meal():
    candidates = [{"id": "half", "name": "Half"}, {"id": "full", "name": "Full"}]
    status, items = solve(
        candidates,
        [{}, {}],
        [-1, -1],
        [],
        date(2026, 1, 1),
        7,
        ["LUNCH", "DINNER"],
        1,
        target_daily_kcal=1000,
        target_daily_protein_g=100,
        recipe_nutrition=[(500, 50), (1000, 100)],
    )

    assert status == "OPTIMAL"
    assert len(items) == 14
    assert {item["recipe_id"] for item in items} == {"half"}


def test_existing_meal_is_not_proposed_again_and_stock_is_reserved_fefo():
    day = date(2026, 1, 1)
    stock = [Stock("x", "GRAM", 100, datetime(2026, 1, 3, tzinfo=UTC)),
             Stock("x", "KG", 0.2, datetime(2026, 1, 4, tzinfo=UTC))]
    at = datetime(2026, 1, 1, tzinfo=UTC)
    pantry = ProjectedPantry(stock)
    pantry.allocate(at, ("x", "GRAM"), 150000)
    remaining = pantry.remaining_stock(at)
    assert len(remaining) == 1
    assert remaining[0].quantity == 150
    assert stock[0].quantity == 100  # No persistence or mutation of source stock.
    status, items = solve([{"id": "r", "name": "Recipe"}], [{("x", "GRAM"): 150000}],
        [0], remaining, day, 1, ["LUNCH", "DINNER"], 4,
        occupied_positions={(day, "LUNCH")})
    assert status in {"OPTIMAL", "FEASIBLE"}
    assert [item["meal_slot"] for item in items] == ["DINNER"]
    assert items[0]["servings"] == 4


def test_full_day_preserves_existing_meals_without_failure():
    day = date(2026, 1, 1)
    assert solve([], [], [], [], day, 1, ["LUNCH"], 1,
        occupied_positions={(day, "LUNCH")}) == ("OPTIMAL", [])


def test_existing_meals_above_target_do_not_make_soft_target_infeasible():
    day = date(2026, 1, 1)
    status, items = solve(
        [{"id": "dinner", "name": "Dinner"}], [{}], [0], [], day, 1,
        ["LUNCH", "DINNER"], 1, target_daily_kcal=1000,
        recipe_nutrition=[(500, 20)], occupied_positions={(day, "LUNCH")},
        existing_nutrition={day: (8000, 100)},
    )
    assert status in {"OPTIMAL", "FEASIBLE"}
    assert [item["meal_slot"] for item in items] == ["DINNER"]


def test_cooking_servings_do_not_multiply_personal_nutrition_targets():
    recipes = [{"id": "light", "name": "Light"}, {"id": "large", "name": "Large"}]
    kwargs = {"target_daily_kcal": 1000, "recipe_nutrition": [(500, 30), (1500, 90)]}
    results = [solve(recipes, [{("x", "GRAM"): 1000}] * 2, [0, 0], [],
                     date(2026, 1, 1), 1, ["LUNCH", "DINNER"], servings, **kwargs)[1]
               for servings in (1, 4)]
    assert [item["recipe_id"] for item in results[0]] == [item["recipe_id"] for item in results[1]]
    assert all(item["servings"] == 4 for item in results[1])
