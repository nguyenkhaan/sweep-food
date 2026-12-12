"""Positive allergen clues; missing matches and cross-contact remain unknown.

FDA identifies casein, sodium caseinate and whey as milk proteins, and gives
lecithin (soy) as a source-specific example:
https://www.fda.gov/consumers/consumer-updates/have-food-allergies-read-label
FDA also identifies wheat, barley and rye as gluten sources:
https://www.fda.gov/food/nutrition-education-resources-materials/gluten-and-food-labeling
The catalog's master ingredient 10008 lists "luyện nhũ" as condensed milk.
Unqualified lecithin has multiple possible sources and is not mapped to soy.
This module does not establish that a product is safe for any individual.
"""

from __future__ import annotations

import re
from typing import Any

from AI.ingredient_names import normalize_text

# These are deliberately positive clues, not an exhaustive list of sources.
ALLERGEN_PATTERNS: dict[str, tuple[str, ...]] = {
    "sesame": (r"\bmè\b", r"\bvừng\b", r"\bsesame\b", r"\btahini\b"),
    "soy": (r"\bđậu nành\b", r"\bđậu tương\b", r"\bđậu phụ\b", r"\bđậu hũ\b", r"\btàu hũ\b", r"\bnước tương\b", r"\bxì dầu\b", r"\bsoy\b", r"\btofu\b", r"\bsoy(?:bean)? lecithin\b", r"\blecithin\s*\(\s*soy(?:bean)?s?\s*\)"),
    "peanut": (r"\bđậu phộng\b", r"\blạc\b", r"\bpeanut\b"),
    "shellfish": (r"\btôm\b", r"\bcua\b", r"\bghẹ\b", r"\bsò\b", r"\bngao\b", r"\bhàu\b", r"\bdầu hào\b", r"\bdầu hàu\b", r"\bmực\b", r"\bshellfish\b"),
    "fish": (r"\bcá\b", r"\bnước mắm\b", r"\bfish\b"),
    "egg": (r"\btrứng\b", r"\begg\b"),
    "dairy": (r"\bsữa\b", r"\bphô mai\b", r"\bbơ sữa\b", r"\bdairy\b", r"\bmilk\b", r"\bcheese\b", r"\bwhey\b", r"\bcasein\b", r"\bsodium caseinate\b", r"\bluyện nhũ\b"),
    "gluten": (r"\blúa mì\b", r"\bbột mì\b", r"\bwheat\b", r"\bgluten\b", r"\bbarley\b", r"\brye\b"),
}

_COMPILED_PATTERNS = {
    key: tuple(re.compile(pattern, re.IGNORECASE) for pattern in patterns)
    for key, patterns in ALLERGEN_PATTERNS.items()
}


def positive_allergen_in_text(allergen: str, text: str) -> bool:
    """Match an explicit clue, without treating absence as proof of safety."""
    text = normalize_text(text)
    for pattern in _COMPILED_PATTERNS.get(allergen, ()):
        for match in pattern.finditer(text):
            prefix = text[max(0, match.start() - 24):match.start()]
            if allergen == "sesame" and re.search(r"\bcá\s+$", prefix):
                continue
            if re.search(r"\b(?:không|khong)\s+(?:có|chứa|co|chua)\s+$", prefix):
                continue
            return True
    return False

# Aliases normalize profile terminology only; wheat is conservatively treated
# as gluten because the existing profile vocabulary has no separate wheat key.
ALLERGEN_ALIASES = {
    "milk": "dairy", "sữa": "dairy",
    "eggs": "egg", "trứng": "egg",
    "soybean": "soy", "soybeans": "soy", "đậu nành": "soy",
    "peanuts": "peanut", "đậu phộng": "peanut", "lạc": "peanut",
    "sesame seeds": "sesame", "mè": "sesame", "vừng": "sesame",
    "cá": "fish", "hải sản có vỏ": "shellfish",
    "wheat": "gluten", "lúa mì": "gluten",
}


def known_allergens(ingredient: dict[str, Any]) -> set[str]:
    """Return positive text matches; absence from this set proves nothing."""
    text = " ".join(
        str(ingredient.get(key) or "").casefold()
        for key in ("cleaned_name", "raw_text", "master_ingredient_name", "name")
    )
    return {allergen for allergen in _COMPILED_PATTERNS if positive_allergen_in_text(allergen, text)}


def allergies_allow(allergies: list[str], ingredients: list[dict[str, Any]]) -> bool:
    """Allow supported no-match allergies without claiming verified absence."""
    for allergy in allergies:
        name = normalize_text(allergy)
        allergen = ALLERGEN_ALIASES.get(name, name)
        if allergen not in _COMPILED_PATTERNS:
            return False
        if any(allergen in known_allergens(ingredient) for ingredient in ingredients):
            return False
    return True
