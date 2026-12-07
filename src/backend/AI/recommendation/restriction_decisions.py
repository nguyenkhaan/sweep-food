"""Conservative, per-restriction decisions from the actual recipe lines.

Text matches are positive clues only, not evidence that a product is free of
an allergen. No reviewed product/cross-contact evidence is available here.
"""

import re
from dataclasses import asdict, dataclass
from typing import Any, Literal

from AI.recommendation.allergy import ALLERGEN_ALIASES

DecisionStatus = Literal["CONFLICT", "UNKNOWN", "SUPPORTED_IN_SCOPE"]


@dataclass(frozen=True)
class RestrictionDecision:
    restriction_type: str
    restriction: str
    status: DecisionStatus
    reason: str
    ingredient_id: str | None = None
    ingredient_field: str | None = None
    ingredient_text: str | None = None


def safety_diagnostic(
    recipe_id: str, decisions: list[RestrictionDecision]
) -> dict[str, Any]:
    """Serialize the same decisions used by the candidate gate."""
    return {
        "recipe_id": recipe_id,
        "decisions": [asdict(decision) for decision in decisions],
    }


def safety_detail(recipe_id: str, decisions: list[RestrictionDecision]) -> str:
    """Keep the existing string-shaped HTTP error detail while explaining a block."""
    parts = []
    for decision in decisions:
        if decision.status == "SUPPORTED_IN_SCOPE":
            continue
        line = (
            f" [{decision.ingredient_id or decision.ingredient_field}: {decision.ingredient_text}]"
            if decision.ingredient_text
            else ""
        )
        parts.append(
            f"{decision.restriction} ({decision.status}): {decision.reason}{line}"
        )
    return f"Recipe {recipe_id}: " + "; ".join(parts)


# Match complete ingredient names, not a word inside an ambiguous phrase (for
# example "cá mè", "me", or an unspecified sauce). Master-name mappings are
# not used as proof of the ingredient actually present in the recipe.
_POSITIVE_NAMES = {
    "sesame": r"(?:dầu mè|dầu vừng|mè(?: trắng| đen)?(?: rang)?|vừng(?: trắng| đen)?(?: rang)?|sesame(?: seeds?| oil)?|tahini)",
    "shellfish": r"(?:tôm(?: sú| biển| tươi)?|cua|ghẹ|sò|ngao|nghêu|hàu|mực|shrimp|prawns?|crab)",
    "soy": r"(?:đậu nành|đậu tương|đậu phụ|đậu hũ|tàu hũ|nước tương|xì dầu|soybeans?|tofu|lecithin\s*\(\s*soy(?:beans?)?\s*\))",
    "peanut": r"(?:đậu phộng(?: rang)?|lạc(?: rang)?|peanuts?)",
    "fish": r"(?:nước mắm|fish sauce)",
    "egg": r"(?:trứng gà|trứng vịt|chicken eggs?|duck eggs?)",
    "dairy": r"(?:sữa bò|phô mai|bơ sữa|milk|cheese|whey|casein|sodium caseinate|luyện nhũ)",
    "gluten": r"(?:lúa mì|bột mì|wheat|barley|rye)",
}
_POSITIVE_PATTERNS = {
    key: re.compile(pattern, re.IGNORECASE) for key, pattern in _POSITIVE_NAMES.items()
}
VEGETARIAN_SCENARIOS = frozenset({"an_chay_ram_mung_mot", "an_chay", "chay"})


def restriction_decisions(
    ingredients: list[dict[str, Any]], allergies: list[str], scenarios: list[str]
) -> list[RestrictionDecision]:
    """Explain allergy and health restrictions; never infer negative evidence.

    Vegetarian and preference filtering retains its existing separate rules.
    Names in a recipe are not product-variant or cross-contact evidence.
    """
    decisions: list[RestrictionDecision] = []
    for restriction in dict.fromkeys(value.strip().casefold() for value in allergies):
        allergen = ALLERGEN_ALIASES.get(restriction, restriction)
        pattern = _POSITIVE_PATTERNS.get(allergen)
        match = None
        if pattern is not None:
            for ingredient in ingredients:
                if not isinstance(ingredient, dict):
                    continue
                for field in ("cleaned_name", "raw_text", "name"):
                    value = ingredient.get(field)
                    if isinstance(value, str) and pattern.fullmatch(value.strip()):
                        match = (ingredient, field, value)
                        break
                if match:
                    break
        if match:
            ingredient, field, text = match
            identifier = ingredient.get("id")
            decisions.append(
                RestrictionDecision(
                    "allergy",
                    restriction,
                    "CONFLICT",
                    "Dòng công thức ghi thành phần xung đột.",
                    str(identifier) if identifier is not None else None,
                    field,
                    text,
                )
            )
        else:
            decisions.append(
                RestrictionDecision(
                    "allergy",
                    restriction,
                    "UNKNOWN",
                    "Chưa có bằng chứng về thành phần sản phẩm và tiếp xúc chéo cho dị ứng này.",
                )
            )
    for scenario in dict.fromkeys(value.strip().casefold() for value in scenarios):
        if scenario != "custom" and scenario not in VEGETARIAN_SCENARIOS:
            decisions.append(
                RestrictionDecision(
                    "health_condition",
                    scenario,
                    "UNKNOWN",
                    "Chưa có tiêu chí cá nhân và bằng chứng được duyệt để đánh giá tình trạng này.",
                )
            )
    return decisions
