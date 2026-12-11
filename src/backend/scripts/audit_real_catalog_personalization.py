"""Audit personalization tier distribution and Route A/C latency on the real 1,075-recipe catalog."""

from __future__ import annotations

import json
import statistics
import time
from collections import Counter
from datetime import date
from pathlib import Path

from AI.meal_planning.optimizer import Stock, requirements, solve
from AI.recommendation.dispatch_router import build_stratified_solver_pool
from AI.recommendation.engine import RecommendationEngine
from AI.recommendation.scenario_rules import evaluate_candidate_restrictions

AI_DATA = Path(__file__).resolve().parents[1] / "AI" / "data"


def _load_real_snapshot():
    recipes = json.loads((AI_DATA / "catalog" / "recipes.json").read_text(encoding="utf-8"))
    raw_ing = json.loads((AI_DATA / "catalog" / "recipe_ingredients.json").read_text(encoding="utf-8"))
    master_list = json.loads((AI_DATA / "master_ingredients" / "master_ingredients_nutrition.json").read_text(encoding="utf-8"))

    by_recipe: dict[str, list[dict]] = {}
    for row in raw_ing:
        rid = str(row.get("recipe_id") or "")
        by_recipe.setdefault(rid, []).append(row)

    master_by_code = {str(m["source_code"]): m for m in master_list if m.get("source_code")}
    return type(
        "RealSnapshot",
        (),
        {
            "recipes": recipes,
            "recipes_by_id": {str(r["id"]): r for r in recipes},
            "ingredients": raw_ing,
            "ingredients_by_recipe": by_recipe,
            "categories_map": {},
            "master_by_code": master_by_code,
            "master_alias_index": {},
            "revision": "real-catalog-audit",
        },
    )()


def main() -> None:
    snap = _load_real_snapshot()
    total = len(snap.recipes)
    print(f"Loaded {total} real recipes.")

    profiles = [
        ("nguoi_tieu_duong", {"scenario_types": ["nguoi_tieu_duong"], "diet": "balanced"}),
        ("nguoi_cao_huyet_ap", {"scenario_types": ["nguoi_cao_huyet_ap"], "diet": "balanced"}),
        ("nguoi_benh_gout", {"scenario_types": ["nguoi_benh_gout"], "diet": "balanced"}),
        ("nguoi_dau_da_day", {"scenario_types": ["nguoi_dau_da_day"], "diet": "balanced"}),
        ("an_kieng_keto_lowcarb", {"scenario_types": ["an_kieng_keto_lowcarb"], "diet": "balanced"}),
        ("nguoi_soi_than", {"scenario_types": ["nguoi_soi_than"], "diet": "balanced"}),
        ("an_chay (flexible)", {"scenario_types": ["an_chay"], "diet": "vegetarian"}),
        ("tieu_duong + shellfish", {"scenario_types": ["nguoi_tieu_duong"], "allergies": ["shellfish"], "diet": "balanced"}),
    ]

    for label, prof in profiles:
        counts = Counter()
        sample_adaptable = []
        for r in snap.recipes:
            rows = snap.ingredients_by_recipe.get(str(r["id"]), [])
            ok, _, adapts, tier = evaluate_candidate_restrictions(r, rows, snap.categories_map, prof)
            counts[tier if ok else "CONFLICT"] += 1
            if ok and tier == "ADAPTABLE" and len(sample_adaptable) < 3 and adapts:
                sample_adaptable.append((r.get("name"), getattr(adapts[0], "message_vi", str(adapts[0]))))
        print(
            f"- {label:24s}: FIT={counts['FIT']:4d} ({counts['FIT']/total*100:5.1f}%) | "
            f"ADAPTABLE={counts['ADAPTABLE']:4d} ({counts['ADAPTABLE']/total*100:5.1f}%) | "
            f"CONFLICT={counts['CONFLICT']:4d} ({counts['CONFLICT']/total*100:5.1f}%)"
        )
        if label == "nguoi_tieu_duong":
            for name, g in sample_adaptable:
                print(f"    sample ADAPTABLE: {name} -> {g}")

    # Route A latency benchmark (5 runs)
    model_path = AI_DATA / "training" / "lgbm_contextual.txt"
    engine = RecommendationEngine(snap, model_path=model_path if model_path.exists() else None)
    pantry_req = {
        "items": [
            {"name": "thịt gà", "code": "7001", "quantity_g": 400, "hours_to_expire": 12},
            {"name": "cà chua", "code": "4002", "quantity_g": 300, "hours_to_expire": 24},
        ],
        "household_size": 2,
        "scenario_types": ["nguoi_tieu_duong"],
    }
    route_a_times = []
    for _ in range(5):
        t0 = time.perf_counter()
        _ = engine.recommend(pantry_req)
        route_a_times.append((time.perf_counter() - t0) * 1000)

    # Route C latency benchmark (5 runs)
    candidates, needs, scores, tiers = [], [], [], []
    for r in snap.recipes:
        rows = snap.ingredients_by_recipe.get(str(r["id"]), [])
        ok, _, _, tier = evaluate_candidate_restrictions(r, rows, snap.categories_map, {"scenario_types": ["nguoi_tieu_duong"], "diet": "balanced"})
        if not ok:
            continue
        req = requirements(r, rows, 2)
        if req is not None:
            candidates.append(r)
            needs.append(req)
            scores.append(0.5)
            tiers.append(tier)
    route_c_times = []
    for _ in range(5):
        t0 = time.perf_counter()
        idx = build_stratified_solver_pool(candidates, scores, tiers, snap.ingredients_by_recipe, pantry_req["items"], k=64)
        status, items = solve(
            [candidates[i] for i in idx],
            [needs[i] for i in idx],
            [scores[i] for i in idx],
            [Stock("7001", "GRAM", 400, date(2026, 1, 2))],
            date(2026, 1, 1),
            7,
            ["LUNCH", "DINNER"],
            2,
        )
        route_c_times.append((time.perf_counter() - t0) * 1000)

    print(f"Route A (1,075 recipes): p50={statistics.median(route_a_times):.1f}ms, max={max(route_a_times):.1f}ms")
    print(f"Route C (K=64, 7-day):   p50={statistics.median(route_c_times):.1f}ms, max={max(route_c_times):.1f}ms, status={status}, items={len(items)}")


if __name__ == "__main__":
    main()
