"""Conservative profile constraints for recommendation and planning.

These filters do not constitute medical advice or product safety guarantees.
"""

from __future__ import annotations

import csv
import re
from functools import lru_cache
from pathlib import Path
from typing import Any

from AI.recommendation.allergy import ALLERGEN_ALIASES, known_allergens
from AI.recommendation.restriction_decisions import (
    VEGETARIAN_SCENARIOS,
    RestrictionDecision,
    restriction_decisions,
)

ROOT_DATA = Path(__file__).resolve().parent.parent / "data"
MASTER_CSV = ROOT_DATA / "master_ingredients" / "master_ingredients_nutrition.csv"

ANIMAL_CATEGORIES: frozenset[str] = frozenset(
    {
        "Thịt và sản phẩm chế biến",
        "Thủy sản và sản phẩm chế biến",
        "Trứng và sản phẩm chế biến",
    }
)

ANIMAL_KEYWORDS: list[str] = [
    r"\bthịt\b",
    r"\bcá\b",
    r"\btôm\b",
    r"\bcua\b",
    r"\bmực\b",
    r"\bgà\b",
    r"\bvịt\b",
    r"\bheo\b",
    r"\blợn\b",
    r"\bbò\b",
    r"\btrứng\b",
    r"\bmỡ lợn\b",
    r"\bmỡ heo\b",
    r"\bmỡ bò\b",
    r"\bmỡ gà\b",
    r"\bmỡ động vật\b",
    r"\bngao\b",
    r"\bsò\b",
    r"\bốc\b",
    r"\bhến\b",
    r"\bhàu\b",
    r"\blòng\b",
    r"\bgan\b",
    r"\bcật\b",
    r"\bdạ dày\b",
    r"\bnội tạng\b",
    r"\bdê\b",
    r"\bcừu\b",
    r"\bbê\b",
    r"\blươn\b",
    r"\bếch\b",
    r"\bchả lụa\b",
    r"\bpate\b",
    r"\blạp xưởng\b",
    r"\bbò viên\b",
    r"\bcá viên\b",
    r"\bmắm tôm\b",
    r"\bmắm tép\b",
    r"\bmắm cá\b",
    r"\bmắm ruốc\b",
    r"\bmắm nêm\b",
    r"\bdầu hào\b",
]

GOUT_KEYWORDS: list[str] = [
    r"\bbò\b",
    r"\bbê\b",
    r"\bcừu\b",
    r"\bdê\b",
    r"\bcua\b",
    r"\bghẹ\b",
    r"\btôm\b",
    r"\bsò\b",
    r"\bngao\b",
    r"\bhàu\b",
    r"\blòng\b",
    r"\bgan\b",
    r"\bcật\b",
    r"\bdạ dày\b",
    r"\bnội tạng\b",
]

SPICY_KEYWORDS: list[str] = [
    r"\bớt\b",
    r"\bsa tế\b",
    r"\btương ớt\b",
    r"\bớt bột\b",
    r"\bcà ri\b",
    r"\bmù tạt\b",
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
    return (ing.get("cleaned_name") or "").strip().lower(), (
        ing.get("raw_text") or ""
    ).strip().lower()


def _animal_clue(ing: dict[str, Any], categories: dict[str, str]) -> bool:
    code = str(ing.get("master_ingredient_code") or "").strip()
    if categories.get(code) in ANIMAL_CATEGORIES:
        return True
    return any(
        "nước mắm" in text
        or re.search(r"\bmỡ\b", text)
        or any(re.search(pattern, text) for pattern in ANIMAL_KEYWORDS)
        for text in _animal_texts(ing)
    )


def has_animal_ingredients(
    recipe_ings: list[dict[str, Any]],
    categories: dict[str, str] | None = None,
) -> bool:
    """Return True if any recipe ingredient contains animal meat, seafood, eggs, or animal fat."""
    cat_map = default_master_category_map() if categories is None else categories
    return any(_animal_clue(ing, cat_map) for ing in recipe_ings)


def has_gout_forbidden_ingredients(
    recipe_ings: list[dict[str, Any]],
    categories: dict[str, str] | None = None,
) -> bool:
    """Detect coarse purine-related clues, not a clinical prohibition or clearance."""
    cat_map = default_master_category_map() if categories is None else categories
    for ing in recipe_ings:
        code = str(ing.get("master_ingredient_code") or "").strip()
        texts = _animal_texts(ing)
        if cat_map.get(code, "") in {
            "Thịt và sản phẩm chế biến",
            "Thủy sản và sản phẩm chế biến",
        }:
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
    decisions_out: list[RestrictionDecision] | None = None,
) -> bool:
    """Apply every profile restriction; unknown evidence is not a negative finding."""
    invalid_ingredients = not recipe_ings or any(
        not isinstance(ing, dict) for ing in recipe_ings
    )
    invalid_recipe = any(
        str(cand.get(flag, "0")).strip().lower() in ("1", "true")
        for flag in ("nutrition_anomaly_flag", "incomplete_flag")
    )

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
    allowed_diets = {
        "balanced",
        "high_protein",
        "low_calorie",
        "more_veg",
        "vegetarian",
    }
    if any(diet not in allowed_diets for diet in restrictions):
        return False
    if "vegetarian" in restrictions:
        scenarios.append("an_chay")

    decisions = restriction_decisions(recipe_ings, allergies, scenarios)
    instructions = cand.get("instructions")
    steps = instructions.get("steps", []) if isinstance(instructions, dict) else []
    step_texts = []
    if isinstance(steps, list):
        for step in steps:
            if isinstance(step, str):
                step_texts.append(step)
            elif isinstance(step, dict):
                text = step.get("text") or step.get("content")
                if isinstance(text, str) and text.strip():
                    step_texts.append(text)
    # Step text may be rewritten or describe an optional ingredient. It can
    # withhold a dish, but a keyword is not proof of an allergen's presence.
    for index, decision in enumerate(decisions):
        if decision.restriction_type != "allergy" or decision.status != "UNKNOWN":
            continue
        allergen = ALLERGEN_ALIASES.get(decision.restriction, decision.restriction)
        step = next(
            (
                text
                for text in step_texts
                if allergen in known_allergens({"raw_text": text})
            ),
            None,
        )
        if step:
            decisions[index] = RestrictionDecision(
                "allergy",
                decision.restriction,
                "UNKNOWN",
                f"Bước nấu nhắc đến thành phần cần kiểm tra: {step}",
            )
    for dislike in dict.fromkeys(dislikes):
        for ing in recipe_ings or []:
            if not isinstance(ing, dict):
                continue
            match = next(
                (
                    (field, str(ing[field]).strip())
                    for field in (
                        "cleaned_name",
                        "raw_text",
                        "master_ingredient_name",
                        "name",
                    )
                    if ing.get(field) and dislike in str(ing[field]).strip().casefold()
                ),
                None,
            )
            if match:
                field, text = match
                identifier = ing.get("id")
                decisions.append(
                    RestrictionDecision(
                        "avoid_ingredient",
                        dislike,
                        "CONFLICT",
                        "Dòng công thức khớp với nguyên liệu được chọn để tránh.",
                        str(identifier) if identifier is not None else None,
                        field,
                        text,
                    )
                )
                break
        else:
            step = next(
                (text for text in step_texts if dislike in text.casefold()), None
            )
            if step:
                decisions.append(
                    RestrictionDecision(
                        "avoid_ingredient",
                        dislike,
                        "UNKNOWN",
                        f"Bước nấu nhắc đến nguyên liệu cần kiểm tra: {step}",
                    )
                )
            elif not step_texts:
                decisions.append(
                    RestrictionDecision(
                        "avoid_ingredient",
                        dislike,
                        "UNKNOWN",
                        "Thiếu bước nấu để kiểm tra nguyên liệu được chọn để tránh.",
                    )
                )
    if VEGETARIAN_SCENARIOS.intersection(scenarios) and step_texts:
        step = next(
            (text for text in step_texts if _animal_clue({"raw_text": text}, {})), None
        )
        if step:
            decisions.append(
                RestrictionDecision(
                    "diet",
                    "vegetarian",
                    "UNKNOWN",
                    f"Bước nấu có thành phần cần kiểm tra chế độ chay: {step}",
                )
            )
    if VEGETARIAN_SCENARIOS.intersection(scenarios):
        cat_map = default_master_category_map() if categories is None else categories
        clue = next(
            (
                ing
                for ing in recipe_ings
                if isinstance(ing, dict) and _animal_clue(ing, cat_map)
            ),
            None,
        )
        if clue is not None:
            # A category or a loose name is grounds to withhold, not proof
            # of the composition of an actual package.
            text = str(clue.get("raw_text") or clue.get("cleaned_name") or "").strip()
            field = "raw_text" if clue.get("raw_text") else "cleaned_name"
            decisions.append(
                RestrictionDecision(
                    "diet",
                    "vegetarian",
                    "UNKNOWN",
                    "Dòng nguyên liệu có dấu hiệu nguồn gốc động vật; chưa xác minh chế độ chay.",
                    str(clue["id"]) if clue.get("id") else None,
                    field if text else None,
                    text or None,
                )
            )
        elif (
            invalid_ingredients
            or "ăn chay" not in str(cand.get("diet_tags") or "").casefold()
            or any(
                not cat_map.get(str(ing.get("master_ingredient_code") or "").strip())
                for ing in recipe_ings
            )
        ):
            decisions.append(
                RestrictionDecision(
                    "diet",
                    "vegetarian",
                    "UNKNOWN",
                    "Thiếu phân loại công thức chay hoặc phân loại nguyên liệu.",
                )
            )
    if decisions_out is not None:
        decisions_out.extend(decisions)
    if invalid_ingredients or invalid_recipe:
        return False

    # Every ingredient must have an identifiable record, including optional lines.
    for ing in recipe_ings:
        names = [
            str(ing.get(key) or "").strip().casefold()
            for key in ("cleaned_name", "raw_text", "master_ingredient_name", "name")
        ]
        if not any(names):
            return False

    return all(decision.status == "SUPPORTED_IN_SCOPE" for decision in decisions)
