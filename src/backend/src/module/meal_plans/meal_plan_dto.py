"""Request and response DTOs for meal-plan persistence."""

from datetime import date, datetime, timedelta
from math import isfinite
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator

from src.model.enum_model import MealPlanItemStatus, MealSlot
from src.module.safety_dto import CulinaryAdaptationDTO, SafetyDiagnosticDTO


class CreateMealPlanRequestDTO(BaseModel):
    """Create one bounded personal meal plan."""

    model_config = ConfigDict(extra="forbid")

    name: str | None = Field(default=None, min_length=1, max_length=255)
    starts_on: date
    ends_on: date

    @model_validator(mode="after")
    def validate_range(self) -> "CreateMealPlanRequestDTO":
        """Reject an inverted planning range before it reaches the database."""
        if self.starts_on > self.ends_on:
            raise ValueError("starts_on must not be after ends_on")
        return self


class CreateMealPlanItemRequestDTO(BaseModel):
    """Add a seeded recipe to one dated meal slot."""

    model_config = ConfigDict(extra="forbid")

    recipe_id: UUID
    planned_for: date
    meal_slot: MealSlot
    servings: float = Field(gt=0)
    recommendation_run_id: UUID | None = None

    @field_validator("servings")
    @classmethod
    def validate_servings(cls, value: float) -> float:
        """Keep quantities suitable for the float persistence column."""
        if not isfinite(value):
            raise ValueError("servings must be finite")
        return value


class UpdateMealPlanItemRequestDTO(BaseModel):
    """Replace or reschedule one existing meal-plan slot."""

    model_config = ConfigDict(extra="forbid")

    recipe_id: UUID | None = None
    planned_for: date | None = None
    meal_slot: MealSlot | None = None
    servings: float | None = Field(default=None, gt=0)
    status: Literal[MealPlanItemStatus.PLANNED, MealPlanItemStatus.SKIPPED] | None = None

    @field_validator("servings")
    @classmethod
    def validate_servings(cls, value: float | None) -> float | None:
        """Reject non-finite updates that database floats would retain."""
        if value is not None and not isfinite(value):
            raise ValueError("servings must be finite")
        return value

    @model_validator(mode="after")
    def validate_change(self) -> "UpdateMealPlanItemRequestDTO":
        """Require an actual replacement or rescheduling change."""
        if not self.model_fields_set:
            raise ValueError("Provide at least one item field to update")
        return self


class MealPlanItemDTO(BaseModel):
    """Public state of one selected meal."""

    id: UUID
    recipe_id: UUID
    recipe_name: str
    media_url: str | None = None
    recommendation_run_id: UUID | None
    planned_for: date
    meal_slot: MealSlot
    servings: float
    status: MealPlanItemStatus


class MealPlanViewDTO(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: UUID
    name: str | None
    starts_on: date
    ends_on: date
    created_at: datetime
    updated_at: datetime


class MealPlanDTO(BaseModel):
    """Public state of a user's meal plan and its ordered slots."""

    id: UUID
    name: str | None
    starts_on: date
    ends_on: date
    items: list[MealPlanItemDTO]


class MealPlanProposalRequestDTO(BaseModel):
    model_config = ConfigDict(extra="forbid")
    starts_on: date
    days: int = Field(ge=1, le=7)
    slots: list[MealSlot] = Field(min_length=1, max_length=4)
    servings: float = Field(gt=0)
    planned_dates: list[date] | None = Field(default=None, min_length=1, max_length=7)
    repeat_preference: Literal["variety_high", "balanced", "batch_heavy"] | None = None
    target_daily_kcal: int | None = Field(default=None, ge=1000, le=4500)
    target_daily_protein_g: int | None = Field(default=None, ge=40, le=250)
    cooking_styles: list[str] | None = Field(default=None, max_length=3)
    loved_ingredients: list[str] | None = Field(default=None, max_length=50)
    breakfast_self_managed: bool = False
    lunch_style: Literal["warm", "cold_quick"] | None = None
    slot_choices: bool = False
    replacing_item_id: UUID | None = None

    @field_validator("planned_dates")
    @classmethod
    def unique_planned_dates(cls, value: list[date] | None) -> list[date] | None:
        if value is None:
            return None
        if len(set(value)) != len(value):
            raise ValueError("planned_dates must be unique")
        return sorted(value)

    @field_validator("servings")
    @classmethod
    def finite_servings(cls, value: float) -> float:
        if not isfinite(value):
            raise ValueError("servings must be finite")
        return value

    @field_validator("slots")
    @classmethod
    def unique_slots(cls, value: list[MealSlot]) -> list[MealSlot]:
        if len(set(value)) != len(value):
            raise ValueError("slots must be unique")
        return value

    @model_validator(mode="after")
    def valid_end_date(self) -> "MealPlanProposalRequestDTO":
        if self.slot_choices and (self.days != 1 or len(self.slots) != 1):
            raise ValueError("slot_choices requires one date and one meal slot")
        if self.replacing_item_id is not None and not self.slot_choices:
            raise ValueError("replacing_item_id requires slot_choices")
        try:
            end_date = self.starts_on + timedelta(days=self.days - 1)
        except OverflowError as exc:
            raise ValueError("planning range exceeds supported dates") from exc
        if self.planned_dates is not None and any(
            day < self.starts_on or day > end_date for day in self.planned_dates
        ):
            raise ValueError("planned_dates must be within the planning range")
        if self.breakfast_self_managed and MealSlot.BREAKFAST in self.slots:
            raise ValueError("self-managed breakfast cannot also be planned")
        return self


class MealPlanProposalItemDTO(BaseModel):
    recipe_id: UUID
    media_url: str | None = None
    recipe_name: str
    planned_for: date
    meal_slot: MealSlot
    servings: float
    missing_ingredients: int | None = None
    personalization_tier: Literal["FIT", "ADAPTABLE"] = "FIT"
    fit_reasons: list[str] = Field(default_factory=list)
    adaptations: list[CulinaryAdaptationDTO] = Field(default_factory=list)


class MealPlanProposalDTO(BaseModel):
    status: Literal["OPTIMAL", "FEASIBLE", "INFEASIBLE", "UNKNOWN"]
    items: list[MealPlanProposalItemDTO]
    warnings: list[str]
    safety_diagnostic: SafetyDiagnosticDTO | None = None


class ConfirmProposalRequestDTO(BaseModel):
    model_config = ConfigDict(extra="forbid")
    items: list[CreateMealPlanItemRequestDTO] = Field(min_length=1, max_length=112)
