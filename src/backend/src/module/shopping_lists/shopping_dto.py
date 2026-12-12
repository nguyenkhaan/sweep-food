"""Request and response DTOs for shopping lists and purchase confirmation."""

from datetime import date, datetime
from math import isfinite
from typing import Annotated, Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator

from src.model.enum_model import MealSlot, MeasurementUnit, ShoppingListStatus, StorageMode


def _require_timezone(value: datetime | None) -> datetime | None:
    if value is not None and (value.tzinfo is None or value.utcoffset() is None):
        raise ValueError("Datetime values must include a timezone")
    return value


class CartTargetDTO(BaseModel):
    """Total still needed from shopping (not an increment, nor a pantry amount)."""

    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)
    name: str = Field(min_length=1, max_length=255)
    quantity: float = Field(gt=0, allow_inf_nan=False)
    unit: MeasurementUnit


class ShoppingMealScopeDTO(BaseModel):
    model_config = ConfigDict(extra="forbid")
    planned_for: date
    meal_slot: MealSlot


class GenerateShoppingListRequestDTO(BaseModel):
    """Generate one shopping list from an owned meal plan."""

    model_config = ConfigDict(extra="forbid")

    meal_plan_id: UUID
    meal_scope: list[ShoppingMealScopeDTO] | None = Field(default=None, min_length=1, max_length=28)

    @field_validator("meal_scope")
    @classmethod
    def unique_meals(cls, value: list[ShoppingMealScopeDTO] | None) -> list[ShoppingMealScopeDTO] | None:
        if value is not None and len({(item.planned_for, item.meal_slot) for item in value}) != len(value):
            raise ValueError("meal_scope must not contain duplicate meals")
        return value


class ShoppingPreviewLineDTO(BaseModel):
    name: str
    required_quantity: float
    available_quantity: float
    covered_by_cart: float
    missing_quantity: float
    unit: MeasurementUnit


class ShoppingPreviewDTO(BaseModel):
    items: list[ShoppingPreviewLineDTO]


class GenerateShoppingListResponseDTO(BaseModel):
    """Metadata for a generated shopping list; items are read separately."""

    id: UUID
    meal_plan_id: UUID | None
    status: ShoppingListStatus
    generated_at: datetime | None


class CreateShoppingItemRequestDTO(BaseModel):
    """Add one manual reminder item that does not yet change inventory."""

    model_config = ConfigDict(extra="forbid")

    master_ingredient_id: UUID | None = None
    custom_name: str | None = Field(default=None, min_length=1, max_length=255)
    quantity: float = Field(gt=0)
    unit: MeasurementUnit
    estimated_cost: float | None = Field(default=None, ge=0)

    @model_validator(mode="after")
    def validate_identity_and_quantity(self) -> "CreateShoppingItemRequestDTO":
        """Keep manual items identifiable and quantities safe to persist."""
        if (self.master_ingredient_id is None) == (self.custom_name is None):
            raise ValueError(
                "Provide exactly one of master_ingredient_id or custom_name"
            )
        if not isfinite(self.quantity) or (
            self.estimated_cost is not None and not isfinite(self.estimated_cost)
        ):
            raise ValueError("Numeric values must be finite")
        if self.custom_name is not None:
            self.custom_name = self.custom_name.strip()
            if not self.custom_name:
                raise ValueError("custom_name must not be blank")
        return self


class ShoppingPurchaseDTO(BaseModel):
    """Batch metadata needed when a bought item enters inventory."""

    model_config = ConfigDict(extra="forbid")

    storage_mode: StorageMode | None = None
    purchased_at: datetime | None = None
    packaged_at: datetime | None = None
    stored_at: datetime | None = None
    expires_at: datetime | None = None
    unit_cost: float | None = Field(default=None, ge=0)
    note: str | None = Field(default=None, max_length=1000)
    media_url: str | None = Field(default=None, max_length=2048)

    @field_validator("purchased_at", "packaged_at", "stored_at", "expires_at")
    @classmethod
    def validate_datetime_timezone(cls, value: datetime | None) -> datetime | None:
        """Reject dates whose storage meaning depends on server locale."""
        return _require_timezone(value)

    @field_validator("unit_cost")
    @classmethod
    def validate_unit_cost(cls, value: float | None) -> float | None:
        """Reject non-finite costs before storing an inventory batch."""
        if value is not None and not isfinite(value):
            raise ValueError("unit_cost must be finite")
        return value


class UpdateShoppingListItemRequestDTO(BaseModel):
    """Check a purchased item or edit one unchecked manual reminder."""

    model_config = ConfigDict(extra="forbid")

    checked: bool | None = None
    quantity: float | None = Field(default=None, gt=0)
    estimated_cost: float | None = Field(default=None, ge=0)
    purchase: ShoppingPurchaseDTO | None = None

    @field_validator("quantity", "estimated_cost")
    @classmethod
    def validate_number(cls, value: float | None) -> float | None:
        """Reject infinity and NaN in values held by float columns."""
        if value is not None and not isfinite(value):
            raise ValueError("Numeric values must be finite")
        return value

    @model_validator(mode="after")
    def validate_change(self) -> "UpdateShoppingListItemRequestDTO":
        """Require a change and batch metadata for a purchase confirmation."""
        if not self.model_fields_set:
            raise ValueError("Provide at least one item field to update")
        if self.checked is True and self.purchase is None:
            raise ValueError("purchase is required when checked is true")
        if self.purchase is not None and self.checked is not True:
            raise ValueError("purchase is allowed only when checked is true")
        return self


class TransferPurchaseDTO(ShoppingPurchaseDTO):
    expiry_origin: Literal["estimate", "custom", "freshcheck_preview"] = "estimate"


class CartSelectionDTO(BaseModel):
    action: Literal["pick", "unpick", "transfer", "remove"]
    item_ids: set[UUID] = Field(min_length=1)
    purchases: dict[UUID, TransferPurchaseDTO] = Field(default_factory=dict)
    amounts: dict[UUID, Annotated[float, Field(gt=0, allow_inf_nan=False)]] = Field(default_factory=dict)

    @model_validator(mode="after")
    def validate_purchase(self) -> "CartSelectionDTO":
        if self.purchases.keys() != (self.item_ids if self.action == "transfer" else set()):
            raise ValueError("Each transferred line requires its own purchase details")
        if self.amounts and (self.action != "transfer" or self.amounts.keys() != self.item_ids):
            raise ValueError("Actual quantities must cover exactly the transferred items")
        return self


class ShoppingListQueryDTO(BaseModel):
    """Optional filters and bounded pagination for owned shopping lists."""

    model_config = ConfigDict(extra="forbid", populate_by_name=True)

    list_status: ShoppingListStatus | None = Field(default=None, alias="status")
    meal_plan_id: UUID | None = None
    limit: int = Field(default=20, ge=1, le=100)
    offset: int = Field(default=0, ge=0)


class ShoppingListItemDTO(BaseModel):
    """Public state and stock traceability of one shopping line."""

    id: UUID
    master_ingredient_id: UUID | None
    custom_name: str | None
    name: str
    required_quantity: float
    available_quantity: float
    missing_quantity: float
    unit: MeasurementUnit
    estimated_cost: float | None
    is_checked: bool
    picked: bool = False
    purchased_quantity: float | None = None
    category: str = ""
    default_storage_mode: StorageMode | None = None
    storage_days: dict[StorageMode, int] = Field(default_factory=dict)
    is_generated: bool
    source_recipe_ids: list[str]
    inventory_batch_id: UUID | None


class ShoppingListDTO(BaseModel):
    """A user-owned list generated from a meal plan or managed manually."""

    id: UUID
    meal_plan_id: UUID | None
    status: ShoppingListStatus
    generated_at: datetime | None
    items: list[ShoppingListItemDTO]


class ShoppingListSummaryDTO(BaseModel):
    """List metadata returned without loading individual shopping items."""

    id: UUID
    meal_plan_id: UUID | None
    status: ShoppingListStatus
    generated_at: datetime | None
    created_at: datetime
    updated_at: datetime


class ShoppingListCollectionResponseDTO(BaseModel):
    """Stable offset page of owned shopping-list summaries."""

    items: list[ShoppingListSummaryDTO]
    total: int
    limit: int
    offset: int
