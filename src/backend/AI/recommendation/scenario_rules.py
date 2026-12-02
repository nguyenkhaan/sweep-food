"""Conservative profile constraints for recommendation and planning.

These filters do not constitute medical advice or product safety guarantees.
"""

from __future__ import annotations

import csv
import re
from functools import lru_cache
from pathlib import Path
from typing import Any

from AI.recommendation.allergy import allergies_allow

ROOT_DATA = Path(__file__).resolve().parent.parent / "data"
MASTER_CSV = ROOT_DATA / "master_ingredients" / "master_ingredients_nutrition.csv"

ANIMAL_CATEGORIES: frozenset[str] = frozenset({
    "Thịt và sản phẩm chế biến",
    "Thủy sản và sản phẩm chế biến",
    "Trứng và sản phẩm chế biến",
})

ANIMAL_KEYWORDS: list[str] = [
    r"\bthịt\b", r"\bcá\b", r"\btôm\b", r"\bcua\b", r"\bmực\b", r"\bgà\b", r"\bvịt\b",
    r"\bheo\b", r"\blợn\b", r"\bbò\b", r"\btrứng\b", r"\bmỡ lợn\b", r"\bmỡ heo\b",
    r"\bmỡ bò\b", r"\bmỡ gà\b", r"\bmỡ động vật\b", r"\bngao\b", r"\bsò\b",
    r"\bốc\b", r"\bhến\b", r"\bhàu\b", r"\blòng\b", r"\bgan\b", r"\bcật\b", r"\bdạ dày\b",
    r"\bnội tạng\b", r"\bdê\b", r"\bcừu\b", r"\bbê\b", r"\blươn\b", r"\bếch\b",
    r"\bchả lụa\b", r"\bpate\b", r"\blạp xưởng\b", r"\bbò viên\b", r"\bcá viên\b",
    r"\bmắm tôm\b", r"\bmắm tép\b", r"\bmắm cá\b", r"\bmắm ruốc\b", r"\bmắm nêm\b", r"\bdầu hào\b",
]

GOUT_KEYWORDS: list[str] = [
    r"\bbò\b", r"\bbê\b", r"\bcừu\b", r"\bdê\b", r"\bcua\b", r"\bghẹ\b",
    r"\btôm\b", r"\bsò\b", r"\bngao\b", r"\bhàu\b", r"\blòng\b", r"\bgan\b",
    r"\bcật\b", r"\bdạ dày\b", r"\bnội tạng\b",
]

SPICY_KEYWORDS: list[str] = [
    r"\bớt\b", r"\bsa tế\b", r"\btương ớt\b", r"\bớt bột\b", r"\bcà ri\b", r"\bmù tạt\b",
]


@lru_cache(maxsize=1)
def default_master_category_map() -> dict[str, str]:
    """Load default category_vi mapping for master codes from bundle."""
    if not MASTER_CSV.exists():
        return {}
    with MASTER_CSV.open(encoding="utf-8-sig", newline="") as fh:
        return {row["code"]: row.get("category_vi", "") for row in csv.DictReader(fh)}


# Remove only complete plant/vegetarian ingredient phrases, never an entire
# mixed ingredient line that may also name meat.
_PLANT_PHRASES = re.compile(
    r"\b(?:nấm (?:đùi gà|chân gà|mỡ)|đậu gà|tép tỏi|khoai mỡ|xà lách mỡ)\b"
    r"|\b(?:nước mắm|dầu hào|mắm (?:tôm|tép|cá|ruốc|nêm)|"
    r"thịt(?: (?:bò|gà|heo|lợn|vịt))?|cá(?: (?:hồi|thu|lóc))?|"
    r"tôm|cua|mực|trứng|chả lụa|pate|lạp xưởng|bò viên|cá viên)\s+chay\b"
)


def _animal_texts(ing: dict[str, Any]) -> tuple[str, ...]:
    return tuple(
        _PLANT_PHRASES.sub(" ", str(ing.get(key) or "").strip().casefold())
        for key in ("cleaned_name", "raw_text", "master_ingredient_name", "name")
    )


def _texts(ing: dict[str, Any]) -> tuple[str, str]:
    return (ing.get("cleaned_name") or "").strip().lower(), (ing.get("raw_text") or "").strip().lower()


def has_animal_ingredients(
    recipe_ings: list[dict[str, Any]],
    categories: dict[str, str] | None = None,
) -> bool:
    """Return True if any recipe ingredient contains animal meat, seafood, eggs, or animal fat."""
    cat_map = default_master_category_map() if categories is None else categories
    for ing in recipe_ings:
        code = str(ing.get("master_ingredient_code") or "").strip()
        if cat_map.get(code, "") in ANIMAL_CATEGORIES:
            return True
        texts = _animal_texts(ing)
        if any(re.search(pat, text) for pat in ANIMAL_KEYWORDS for text in texts):
            return True
        if any("nước mắm" in text for text in texts):
            return True
        if any(re.search(r"\bmỡ\b", text) for text in texts):
            return True
    return False


def has_gout_forbidden_ingredients(
    recipe_ings: list[dict[str, Any]],
    categories: dict[str, str] | None = None,
) -> bool:
    """Detect coarse purine-related clues, not a clinical prohibition or clearance."""
    cat_map = default_master_category_map() if categories is None else categories
    for ing in recipe_ings:
        code = str(ing.get("master_ingredient_code") or "").strip()
        texts = _animal_texts(ing)
        if cat_map.get(code, "") in {"Thịt và sản phẩm chế biến", "Thủy sản và sản phẩm chế biến"}:
            return True
        if any(re.search(pat, text) for pat in GOUT_KEYWORDS for text in texts):
            return True
    return False


def is_spicy(recipe_ings: list[dict[str, Any]]) -> bool:
    """Return True if recipe contains strong spicy ingredients."""
    for ing in recipe_ings:
        clean_n, raw_t = _texts(ing)
        if any(re.search(p, clean_n) or re.search(p, raw_t) for p in SPICY_KEYWORDS):
            if "ớt chuông" in clean_n or "ớt chuông" in raw_t:
                continue
            return True
    return False


def candidate_is_safe(
    cand: dict[str, Any],
    recipe_ings: list[dict[str, Any]],
    categories: dict[str, str] | None,
    request: dict[str, Any],
) -> bool:
    """Apply every profile restriction; unknown evidence is not a negative finding."""
    if not recipe_ings or any(not isinstance(ing, dict) for ing in recipe_ings):
        return False
    if any(
        str(cand.get(flag, "0")).strip().lower() in ("1", "true")
        for flag in ("nutrition_anomaly_flag", "incomplete_flag")
    ):
        return False

    def strings(key: str) -> list[str] | None:
        value = request.get(key, [])
        if not isinstance(value, (list, tuple)) or any(
            not isinstance(item, str) or not item.strip() for item in value
        ):
            return None
        return [item.strip().casefold() for item in value]

    scenarios = strings("scenario_types")
    allergies = strings("allergies")
    dislikes = strings("disliked_ingredients")
    restrictions = strings("dietary_restrictions")
    if any(value is None for value in (scenarios, allergies, dislikes, restrictions)):
        return False
    assert scenarios is not None and allergies is not None
    assert dislikes is not None and restrictions is not None
    primary = request.get("scenario_type", "custom")
    if not isinstance(primary, str) or not primary.strip():
        return False
    scenarios.append(primary.strip().casefold())

    diet = request.get("diet")
    if diet is not None:
        if not isinstance(diet, str) or not diet.strip():
            return False
        restrictions.append(diet.strip().casefold())
    allowed_diets = {"balanced", "high_protein", "low_calorie", "more_veg", "vegetarian"}
    if any(diet not in allowed_diets for diet in restrictions):
        return False
    if "vegetarian" in restrictions:
        scenarios.append("an_chay")

    # Every ingredient must have an identifiable record, including optional lines.
    for ing in recipe_ings:
        names = [
            str(ing.get(key) or "").strip().casefold()
            for key in ("cleaned_name", "raw_text", "master_ingredient_name", "name")
        ]
        if not any(names):
            return False
        if any(dislike in name for dislike in dislikes for name in names):
            return False

    if not allergies_allow(allergies, recipe_ings):
        return False

    vegetarian = {"an_chay_ram_mung_mot", "an_chay", "chay"}
    for scenario in scenarios:
        if scenario == "custom":
            continue
        if scenario in vegetarian:
            cat_map = default_master_category_map() if categories is None else categories
            if "ăn chay" not in str(cand.get("diet_tags") or "").casefold():
                return False
            if any(
                not cat_map.get(str(ing.get("master_ingredient_code") or "").strip())
                for ing in recipe_ings
            ):
                return False
            if has_animal_ingredients(recipe_ings, cat_map):
                return False
        else:
            # Health profiles carry condition names but no validated, individual
            # meal targets or GI triggers. Catalog nutrient estimates/coverage do
            # not establish complete, validated ingredient-level provenance.
            # Daily guidance cannot be turned into a per-recipe cutoff; neither
            # zero nor an absent keyword proves suitability. Gout/GI keyword
            # helpers above are clues, not complete clinical decision rules.
            # Diabetes: https://www.niddk.nih.gov/health-information/diabetes/overview/healthy-living-with-diabetes
            # Sodium: https://www.heart.org/en/healthy-living/healthy-eating/eat-smart/sodium/how-much-sodium-should-i-eat-per-day
            # Keto: https://diabetes.org/food-nutrition/eating-for-diabetes-management
            # Gout: https://rheumatology.org/patients/gout
            # GI: https://www.niddk.nih.gov/health-information/digestive-diseases/indigestion-dyspepsia/eating-diet-nutrition
            return False
    return True
