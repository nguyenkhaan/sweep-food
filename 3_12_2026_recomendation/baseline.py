"""Measure pantry retrieval and current safety gating against the local bundle.

Run with src/backend/.venv/Scripts/python.exe 3_12_2026_recomendation/baseline.py
from the repository root. The result contains synthetic inputs only.
"""
from __future__ import annotations

import hashlib
import json
import sys
from pathlib import Path

BACKEND = Path(__file__).resolve().parent.parent / "src" / "backend"
sys.path.insert(0, str(BACKEND))

from AI.catalog.master_index import merge_pantry_items, resolve_pantry_items
from AI.catalog.snapshot import load_snapshot_from_bundle
from AI.recommendation.allergy import known_allergens
from AI.recommendation.candidate_generator import CandidateGenerator
from AI.recommendation.scenario_rules import candidate_is_safe

BUNDLE = BACKEND / "AI" / "data"
FILES = (
    "catalog/recipes.json",
    "catalog/recipe_ingredients.json",
    "catalog/catalog_manifest.json",
    "master_ingredients/master_ingredients_nutrition.json",
)
PROFILES = {
    "unrestricted": {},
    "sesame": {"allergies": ["sesame"]},
    "shellfish": {"allergies": ["shellfish"]},
    "fish": {"allergies": ["fish"]},
    "diabetes": {"scenario_types": ["nguoi_tieu_duong"]},
    "sesame_and_diabetes": {
        "allergies": ["sesame"],
        "scenario_types": ["nguoi_tieu_duong"],
    },
}
PANTRIES = {
    "empty": [],
    "chicken_urgent": [
        {"name": "ức gà", "quantity_g": 200, "hours_to_expire": 12},
    ],
    "multiple_lots": [
        {"name": "thịt ba chỉ", "quantity_g": 150, "hours_to_expire": 12},
        {"name": "thịt ba chỉ", "quantity_g": 120, "hours_to_expire": 72},
        {"name": "trứng", "quantity_g": 200, "hours_to_expire": 48},
    ],
    "tofu_tomato": [
        {"name": "đậu phụ", "quantity_g": 300, "hours_to_expire": 24},
        {"name": "cà chua", "quantity_g": 150, "hours_to_expire": 36},
    ],
    "sauce_ambiguous": [
        {"name": "ức gà", "quantity_g": 200, "hours_to_expire": 12},
        {"name": "nước xốt", "quantity_g": 50, "hours_to_expire": 72},
    ],
    "pilot_chicken_sesame": [
        {"name": "thịt gà xay", "quantity_g": 200, "hours_to_expire": 12},
    ],
    "pilot_tofu_sesame_shellfish": [
        {"name": "đậu hũ", "quantity_g": 300, "hours_to_expire": 24},
    ],
    "pilot_chicken_noodles": [
        {"name": "thịt gà", "quantity_g": 200, "hours_to_expire": 12},
        {"name": "bún gạo khô", "quantity_g": 200, "hours_to_expire": 72},
    ],
    "pilot_chicken_mushroom": [
        {"name": "Má đùi gà", "quantity_g": 50},
        {"name": "Nấm bào ngư", "quantity_g": 50},
    ],
    "pilot_tofu_clam": [
        {"name": "đậu hũ", "quantity_g": 300, "hours_to_expire": 24},
    ],
}


def main() -> None:
    snapshot = load_snapshot_from_bundle(BUNDLE)
    generator = CandidateGenerator(snapshot.recipes, snapshot.ingredients)
    categories = {
        code: str(row.get("category_vi") or "")
        for code, row in snapshot.master_by_code.items()
    }
    cases = {}
    for name, items in PANTRIES.items():
        resolved = resolve_pantry_items(merge_pantry_items(items), snapshot.master_alias_index)
        candidates = generator.retrieve_candidates(resolved, top_n=35)
        results = {}
        for profile_name, profile in PROFILES.items():
            allowed = []
            for recipe in candidates:
                recipe_id = str(recipe["id"])
                rows = snapshot.ingredients_by_recipe.get(recipe_id, [])
                if candidate_is_safe(recipe, rows, categories, profile):
                    allowed.append(recipe_id)
            results[profile_name] = {
                "allowed": len(allowed),
                "blocked": len(candidates) - len(allowed),
                "allowed_recipe_ids": allowed,
            }
        sesame_clues = []
        for recipe in candidates:
            recipe_id = str(recipe["id"])
            for row in snapshot.ingredients_by_recipe.get(recipe_id, []):
                if "sesame" in known_allergens(row):
                    sesame_clues.append({
                        "recipe_id": recipe_id,
                        "ingredient_id": str(row.get("id") or ""),
                        "raw_text": row.get("raw_text"),
                    })
        cases[name] = {
            "input_items": items,
            "resolved_items": resolved,
            "retrieved_recipe_ids": [str(recipe["id"]) for recipe in candidates],
            "profiles": results,
            "positive_sesame_text_clues_not_clearance": sesame_clues,
        }
    result = {
        "catalog_revision_label_unverified": snapshot.revision,
        "bundle_sha256": {
            name: hashlib.sha256((BUNDLE / name).read_bytes()).hexdigest()
            for name in FILES
        },
        "recipe_count": len(snapshot.recipes),
        "ingredient_line_count": len(snapshot.ingredients),
        "retrieval_top_n": 35,
        "cases": cases,
    }
    print(json.dumps(result, ensure_ascii=False, sort_keys=True, indent=2))


if __name__ == "__main__":
    main()
