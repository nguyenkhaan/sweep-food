"""Explanations for one blocked, actually evaluated recipe."""

from typing import Literal

from pydantic import BaseModel


class RestrictionDecisionDTO(BaseModel):
    restriction_type: Literal["allergy", "health_condition", "avoid_ingredient", "diet"]
    restriction: str
    status: Literal["CONFLICT", "UNKNOWN", "SUPPORTED_IN_SCOPE"]
    reason: str
    ingredient_id: str | None = None
    ingredient_field: str | None = None
    ingredient_text: str | None = None


class SafetyDiagnosticDTO(BaseModel):
    recipe_id: str
    decisions: list[RestrictionDecisionDTO]
