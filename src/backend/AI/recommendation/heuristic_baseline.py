"""Expert domain heuristic baseline ranker.

Implements the rule-based benchmark scoring formula using:
- Continuous Quantity Elasticity (elastic_match_score)
- Core Ingredient Deficits (missing_core_count)
- Zero-Waste Food Expiry Urgency (urgency_weighted_score)
"""

from __future__ import annotations

from typing import Any

from AI.recommendation.ingredient_roles import IngredientRole, classify_ingredient_role
from AI.recommendation.quantity_elasticity import compute_quantity_elasticity


def compute_domain_heuristic_score(
    pantry: dict[str, Any],
    recipe: dict[str, Any],
    recipe_ingredients: list[dict[str, Any]],
) -> float:
    """Compute expert domain heuristic ranking score."""
    pantry_items = pantry.get("items", [])

    household_size = float(pantry.get("household_size") or 4.0)
    try:
        raw_servings = float(recipe.get("default_servings") or 4.0)
        default_servings = raw_servings if raw_servings > 0 else 4.0
    except (ValueError, TypeError):
        default_servings = 4.0
    scale_factor = household_size / default_servings

    pantry_by_code: dict[str, dict[str, Any]] = {}
    pantry_by_name: dict[str, dict[str, Any]] = {}
    for item in pantry_items:
        code = str(item.get("code") or "").strip()
        name = (item.get("name") or "").strip().lower()
        for index, key in ((pantry_by_code, code), (pantry_by_name, name)):
            if not key:
                continue
            current = index.get(key)
            if current is None:
                index[key] = dict(item)
                continue
            first_qty, second_qty = current.get("quantity_g"), item.get("quantity_g")
            current["quantity_g"] = (
                None
                if first_qty is None or second_qty is None
                else float(first_qty) + float(second_qty)
            )
            first_hours = current.get("hours_to_expire")
            second_hours = item.get("hours_to_expire")
            if first_hours is None:
                current["hours_to_expire"] = second_hours
            elif second_hours is not None:
                current["hours_to_expire"] = min(
                    float(first_hours), float(second_hours)
                )
            current["is_staple"] = bool(current.get("is_staple")) and bool(
                item.get("is_staple")
            )

    elastic_scores: list[float] = []
    missing_core_count = 0
    urgency_score = 0.0
    scored_urgent_stock: set[tuple[str, str]] = set()

    for ing in recipe_ingredients:
        c = str(ing.get("master_ingredient_code") or "").strip()
        n = (ing.get("cleaned_name") or "").strip().lower()
        base_g = float(ing.get("estimated_weight_g") or 100.0)
        req_g = base_g * scale_factor

        role = classify_ingredient_role(n, c if c else None)

        p_item = pantry_by_code.get(c) or pantry_by_name.get(n)
        raw_avail = p_item.get("quantity_g") if p_item else 0.0
        avail_g = req_g if raw_avail is None else float(raw_avail or 0.0)

        el = compute_quantity_elasticity(avail_g, req_g, n, role)

        if role != IngredientRole.STAPLE_SPICE:
            elastic_scores.append(el["elastic_score"])
            if not el["usable"] and role in (
                IngredientRole.CORE_PROTEIN,
                IngredientRole.CORE_PRODUCE,
            ):
                missing_core_count += 1

        if p_item and not p_item.get("is_staple", False):
            stock_code = str(p_item.get("code") or "").strip()
            stock_key = ("code", stock_code) if stock_code else ("name", n)
            if stock_key in scored_urgent_stock:
                continue
            scored_urgent_stock.add(stock_key)
            raw_hours = p_item.get("hours_to_expire")
            hours = float(raw_hours) if raw_hours is not None else 999.0
            if 0 <= hours <= 48.0:
                urgency_score += max(0.0, (72.0 - hours) / 72.0)

    avg_elastic = sum(elastic_scores) / len(elastic_scores) if elastic_scores else 1.0
    total_ings = max(1.0, float(len(recipe_ingredients)))

    heuristic_score = (
        0.45 * min(2.0, urgency_score)
        + 0.35 * avg_elastic
        - 0.20 * (missing_core_count / total_ings)
    )

    return float(heuristic_score)
