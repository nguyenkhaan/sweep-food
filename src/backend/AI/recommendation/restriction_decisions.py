"""Conservative, per-restriction decisions from the actual recipe lines.

Text matches are positive clues only, not evidence that a product is free of
an allergen. No reviewed product/cross-contact evidence is available here.
"""
from dataclasses import asdict, dataclass
from typing import Any, Literal

from AI.recommendation.allergy import (
    ALLERGEN_ALIASES,
    ALLERGEN_PATTERNS,
    positive_allergen_in_text,
)
from AI.recommendation.culinary_adaptations import evaluate_health_condition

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



def safety_diagnostic(recipe_id: str, decisions: list[RestrictionDecision]) -> dict[str, Any]:
    """Serialize the same decisions used by the candidate gate."""
    return {"recipe_id": recipe_id, "decisions": [asdict(decision) for decision in decisions]}


def safety_detail(recipe_id: str, decisions: list[RestrictionDecision]) -> str:
    """Keep the existing string-shaped HTTP error detail while explaining a block."""
    parts = []
    for decision in decisions:
        if decision.status == "SUPPORTED_IN_SCOPE" or (
            decision.restriction_type == "allergy" and decision.status == "UNKNOWN"
            and ALLERGEN_ALIASES.get(decision.restriction, decision.restriction) in ALLERGEN_PATTERNS
        ):
            continue
        line = f" [{decision.ingredient_id or decision.ingredient_field}: {decision.ingredient_text}]" if decision.ingredient_text else ""
        parts.append(f"{decision.restriction} ({decision.status}): {decision.reason}{line}")
    return f"Recipe {recipe_id}: " + "; ".join(parts)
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
        match = None
        for ingredient in ingredients:
            if not isinstance(ingredient, dict):
                continue
            for field in ("cleaned_name", "raw_text", "master_ingredient_name", "name"):
                value = ingredient.get(field)
                if isinstance(value, str) and positive_allergen_in_text(allergen, value):
                    match = (ingredient, field, value)
                    break
            if match:
                break
        if match:
            ingredient, field, text = match
            identifier = ingredient.get("id")
            decisions.append(RestrictionDecision(
                "allergy", restriction, "CONFLICT", "Dòng công thức ghi thành phần xung đột.",
                str(identifier) if identifier is not None else None, field, text,
            ))
        else:
            decisions.append(RestrictionDecision(
                "allergy", restriction, "UNKNOWN",
                "Chưa có bằng chứng về thành phần sản phẩm và tiếp xúc chéo cho dị ứng này.",
            ))
    for scenario in dict.fromkeys(value.strip().casefold() for value in scenarios):
        if scenario != "custom" and scenario not in VEGETARIAN_SCENARIOS:
            ev = evaluate_health_condition(scenario, {}, ingredients)
            status: DecisionStatus = (
                "CONFLICT"
                if ev.tier == "CONFLICT"
                else "SUPPORTED_IN_SCOPE"
                if ev.tier in {"FIT", "ADAPTABLE"}
                else "UNKNOWN"
            )
            decisions.append(
                RestrictionDecision(
                    "health_condition",
                    scenario,
                    status,
                    ev.reason,
                    ev.conflict_ingredient_id,
                    ev.conflict_field,
                    ev.conflict_text,
                )
            )
    return decisions
