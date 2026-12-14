"""Local QA/QC E2E smoke script for Recommendation Personalization & Dispatch Routing (R1-R16)."""

from __future__ import annotations

import time
from datetime import UTC, date, datetime
from uuid import uuid4

from AI.meal_planning.optimizer import requirements, solve
from AI.meal_planning.pantry import Stock
from AI.recommendation.culinary_adaptations import evaluate_health_condition
from AI.recommendation.dispatch_router import (
    build_stratified_solver_pool,
    normalize_stock_expiry,
    normalize_stock_quantity_g,
)
from AI.recommendation.engine import RecommendationEngine
from AI.recommendation.profile_reranker import compute_profile_adjustment
from AI.recommendation.scenario_rules import evaluate_candidate_restrictions
from src.module.user.nutrition_profile import parse_personalization_context


def _sample_catalog() -> tuple[list[dict], dict[str, list[dict]]]:
    recipes = [
        {
            "id": str(uuid4()),
            "name": "Chè đậu xanh đường phèn",
            "default_servings": 2,
            "estimated_cooking_minutes": 30,
            "calories_per_serving": 420,
            "protein_per_serving": 10,
            "sugar_per_serving": 38,
        },
        {
            "id": str(uuid4()),
            "name": "Thịt kho tàu",
            "default_servings": 2,
            "estimated_cooking_minutes": 45,
            "calories_per_serving": 550,
            "protein_per_serving": 28,
            "sugar_per_serving": 8,
        },
        {
            "id": str(uuid4()),
            "name": "Canh cải bó xôi nấu tôm",
            "default_servings": 2,
            "estimated_cooking_minutes": 15,
            "calories_per_serving": 180,
            "protein_per_serving": 16,
            "sugar_per_serving": 2,
        },
        {
            "id": str(uuid4()),
            "name": "Nấm bào ngư xào sả ớt",
            "default_servings": 2,
            "estimated_cooking_minutes": 15,
            "calories_per_serving": 210,
            "protein_per_serving": 12,
            "sugar_per_serving": 3,
        },
        {
            "id": str(uuid4()),
            "name": "Ức gà áp chảo bông cải xanh",
            "default_servings": 2,
            "estimated_cooking_minutes": 20,
            "calories_per_serving": 360,
            "protein_per_serving": 42,
            "sugar_per_serving": 2,
        },
    ]
    ingredients = {
        recipes[0]["id"]: [
            {"cleaned_name": "đậu xanh", "master_ingredient_code": "101", "estimated_weight_g": 150, "unit": "GRAM", "ingredient_role": "core"},
            {"cleaned_name": "đường", "master_ingredient_code": "102", "estimated_weight_g": 45, "unit": "GRAM", "ingredient_role": "core"},
        ],
        recipes[1]["id"]: [
            {"cleaned_name": "thịt ba chỉ", "master_ingredient_code": "201", "estimated_weight_g": 300, "unit": "GRAM", "ingredient_role": "core"},
            {"cleaned_name": "đường", "master_ingredient_code": "102", "estimated_weight_g": 10, "unit": "GRAM", "ingredient_role": "seasoning"},
            {"cleaned_name": "nước mắm", "master_ingredient_code": "202", "estimated_weight_g": 20, "unit": "ML", "ingredient_role": "seasoning"},
        ],
        recipes[2]["id"]: [
            {"cleaned_name": "cải bó xôi", "master_ingredient_code": "301", "estimated_weight_g": 200, "unit": "GRAM", "ingredient_role": "core"},
            {"cleaned_name": "tôm tươi", "master_ingredient_code": "302", "estimated_weight_g": 150, "unit": "GRAM", "ingredient_role": "core"},
        ],
        recipes[3]["id"]: [
            {"cleaned_name": "nấm bào ngư", "master_ingredient_code": "401", "estimated_weight_g": 250, "unit": "GRAM", "ingredient_role": "core"},
            {"cleaned_name": "dầu hào", "master_ingredient_code": "402", "estimated_weight_g": 15, "unit": "ML", "ingredient_role": "seasoning"},
        ],
        recipes[4]["id"]: [
            {"cleaned_name": "ức gà", "master_ingredient_code": "501", "estimated_weight_g": 250, "unit": "GRAM", "ingredient_role": "core"},
            {"cleaned_name": "bông cải xanh", "master_ingredient_code": "502", "estimated_weight_g": 200, "unit": "GRAM", "ingredient_role": "core"},
        ],
    }
    return recipes, ingredients


def main() -> None:
    recipes, ingredients = _sample_catalog()

    # R1-R3: 3-tier health condition & Allergy CONFLICT override
    ev_sugar_conflict = evaluate_health_condition("nguoi_tieu_duong", recipes[0], ingredients[recipes[0]["id"]])
    assert ev_sugar_conflict.tier == "CONFLICT", f"Expected CONFLICT for sweet-core dessert, got {ev_sugar_conflict}"

    ev_sugar_adapt = evaluate_health_condition("nguoi_tieu_duong", recipes[1], ingredients[recipes[1]["id"]])
    assert ev_sugar_adapt.tier == "ADAPTABLE" and ev_sugar_adapt.adaptations, "Expected ADAPTABLE with sugar guidance"

    ev_kidney_conflict = evaluate_health_condition("nguoi_soi_than", recipes[2], ingredients[recipes[2]["id"]])
    assert ev_kidney_conflict.tier == "CONFLICT", "Expected CONFLICT for spinach (high oxalate) in nguoi_soi_than"

    ok_allergy, _, _, _ = evaluate_candidate_restrictions(
        recipes[2],
        ingredients[recipes[2]["id"]],
        {},
        {"allergies": ["shellfish"], "scenario_types": ["nguoi_tieu_duong"]},
    )
    assert not ok_allergy, "Allergy CONFLICT must override Health ADAPTABLE/FIT"

    # R4-R5: Flexible vegetarian + mushroom false-positive fix
    ok_veg, _, veg_adapt, veg_tier = evaluate_candidate_restrictions(
        recipes[3],
        ingredients[recipes[3]["id"]],
        {},
        {"diet": "vegetarian", "scenario_types": ["an_chay"]},
    )
    assert ok_veg and veg_tier == "ADAPTABLE" and veg_adapt, "Expected flexible vegetarian seasoning swap for dầu hào"

    # R6-R7: Profile re-ranking & Parse personalization context
    ctx = parse_personalization_context({"diet": "high_protein", "health_conditions": ["nguoi_soi_than"]})
    delta_hp, _ = compute_profile_adjustment(recipes[4], ingredients[recipes[4]["id"]], {}, diet="high_protein", profile_ctx=ctx.as_dict())
    delta_lc, _ = compute_profile_adjustment(recipes[4], ingredients[recipes[4]["id"]], {}, diet="low_calorie", profile_ctx=ctx.as_dict())
    assert delta_hp > 0, f"Expected positive boost for high_protein chicken breast, got {delta_hp}"
    assert delta_hp != delta_lc

    # R9-R11: StockNormalizer, Dispatch Router, Stratified 4-Bucket Pool (K=64), Calibrated CP-SAT
    now = datetime(2026, 1, 1, 12, tzinfo=UTC)
    norm_g = normalize_stock_quantity_g(1.5, "KG")
    norm_ml = normalize_stock_quantity_g(1.0, "LITER")
    _hrs, exp = normalize_stock_expiry(None, now)
    assert norm_g == 1500.0 and norm_ml == 1000.0 and exp is not None

    # Route A latency check (< 150 ms)
    t0 = time.perf_counter()
    snap = type("Snap", (), {"recipes": recipes, "ingredients": [r for rows in ingredients.values() for r in rows], "ingredients_by_recipe": ingredients, "categories_map": {}, "master_by_code": {}, "master_alias_index": {}, "revision": "smoke-test"})()
    engine = RecommendationEngine(snap)
    _ = engine.recommend({"items": [{"name": "ức gà", "code": "501", "quantity_g": 500, "hours_to_expire": 12}], "household_size": 2}, profile_context=ctx.as_dict())
    route_a_ms = (time.perf_counter() - t0) * 1000
    assert route_a_ms < 150.0, f"Route A exceeded 150 ms SLA: {route_a_ms:.1f} ms"

    # Route C 7-day CP-SAT latency check (< 1.5 s)
    t1 = time.perf_counter()
    pool_idx = build_stratified_solver_pool(recipes, [0.8, 0.7, 0.6, 0.9, 0.95], ["FIT"] * 5, ingredients, [], k=64)
    pool_recipes = [recipes[i] for i in pool_idx]
    pool_needs = [requirements(r, ingredients[r["id"]], 2) or {} for r in pool_recipes]
    status, plan_items = solve(
        pool_recipes,
        pool_needs,
        [0.8] * len(pool_recipes),
        [Stock("501", "GRAM", 1000, datetime(2026, 1, 3, tzinfo=UTC))],
        date(2026, 1, 1),
        7,
        ["LUNCH", "DINNER"],
        2,
    )
    route_c_ms = (time.perf_counter() - t1) * 1000
    assert status in {"OPTIMAL", "FEASIBLE"} and len(plan_items) > 0
    assert route_c_ms < 2000.0, f"Route C exceeded 2.0s E2E SLA (1.5s solver + overhead): {route_c_ms:.1f} ms"

    print(f"QA/QC SMOKE PASSED: Route A={route_a_ms:.1f}ms (<150ms), Route C={route_c_ms:.1f}ms (<2000ms), status={status}, items={len(plan_items)}")


if __name__ == "__main__":
    main()
