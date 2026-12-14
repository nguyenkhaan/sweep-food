"""Read-only CP-SAT meal selection with batch-level inventory accounting."""

from collections import defaultdict
from dataclasses import dataclass, replace
from datetime import date, timedelta
from decimal import ROUND_CEILING, ROUND_FLOOR, Decimal, InvalidOperation
from typing import Any

from ortools.sat.python import cp_model

from AI.kitchen_measures import gram_factor
from AI.scaling import DRINKING_WATER_CODE, is_excluded_scope, scale_canonical_quantity


@dataclass(frozen=True)
class Stock:
    code: str
    unit: str
    quantity: float
    expires_on: date
    name: str = ""
    hours_to_expire: float = 999.0


def _amount(value: object, unit: str, rounding: str, code: str) -> tuple[str, int] | None:
    try:
        amount = Decimal(str(value))
        if not amount.is_finite() or amount <= 0:
            return None
        unit = unit.upper()
        factor = gram_factor(unit, code)
        if factor is not None:
            unit, amount = "GRAM", amount * Decimal(str(factor))
        elif unit == "LITER":
            unit, amount = "ML", amount * 1000
        if unit not in {"GRAM", "ML", "PIECE", "PACK"}:
            return None
        n = int((amount * 1000).to_integral_value(rounding=rounding))
        return (unit, n) if 0 < n <= 1_000_000_000 else None
    except (InvalidOperation, ValueError, TypeError, OverflowError):
        return None


def requirements(
    recipe: dict[str, Any], rows: list[dict[str, Any]], servings: float
) -> dict[tuple[str, str], int] | None:
    """Reject lines that cannot be accounted for without guessing conversions."""
    try:
        base = Decimal(str(recipe.get("default_servings")))
        scale = Decimal(str(servings)) / base
        if not base.is_finite() or base <= 0 or not scale.is_finite():
            return None
    except (InvalidOperation, ValueError, TypeError, ZeroDivisionError):
        return None
    totals: dict[tuple[str, str], int] = defaultdict(int)
    for row in rows:
        if is_excluded_scope(row):
            continue
        code = str(row.get("master_ingredient_code") or "").strip().removesuffix(".0")
        if code == DRINKING_WATER_CODE:
            continue
        unit = str(row.get("unit") or "").upper()
        try:
            quantity = Decimal(str(row.get("required_quantity")))
            if not quantity.is_finite() or quantity <= 0:
                return None
            scaled = scale_canonical_quantity(
                quantity,
                unit,
                scale,
                seasoning=str(row.get("ingredient_role") or "").lower()
                in {"seasoning", "garnish"},
                round_unscaled_fractional=True,
            )
        except (InvalidOperation, ValueError, TypeError):
            return None
        parsed = _amount(scaled, unit, ROUND_CEILING, code)
        if not code or parsed is None:
            return None
        totals[(code, parsed[0])] += parsed[1]
    return dict(totals) if totals else None


def reserve_stock(stock: list[Stock], demands: list[tuple[date, dict[tuple[str, str], int]]]) -> list[Stock]:
    """Allocate existing planned dishes first, in date/FEFO order, without writes."""
    balances = []
    for batch in sorted(stock, key=lambda item: item.expires_on):
        parsed = _amount(batch.quantity, batch.unit, ROUND_FLOOR, batch.code)
        if parsed is not None:
            balances.append([batch, parsed[0], parsed[1]])
    for day, needs in sorted(demands, key=lambda item: item[0]):
        for (code, unit), amount in needs.items():
            for balance in balances:
                batch, base_unit, remaining = balance
                if batch.code != code or base_unit != unit or batch.expires_on <= day:
                    continue
                used = min(amount, remaining)
                balance[2] -= used
                amount -= used
                if amount <= 0:
                    break
    return [replace(batch, unit=unit, quantity=amount / 1000)
            for batch, unit, amount in balances if amount > 0]


def solve(
    candidates: list[dict[str, Any]],
    needs: list[dict[tuple[str, str], int]],
    scores: list[float],
    stock: list[Stock],
    starts_on: date,
    days: int,
    slots: list[str],
    servings: float,
    *,
    planned_dates: list[date] | None = None,
    repeat_preference: str = "balanced",
    target_daily_kcal: int | None = None,
    target_daily_protein_g: int | None = None,
    recipe_nutrition: list[tuple[int, int] | None] | None = None,
    lunch_scores: list[int] | None = None,
    occupied_positions: set[tuple[date, str]] | None = None,
    existing_nutrition: dict[date, tuple[int, int] | None] | None = None,
) -> tuple[str, list[dict[str, Any]]]:
    model = cp_model.CpModel()
    active_dates = (
        planned_dates
        if planned_dates
        else [starts_on + timedelta(days=d) for d in range(days)]
    )
    occupied_positions = occupied_positions or set()
    existing_nutrition = existing_nutrition or {}
    positions = [(day, slot) for day in active_dates for slot in slots
                 if (day, slot) not in occupied_positions]
    if not positions:
        return "OPTIMAL", []
    x = {
        (p, r): model.new_bool_var(f"x_{p}_{r}")
        for p in range(len(positions))
        for r in range(len(candidates))
    }
    for p in range(len(positions)):
        slot_sum = sum(x[p, r] for r in range(len(candidates)))
        model.add(slot_sum >= 1)
        model.add(slot_sum <= 2)
    objective = []
    for p in range(len(positions)):
        extra = model.new_bool_var(f"extra_dish_{p}")
        model.add(sum(x[p, r] for r in range(len(candidates))) - 1 <= extra)
        objective.append(-10_000 * extra)
    repeat_penalty = {
        "variety_high": -700_000,
        "balanced": -300_000,
        "batch_heavy": -50_000,
    }.get(repeat_preference, -300_000)
    for r, score in enumerate(scores):
        score_int = max(-500_000, min(500_000, round(float(score) * 50_000)))
        uses = sum(x[p, r] for p in range(len(positions)))
        if repeat_preference == "variety_high" and len(candidates) >= len(positions):
            model.add(uses <= 2)
        repeated = model.new_int_var(0, len(positions), f"repeat_{r}")
        model.add(repeated >= uses - 1)
        objective.append(repeat_penalty * repeated)
        objective.extend(score_int * x[p, r] for p in range(len(positions)))
        if lunch_scores is not None:
            objective.extend(
                1_000 * lunch_scores[r] * x[p, r]
                for p, (_, slot) in enumerate(positions)
                if slot == "LUNCH"
            )

    if (
        target_daily_kcal is not None or target_daily_protein_g is not None
    ) and recipe_nutrition is not None:
        pos_by_day: dict[date, list[int]] = defaultdict(list)
        for p, (day, _) in enumerate(positions):
            pos_by_day[day].append(p)
        for day_idx, (day, day_positions) in enumerate(pos_by_day.items()):
            fixed = existing_nutrition.get(day, (0, 0))
            if fixed is None:
                continue
            # Unknown selected nutrition is not zero: omit the day's nutrition
            # penalties unless every selected recipe has usable evidence.
            unknown = sum(
                x[p, r]
                for p in day_positions
                for r in range(len(candidates))
                if recipe_nutrition[r] is None
            )
            complete = model.new_bool_var(f"nutrition_complete_{day_idx}")
            model.add(unknown == 0).only_enforce_if(complete)
            model.add(unknown >= 1).only_enforce_if(complete.Not())
            if target_daily_kcal is not None:
                day_kcal = fixed[0] + sum(
                    recipe_nutrition[r][0] * x[p, r]
                    for p in day_positions
                    for r in range(len(candidates))
                    if recipe_nutrition[r] is not None
                )
                low_band = int(target_daily_kcal * 0.88)
                high_band = int(target_daily_kcal * 1.12)
                under_kcal = model.new_int_var(0, 6000, f"under_kcal_{day_idx}")
                # Existing meals can already exceed the target by more than a
                # fixed allowance; the nutrition target must remain soft.
                max_added_kcal = len(day_positions) * sum(sorted(
                    (value[0] for value in recipe_nutrition if value is not None),
                    reverse=True,
                )[:2])
                over_kcal = model.new_int_var(
                    0, max(0, fixed[0] + max_added_kcal - high_band),
                    f"over_kcal_{day_idx}",
                )
                model.add(day_kcal + under_kcal >= low_band).only_enforce_if(complete)
                model.add(day_kcal - over_kcal <= high_band).only_enforce_if(complete)
                model.add(under_kcal == 0).only_enforce_if(complete.Not())
                model.add(over_kcal == 0).only_enforce_if(complete.Not())
                # Weight strictly smaller than FEFO urgency * grams
                objective.append(-800 * under_kcal)
                objective.append(-800 * over_kcal)
            if target_daily_protein_g is not None:
                day_prot = fixed[1] + sum(
                    recipe_nutrition[r][1] * x[p, r]
                    for p in day_positions
                    for r in range(len(candidates))
                    if recipe_nutrition[r] is not None
                )
                under_prot = model.new_int_var(0, 500, f"under_prot_{day_idx}")
                model.add(
                    day_prot + under_prot >= target_daily_protein_g
                ).only_enforce_if(complete)
                model.add(under_prot == 0).only_enforce_if(complete.Not())
                objective.append(-3_000 * under_prot)
    # Soft meal budgets keep the daily target from accumulating in one meal.
    # Product defaults, normalized over the selected schedule; never hard limits.
    weights = {"BREAKFAST": 25, "LUNCH": 35, "DINNER": 30, "SNACK": 10}
    denominator = sum(weights.get(slot, 25) for slot in slots) or 1
    if recipe_nutrition is not None:
        for p, (_, slot) in enumerate(positions):
            known = model.new_bool_var(f"meal_nutrition_known_{p}")
            unknown = sum(x[p, r] for r in range(len(candidates)) if recipe_nutrition[r] is None)
            model.add(unknown == 0).only_enforce_if(known)
            model.add(unknown >= 1).only_enforce_if(known.Not())
            for nutrient, target, penalty in ((0, target_daily_kcal, 400),
                                               (1, target_daily_protein_g, 1500)):
                if target is None:
                    continue
                budget = round(target * weights.get(slot, 25) / denominator)
                actual = sum(value[nutrient] * x[p, r]
                             for r, value in enumerate(recipe_nutrition) if value is not None)
                bound = max(target, sum(sorted((value[nutrient] for value in recipe_nutrition
                                                if value is not None), reverse=True)[:2]))
                deviation = model.new_int_var(0, bound, f"meal_gap_{p}_{nutrient}")
                model.add(deviation >= actual - budget).only_enforce_if(known)
                model.add(deviation >= budget - actual).only_enforce_if(known)
                model.add(deviation == 0).only_enforce_if(known.Not())
                objective.append(-penalty * deviation)
    keys = {k for req in needs for k in req}
    for key in keys:
        max_demand = sum(sorted((req.get(key, 0) for req in needs), reverse=True)[:2])
        if not max_demand:
            continue
        relevant = [
            (i, batch, _amount(batch.quantity, batch.unit, ROUND_FLOOR, batch.code))
            for i, batch in enumerate(stock)
            if batch.code == key[0]
        ]
        allocations: dict[int, list[Any]] = defaultdict(list)
        for p, (day, _) in enumerate(positions):
            demand = sum(req.get(key, 0) * x[p, r] for r, req in enumerate(needs))
            parts = []
            for i, batch, amount in relevant:
                if amount is None or amount[0] != key[1] or batch.expires_on <= day:
                    continue
                v = model.new_int_var(
                    0, min(amount[1], max_demand), f"stock_{i}_{p}_{key[0]}_{key[1]}"
                )
                allocations[i].append(v)
                parts.append(v)
                urgency = max(1, 8 - (batch.expires_on - day).days)
                objective.append(urgency * v)
            purchase = model.new_int_var(0, max_demand, f"buy_{p}_{key[0]}_{key[1]}")
            model.add(sum(parts) + purchase == demand)
            objective.append(-3 * purchase)
        for i, variables in allocations.items():
            parsed = _amount(stock[i].quantity, stock[i].unit, ROUND_FLOOR, stock[i].code)
            model.add(sum(variables) <= parsed[1])
    # Greedy warm-start hint for fast CDCL convergence
    if candidates and positions:
        ranked_idx = sorted(range(len(candidates)), key=lambda i: scores[i], reverse=True)
        for p in range(len(positions)):
            chosen = ranked_idx[p % len(ranked_idx)]
            for r in range(len(candidates)):
                model.add_hint(x[p, r], 1 if r == chosen else 0)
    model.maximize(sum(objective))
    solver = cp_model.CpSolver()
    solver.parameters.max_time_in_seconds = 1.5
    solver.parameters.num_search_workers = 2
    status = solver.solve(model)
    status_name = {
        cp_model.OPTIMAL: "OPTIMAL",
        cp_model.FEASIBLE: "FEASIBLE",
        cp_model.INFEASIBLE: "INFEASIBLE",
    }.get(status, "UNKNOWN")
    if status_name not in {"OPTIMAL", "FEASIBLE"}:
        return status_name, []
    items = []
    for p, (day, slot) in enumerate(positions):
        for r, recipe in enumerate(candidates):
            if solver.value(x[p, r]):
                items.append(
                    {
                        "recipe_id": recipe["id"],
                        "recipe_name": recipe["name"],
                        "planned_for": day,
                        "meal_slot": slot,
                        "servings": servings,
                    }
                )
    return status_name, items
