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


def _terms(alternatives: str) -> re.Pattern[str]:
    return re.compile(rf"\b(?:{alternatives})\b")


# Match whole culinary terms in NFC text; stripping accents would conflate ốc/óc and mè/me.
ALLERGEN_PATTERNS = {
    "shellfish": _terms(
        r"tôm|tép|cua|ghẹ|rạm|bề bề|mắm ruốc|con ruốc|ốc|hến|nghêu|ngao|sò|hàu|hào sữa|dầu hào|"
        r"trai|trùng trục|vẹm|tu hài|bào ngư|mực|bạch tuộ[ct]|shellfish|shrimps?|prawns?|"
        r"crabs?|lobsters?|crayfish|snails?|clams?|cockles?|scallops?|mussels?|oysters?|"
        r"abalones?|squids?|octopus(?:es)?|cuttlefish"
    ),
    "fish": _terms(
        r"cá|lươn|nước mắm|mắm nêm|mắm bò hóc|surimi|fish|salmon|tuna|anchov(?:y|ies)|"
        r"sardines?|mackerel|tilapia|cod|eels?"
    ),
    "egg": _terms(r"trứng|hột (?:gà|vịt|cút)|lòng (?:đỏ|trắng)|eggs?|egg whites?|yolks?"),
    "soy": _terms(
        r"(?:đậu|đỗ) (?:nành|tương)|(?:đậu|tàu|tầu) (?:phụ|hũ|hủ)|tào phớ|váng đậu|"
        r"nước tương|xì dầu|tương hột|chao (?:đậu|trắng|đỏ|môn)|^chao$|"
        r"soy(?:a|beans?)?|tofu|edamame|tempeh|miso"
    ),
    "peanut": _terms(r"đậu phộng|đậu phụng|lạc|peanuts?|groundnuts?"),
    "sesame": _terms(r"mè|vừng|sesame|tahini|gomasio"),
    "dairy": _terms(
        r"sữa|luyện nhũ|phô mai|phó mát|pho mát|bơ (?:động vật|sữa|mặn)|"
        r"kem (?:sữa|tươi|chua)|dairy|milk|buttermilk|butter|cheese|mozzarella|"
        r"cheddar|parmesan|cream|yogh?urt|whey|casein|(?:sodium )?caseinate"
    ),
    "gluten": _terms(
        r"(?:lúa|bột|bánh) m[ìỳ]|m[ìỳ] (?:căn|trứng|sợi|ý|udon|vằn thắn)|"
        r"lúa mạch|lúa mạch đen|wheat|gluten|barley|rye|seitan|semolina|spaghetti|udon|bread"
    ),
}

# Remove only the homonym, not its whole line: “nấm sò xào hến” still contains shellfish.
_NON_TARGET_PHRASES = {
    "shellfish": _terms(
        r"nấm (?:sò|bào ngư)|oyster mushrooms?|rau càng cua|ốc quế|xoắn ốc|"
        r"tép (?:tỏi|hành|bưởi|cam|chanh)|tỏi tép|ngọc trai"
    ),
    "fish": _terms(r"diếp cá|rau dấp cá|(?:đậu phộng|lạc) da cá|bánh con cá"),
    "egg": _terms(r"trứng (?:cá|tôm|cua|kiến)|đậu trứng cuốc|fish eggs?"),
    "peanut": _terms(r"lạc tiên"),
    "sesame": _terms(r"cá mè"),
    "gluten": _terms(
        r"(?:bánh m[ìỳ]|m[ìỳ] sợi) không (?:chứa )?gluten|"
        r"m[ìỳ] sợi (?:gạo|khoai)|gluten[- ]free(?: bread| spaghetti| udon)?|(?:rice|corn) (?:spaghetti|udon)"
    ),
    "dairy": _terms(
        r"sữa (?:bột )?(?:đậu nành|đậu tương|hạt|hạnh nhân|yến mạch|dừa)|vú sữa|"
        r"(?:mực|hàu|hào|bắp|heo) sữa|"
        r"(?:soy|soya|almond|oat|coconut|rice|cashew) milk|"
        r"(?:peanut|almond|cashew|nut|seed|cocoa|shea|apple) butter|"
        r"coconut cream|cream of tartar"
    ),
}
_NEGATED = re.compile(r"\b(?:không|khong)\s+(?:có|chứa|co|chua)\s+$")


def positive_allergen_in_text(allergen: str, text: str) -> bool:
    """Match an explicit clue, without treating absence as proof of safety."""
    pattern = ALLERGEN_PATTERNS.get(allergen)
    if not pattern:
        return False
    text = normalize_text(text)
    if non_target := _NON_TARGET_PHRASES.get(allergen):
        text = non_target.sub(" ", text)
    return any(not _NEGATED.search(text, 0, match.start()) for match in pattern.finditer(text))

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


def ingredient_allergen_evidence(allergen: str, ingredient: dict[str, Any]) -> tuple[str, str] | None:
    for field in ("cleaned_name", "raw_text", "master_ingredient_name", "name"):
        text = ingredient.get(field)
        if isinstance(text, str) and positive_allergen_in_text(allergen, text):
            return field, text
    # “Bơ” alone also means avocado. Only catalog code 6001 identifies plain dairy butter.
    if allergen == "dairy" and str(ingredient.get("master_ingredient_code")) == "6001":
        return "master_ingredient_code", "6001"
    return None


def known_allergens(ingredient: dict[str, Any]) -> set[str]:
    """Return positive ingredient matches; absence from this set proves nothing."""
    return {key for key in ALLERGEN_PATTERNS if ingredient_allergen_evidence(key, ingredient)}


def allergies_allow(allergies: list[str], ingredients: list[dict[str, Any]]) -> bool:
    """Allow supported no-match allergies without claiming verified absence."""
    for allergy in allergies:
        name = normalize_text(allergy)
        allergen = ALLERGEN_ALIASES.get(name, name)
        if allergen not in ALLERGEN_PATTERNS:
            return False
        if any(ingredient_allergen_evidence(allergen, ingredient) for ingredient in ingredients):
            return False
    return True
