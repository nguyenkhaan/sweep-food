"""Pure cooking transformations and transactional inventory write helpers."""

from collections.abc import Sequence
from dataclasses import dataclass
from datetime import UTC, datetime
from decimal import Decimal, InvalidOperation
from uuid import UUID

from fastapi import HTTPException, status
from sqlalchemy.ext.asyncio import AsyncSession

from AI.scaling import DRINKING_WATER_CODE
from src.model.cooking_consumption_model import CookingConsumptionModel
from src.model.cooking_session_model import CookingSessionModel
from src.model.enum_model import (
    CookingConsumptionMode,
    CookingSessionStatus,
    InventoryLedgerEventType,
)
from src.model.history_model import IngredientUsageHistoryModel
from src.model.inventory_batch_model import InventoryBatchModel
from src.model.master_ingredient_model import MasterIngredientModel
from src.model.recipe_ingredient_model import RecipeIngredientModel
from src.model.recipe_model import RecipeModel
from src.module.cooking.cooking_dto import (
    CompleteCookingSessionRequestDTO,
    CookingCompletionResponseDTO,
    CookingConsumptionDTO,
    CookingConsumptionInputDTO,
    CookingPreviewResponseDTO,
    CookingPreviewWarningCode,
    CookingPreviewWarningDTO,
    CookingSessionDTO,
    MissingIngredientDTO,
    NutritionEstimateDTO,
    ProposedBatchDeductionDTO,
    RecipeAvailabilityItemDTO,
    RecipeAvailabilityResponseDTO,
    ScaledRecipeIngredientDTO,
    UpdatedInventoryBatchDTO,
)
from src.module.inventory.inventory_service import (
    InventoryConflictError,
    InventoryQuantityChange,
    apply_quantity_change,
)
from src.module.reports.report_service import (
    WasteReductionBatchSnapshot,
    WasteReductionSnapshot,
)
from src.service.fefo_service import (
    FEFOAllocation,
    FEFOAllocationResult,
    FEFOCandidate,
    FEFOService,
    are_units_compatible,
    convert_quantity,
)
from src.service.ingredient_match import batch_matches_line
from src.service.recipe_quantity import (
    compute_recipe_nutrition,
    is_excluded_line,
    is_optional_line,
    scale_recipe_display,
    scale_recipe_ingredient_quantity,
)

_QUANTITY_EPSILON = 1e-9


class CookingDomainError(HTTPException):
    """Base class for safe cooking-domain API errors."""

    status_code = status.HTTP_400_BAD_REQUEST
    default_detail = "Cooking request could not be completed"

    def __init__(self, detail: str | None = None) -> None:
        """Build a stable client-safe cooking domain error."""
        super().__init__(
            status_code=self.status_code,
            detail=detail or self.default_detail,
        )


class RecipeNotFoundError(CookingDomainError):
    """Raised when the selected seeded recipe does not exist."""

    status_code = status.HTTP_404_NOT_FOUND
    default_detail = "Recipe was not found"


class CookingSessionNotFoundError(CookingDomainError):
    """Raised when one user attempts to access another or unknown session."""

    status_code = status.HTTP_404_NOT_FOUND
    default_detail = "Cooking session was not found"


class MealPlanItemNotFoundError(CookingDomainError):
    """Raised when a meal-plan item is unknown or not owned by the caller."""

    status_code = status.HTTP_404_NOT_FOUND
    default_detail = "Meal plan item was not found"


class CookingCompletionConflictError(CookingDomainError):
    """Raised when a completed session or idempotency key cannot be reused."""

    status_code = status.HTTP_409_CONFLICT
    default_detail = "Cooking session cannot be completed"


class InsufficientInventoryError(CookingCompletionConflictError):
    """Raised before writes when current inventory cannot satisfy cooking."""

    default_detail = "The requested cooking quantities are no longer available"


class InvalidCookingConsumptionError(CookingDomainError):
    """Raised for a custom selection that does not match locked inventory."""

    default_detail = "The submitted cooking consumption is invalid"


@dataclass(frozen=True, slots=True)
class ResolvedConsumption:
    """One validated deduction expressed in the selected batch's unit."""

    recipe_ingredient_id: UUID
    inventory_batch_id: UUID
    quantity: float


@dataclass(frozen=True, slots=True)
class CookingCompletionMutation:
    """The response and evidence staged by one atomic cooking completion."""

    response: CookingCompletionResponseDTO
    waste_reduction_snapshots: list[WasteReductionSnapshot]


class CookingHelper:
    """Keep cooking calculations and record mapping outside request orchestration."""

    def __init__(self, db_session: AsyncSession, fefo_service: FEFOService) -> None:
        """Store dependencies used for allocation and transactional record creation."""
        self.db_session = db_session
        self.fefo_service = fefo_service

    def resolve_consumptions(
        self,
        cooking_session: CookingSessionModel,
        recipe: RecipeModel,
        recipe_ingredients: list[tuple[RecipeIngredientModel, MasterIngredientModel]],
        locked_batches: list[InventoryBatchModel],
        request: CompleteCookingSessionRequestDTO,
    ) -> list[ResolvedConsumption]:
        """Resolve and revalidate the actual batch deductions for one completion."""
        if request.consumption_mode in {
            CookingConsumptionMode.EXACT,
            CookingConsumptionMode.HALF,
        }:
            return self._resolve_automatic_consumptions(
                cooking_session,
                recipe,
                recipe_ingredients,
                locked_batches,
                request.consumption_mode,
            )
        resolved = self._resolve_explicit_consumptions(
            recipe_ingredients,
            locked_batches,
            request.consumptions,
            request.consumption_mode,
        )
        # CUSTOM records actual use, not a promise to consume the full recipe.
        # Batch identity, expiry, units and balances were validated above.
        if request.consumption_mode is CookingConsumptionMode.CUSTOM:
            return resolved
        scale = _serving_scale(cooking_session.servings, recipe.default_servings)
        batch_by_id = {batch.id: batch for batch in locked_batches}
        for line, ingredient in recipe_ingredients:
            if (ingredient.source_code == DRINKING_WATER_CODE
                    or is_excluded_line(line) or is_optional_line(line, ingredient)):
                continue
            required = float(scale_recipe_ingredient_quantity(line, ingredient, scale))
            consumed = sum(
                convert_quantity(
                    item.quantity, batch_by_id[item.inventory_batch_id].unit, line.unit,
                    ingredient.source_code,
                )
                for item in resolved
                if item.recipe_ingredient_id == line.id
            )
            if required - consumed > _QUANTITY_EPSILON:
                raise InsufficientInventoryError()
        return resolved

    def apply_completion(
        self,
        cooking_session: CookingSessionModel,
        recipe: RecipeModel,
        recipe_ingredients: list[tuple[RecipeIngredientModel, MasterIngredientModel]],
        locked_batches: list[InventoryBatchModel],
        resolved_consumptions: list[ResolvedConsumption],
        consumption_mode: CookingConsumptionMode,
    ) -> CookingCompletionMutation:
        """Mutate locked batches and add auditable records to the current transaction."""
        batch_by_id = {batch.id: batch for batch in locked_batches}
        ingredient_name_by_recipe_ingredient_id = {
            recipe_ingredient.id: ingredient.name
            for recipe_ingredient, ingredient in recipe_ingredients
        }
        completed_at = datetime.now(UTC)
        consumption_dtos: list[CookingConsumptionDTO] = []
        updated_batches: list[UpdatedInventoryBatchDTO] = []
        waste_reduction_snapshots: list[WasteReductionSnapshot] = []
        for resolved_consumption in resolved_consumptions:
            batch = batch_by_id[resolved_consumption.inventory_batch_id]
            ingredient_name = ingredient_name_by_recipe_ingredient_id[
                resolved_consumption.recipe_ingredient_id
            ]
            batch_snapshot = WasteReductionBatchSnapshot.from_batch(
                batch,
                ingredient_name,
            )
            self.db_session.add(
                CookingConsumptionModel(
                    cooking_session_id=cooking_session.id,
                    recipe_ingredient_id=resolved_consumption.recipe_ingredient_id,
                    inventory_batch_id=batch.id,
                    quantity=resolved_consumption.quantity,
                    unit=batch.unit,
                )
            )
            self.db_session.add(
                IngredientUsageHistoryModel(
                    user_id=cooking_session.user_id,
                    ingredient={"name": ingredient_name, "type": "ingredient"},
                    recipe={"name": recipe.name, "type": "recipe"},
                    quantity=resolved_consumption.quantity,
                    unit=batch.unit,
                    used_at=completed_at,
                )
            )
            try:
                ledger = apply_quantity_change(
                    self.db_session,
                    batch,
                    InventoryQuantityChange(
                        user_id=cooking_session.user_id,
                        quantity_delta=-resolved_consumption.quantity,
                        event_type=InventoryLedgerEventType.COOKING_CONSUMPTION,
                        cooking_session_id=cooking_session.id,
                        idempotency_key=cooking_session.idempotency_key,
                        reason="Cooking session completion",
                    ),
                )
            except InventoryConflictError as error:
                raise InsufficientInventoryError() from error
            waste_reduction_snapshots.append(batch_snapshot.with_ledger(ledger))
            consumption_dtos.append(
                CookingConsumptionDTO(
                    recipe_ingredient_id=resolved_consumption.recipe_ingredient_id,
                    inventory_batch_id=batch.id,
                    quantity=resolved_consumption.quantity,
                    unit=batch.unit,
                )
            )
            updated_batches.append(self.to_updated_batch_dto(batch))
        cooking_session.status = CookingSessionStatus.COMPLETED
        cooking_session.consumption_mode = consumption_mode
        cooking_session.completed_at = completed_at
        cooking_session.nutrition_snapshot = self.completion_nutrition_snapshot(
            cooking_session,
            recipe,
            consumption_mode,
            recipe_ingredients,
        )
        return CookingCompletionMutation(
            response=CookingCompletionResponseDTO(
                session=self.to_session_dto(cooking_session),
                consumptions=consumption_dtos,
                updated_batches=updated_batches,
            ),
            waste_reduction_snapshots=waste_reduction_snapshots,
        )

    def build_availability(
        self,
        recipe: RecipeModel,
        recipe_ingredients: list[tuple[RecipeIngredientModel, MasterIngredientModel]],
        batches: list[InventoryBatchModel],
        servings: float,
    ) -> RecipeAvailabilityResponseDTO:
        """Allocate each line in order, preserving shared batch balances."""
        scale = _serving_scale(servings, recipe.default_servings)
        now = datetime.now(UTC)
        remaining = {batch.id: batch.current_quantity for batch in batches}
        items: list[RecipeAvailabilityItemDTO] = []
        deductions: list[ProposedBatchDeductionDTO] = []
        overall = "sufficient"
        has_evaluable_line = False
        for line, ingredient in recipe_ingredients:
            if is_excluded_line(line):
                continue
            water = ingredient.source_code == DRINKING_WATER_CODE
            optional = is_optional_line(line, ingredient)
            try:
                source_quantity = Decimal(str(line.required_quantity))
                if not source_quantity.is_finite() or source_quantity <= 0:
                    raise ValueError("Invalid recipe quantity")
                scaled = scale_recipe_ingredient_quantity(line, ingredient, scale)
                required = float(scaled)
                if (
                    not scaled.is_finite()
                    or scaled <= 0
                    or not Decimal(str(required)).is_finite()
                ):
                    raise ValueError("Invalid scaled recipe quantity")
            except (InvalidOperation, TypeError, ValueError, OverflowError):
                items.append(
                    RecipeAvailabilityItemDTO(
                        recipe_ingredient_id=line.id,
                        ingredient_name=ingredient.name,
                        required_quantity=None,
                        unit=line.unit,
                        available_quantity=None,
                        missing_quantity=None,
                        state="sufficient" if water else "unknown",
                        is_optional=optional or water,
                    )
                )
                if water:
                    has_evaluable_line = True
                elif not optional and overall != "shortage":
                    overall = "unknown"
                continue
            has_evaluable_line = True
            if water:
                items.append(RecipeAvailabilityItemDTO(
                    recipe_ingredient_id=line.id, ingredient_name=ingredient.name,
                    required_quantity=required, unit=line.unit, available_quantity=required,
                    missing_quantity=0, state="sufficient", is_optional=optional,
                ))
                continue
            candidates = self._to_fefo_candidates(batches, line, ingredient, remaining)
            allocation = self.fefo_service.allocate(
                required, line.unit, candidates, now
            )
            available = sum(
                convert_quantity(candidate.current_quantity, candidate.unit, line.unit, candidate.source_code)
                for candidate in candidates
                if (candidate.expires_at is None or candidate.expires_at > now)
                and are_units_compatible(candidate.unit, line.unit, candidate.source_code)
            )
            for deduction in allocation.allocations:
                remaining[deduction.batch_id] -= deduction.batch_quantity
            deductions.extend(
                self._to_deduction_dtos(line, ingredient.id, allocation.allocations)
            )
            if allocation.missing_quantity <= _QUANTITY_EPSILON:
                state = "sufficient"
            elif allocation.incompatible_candidates:
                state = "unknown"
            else:
                state = "shortage"
            if not optional:
                if state == "shortage":
                    overall = "shortage"
                elif state == "unknown" and overall == "sufficient":
                    overall = "unknown"
            items.append(
                RecipeAvailabilityItemDTO(
                    recipe_ingredient_id=line.id,
                    ingredient_name=ingredient.name,
                    required_quantity=required,
                    unit=line.unit,
                    available_quantity=None if state == "unknown" else available,
                    missing_quantity=None
                    if state == "unknown"
                    else allocation.missing_quantity,
                    state=state,
                    is_optional=optional,
                )
            )
        if not has_evaluable_line and overall != "shortage":
            overall = "unknown"
        return RecipeAvailabilityResponseDTO(
            recipe_id=recipe.id,
            servings=servings,
            items=items,
            state=overall,
            proposed_deductions=deductions,
        )

    def build_preview(
        self,
        recipe: RecipeModel,
        recipe_ingredients: list[tuple[RecipeIngredientModel, MasterIngredientModel]],
        batches: list[InventoryBatchModel],
        servings: float,
    ) -> CookingPreviewResponseDTO:
        """Build a read-only, serving-scaled FEFO preview response."""
        scale = _serving_scale(servings, recipe.default_servings)
        now = datetime.now(UTC)
        scaled_ingredients: list[ScaledRecipeIngredientDTO] = []
        deductions: list[ProposedBatchDeductionDTO] = []
        missing_ingredients: list[MissingIngredientDTO] = []
        warnings: list[CookingPreviewWarningDTO] = []
        remaining_by_batch = {batch.id: batch.current_quantity for batch in batches}
        for recipe_ingredient, ingredient in recipe_ingredients:
            if is_excluded_line(recipe_ingredient):
                continue
            seasoning = is_optional_line(recipe_ingredient, ingredient)
            scaled_dec = scale_recipe_ingredient_quantity(
                recipe_ingredient,
                ingredient,
                scale,
            )
            required_quantity = float(scaled_dec)
            disp_qty, disp_unit = scale_recipe_display(
                recipe_ingredient,
                ingredient,
                scaled_dec,
                scale,
                target_servings=Decimal(str(servings)),
            )
            scaled_ingredients.append(
                ScaledRecipeIngredientDTO(
                    recipe_ingredient_id=recipe_ingredient.id,
                    master_ingredient_id=ingredient.id,
                    ingredient_name=ingredient.name,
                    required_quantity=required_quantity,
                    unit=recipe_ingredient.unit,
                    display_quantity=float(disp_qty) if disp_qty is not None else None,
                    display_unit=disp_unit,
                )
            )
            if ingredient.source_code == DRINKING_WATER_CODE:
                continue
            allocation_result = self.fefo_service.allocate(
                required_quantity,
                recipe_ingredient.unit,
                self._to_fefo_candidates(
                    batches, recipe_ingredient, ingredient, remaining_by_batch
                ),
                now,
            )
            for allocation in allocation_result.allocations:
                remaining_by_batch[allocation.batch_id] -= allocation.batch_quantity
            deductions.extend(
                self._to_deduction_dtos(
                    recipe_ingredient,
                    ingredient.id,
                    allocation_result.allocations,
                )
            )
            if allocation_result.missing_quantity > _QUANTITY_EPSILON and not seasoning:
                missing_ingredients.append(
                    MissingIngredientDTO(
                        recipe_ingredient_id=recipe_ingredient.id,
                        master_ingredient_id=ingredient.id,
                        ingredient_name=ingredient.name,
                        missing_quantity=allocation_result.missing_quantity,
                        unit=recipe_ingredient.unit,
                    )
                )
            warnings.extend(
                self._to_warning_dtos(ingredient.id, ingredient.name, allocation_result)
            )
        return CookingPreviewResponseDTO(
            recipe_id=recipe.id,
            recipe_name=recipe.name,
            servings=servings,
            scaled_ingredients=scaled_ingredients,
            proposed_deductions=deductions,
            missing_ingredients=missing_ingredients,
            nutrition_estimate=self.scale_nutrition(recipe, scale, recipe_ingredients),
            warnings=warnings,
        )

    def build_saved_completion_response(
        self,
        cooking_session: CookingSessionModel,
        consumptions: list[CookingConsumptionModel],
        batches: list[InventoryBatchModel],
    ) -> CookingCompletionResponseDTO:
        """Map previously persisted completion records to an idempotent response."""
        return CookingCompletionResponseDTO(
            session=self.to_session_dto(cooking_session),
            consumptions=[
                CookingConsumptionDTO(
                    recipe_ingredient_id=consumption.recipe_ingredient_id,
                    inventory_batch_id=consumption.inventory_batch_id,
                    quantity=consumption.quantity,
                    unit=consumption.unit,
                )
                for consumption in consumptions
            ],
            updated_batches=[self.to_updated_batch_dto(batch) for batch in batches],
        )

    @staticmethod
    def insufficient_inventory_detail(
        missing_ingredients: list[MissingIngredientDTO],
    ) -> str:
        """Describe the currently missing recipe quantities without exposing batches."""
        missing_details = ", ".join(
            (
                f"{missing.ingredient_name}: "
                f"missing {missing.missing_quantity:g} {missing.unit.value}"
            )
            for missing in missing_ingredients
        )
        return f"Insufficient inventory to create cooking session: {missing_details}"

    def completion_nutrition_snapshot(
        self,
        cooking_session: CookingSessionModel,
        recipe: RecipeModel,
        consumption_mode: CookingConsumptionMode,
        recipe_ingredients: Sequence[
            tuple[RecipeIngredientModel, MasterIngredientModel]
        ]
        | None = None,
    ) -> dict[str, object]:
        """Preserve normal nutrition or halve it for a HALF completion."""
        if consumption_mode is not CookingConsumptionMode.HALF:
            return cooking_session.nutrition_snapshot
        nutrition = self.scale_nutrition(
            recipe,
            _serving_scale(cooking_session.servings, recipe.default_servings)
            * Decimal("0.5"),
            recipe_ingredients,
        )
        return nutrition.model_dump()

    @staticmethod
    def to_session_dto(cooking_session: CookingSessionModel) -> CookingSessionDTO:
        """Map a persistent cooking session to the public response shape."""
        return CookingSessionDTO(
            id=cooking_session.id,
            recipe_id=cooking_session.recipe_id,
            meal_plan_item_id=cooking_session.meal_plan_item_id,
            servings=cooking_session.servings,
            status=cooking_session.status,
            consumption_mode=cooking_session.consumption_mode,
            nutrition_snapshot=cooking_session.nutrition_snapshot,
            completed_at=cooking_session.completed_at,
        )

    @staticmethod
    def to_updated_batch_dto(batch: InventoryBatchModel) -> UpdatedInventoryBatchDTO:
        """Map a changed inventory batch to its public post-completion state."""
        return UpdatedInventoryBatchDTO(
            inventory_batch_id=batch.id,
            current_quantity=batch.current_quantity,
            unit=batch.unit,
            status=batch.status.value,
        )

    @staticmethod
    def scale_nutrition(
        recipe: RecipeModel,
        scale: Decimal,
        recipe_ingredients: Sequence[
            tuple[RecipeIngredientModel, MasterIngredientModel]
        ]
        | None = None,
    ) -> NutritionEstimateDTO:
        """Scale recipe nutrition from ingredient lines when available, else totals."""
        if recipe_ingredients is not None:
            computed = compute_recipe_nutrition(recipe, recipe_ingredients, scale)
            return NutritionEstimateDTO(
                calories=float(computed.calories)
                if computed.calories is not None
                else None,
                protein_g=float(computed.protein_g)
                if computed.protein_g is not None
                else None,
                fat_g=float(computed.fat_g) if computed.fat_g is not None else None,
                carbs_g=float(computed.carbs_g)
                if computed.carbs_g is not None
                else None,
                sugar_g=float(computed.sugar_g)
                if computed.sugar_g is not None
                else None,
                other_nutrients=computed.other_nutrients,
            )
        return NutritionEstimateDTO(
            calories=_scale_optional_value(recipe.total_calories, scale),
            protein_g=_scale_optional_value(recipe.total_protein_g, scale),
            fat_g=_scale_optional_value(recipe.total_fat_g, scale),
            carbs_g=_scale_optional_value(recipe.total_carbs_g, scale),
            sugar_g=_scale_optional_value(recipe.total_sugar_g, scale),
            other_nutrients={
                nutrient: _scale_json_nutrient(value, scale)
                for nutrient, value in recipe.other_nutrients.items()
            },
        )

    def _resolve_automatic_consumptions(
        self,
        cooking_session: CookingSessionModel,
        recipe: RecipeModel,
        recipe_ingredients: list[tuple[RecipeIngredientModel, MasterIngredientModel]],
        locked_batches: list[InventoryBatchModel],
        consumption_mode: CookingConsumptionMode,
    ) -> list[ResolvedConsumption]:
        scale = _serving_scale(cooking_session.servings, recipe.default_servings) * (
            Decimal("0.5")
            if consumption_mode is CookingConsumptionMode.HALF
            else Decimal(1)
        )
        now = datetime.now(UTC)
        resolved: list[ResolvedConsumption] = []
        remaining_by_batch = {
            batch.id: batch.current_quantity for batch in locked_batches
        }
        for recipe_ingredient, ingredient in recipe_ingredients:
            if ingredient.source_code == DRINKING_WATER_CODE or is_excluded_line(recipe_ingredient):
                continue
            seasoning = is_optional_line(recipe_ingredient, ingredient)
            allocation_result = self.fefo_service.allocate(
                float(
                    scale_recipe_ingredient_quantity(
                        recipe_ingredient,
                        ingredient,
                        scale,
                    )
                ),
                recipe_ingredient.unit,
                self._to_fefo_candidates(
                    locked_batches, recipe_ingredient, ingredient, remaining_by_batch
                ),
                now,
            )
            for allocation in allocation_result.allocations:
                remaining_by_batch[allocation.batch_id] -= allocation.batch_quantity
            if allocation_result.missing_quantity > _QUANTITY_EPSILON and not seasoning:
                raise InsufficientInventoryError()
            resolved.extend(
                ResolvedConsumption(
                    recipe_ingredient_id=recipe_ingredient.id,
                    inventory_batch_id=allocation.batch_id,
                    quantity=allocation.batch_quantity,
                )
                for allocation in allocation_result.allocations
            )
        return resolved

    def _resolve_explicit_consumptions(
        self,
        recipe_ingredients: list[tuple[RecipeIngredientModel, MasterIngredientModel]],
        locked_batches: list[InventoryBatchModel],
        requested_consumptions: list[CookingConsumptionInputDTO],
        consumption_mode: CookingConsumptionMode,
    ) -> list[ResolvedConsumption]:
        line_by_recipe_ingredient_id = {
            recipe_ingredient.id: (recipe_ingredient, ingredient)
            for recipe_ingredient, ingredient in recipe_ingredients
            if ingredient.source_code != DRINKING_WATER_CODE and not is_excluded_line(recipe_ingredient)
        }
        batch_by_id = {batch.id: batch for batch in locked_batches}
        now = datetime.now(UTC)
        resolved: list[ResolvedConsumption] = []
        for requested_consumption in requested_consumptions:
            line = line_by_recipe_ingredient_id.get(
                requested_consumption.recipe_ingredient_id,
            )
            batch = batch_by_id.get(requested_consumption.inventory_batch_id)
            if line is None or batch is None:
                raise InvalidCookingConsumptionError()
            recipe_ingredient, ingredient = line
            quantity = self._resolve_explicit_quantity(
                requested_consumption,
                batch,
                consumption_mode,
            )
            self._validate_explicit_consumption(
                recipe_ingredient,
                ingredient,
                batch,
                quantity,
                now,
            )
            resolved.append(
                ResolvedConsumption(
                    recipe_ingredient_id=recipe_ingredient.id,
                    inventory_batch_id=batch.id,
                    quantity=quantity,
                )
            )
        return resolved

    @staticmethod
    def _resolve_explicit_quantity(
        requested_consumption: CookingConsumptionInputDTO,
        batch: InventoryBatchModel,
        consumption_mode: CookingConsumptionMode,
    ) -> float:
        if consumption_mode is CookingConsumptionMode.USE_ALL_MATCHED:
            return batch.current_quantity
        quantity = requested_consumption.quantity
        if quantity is None:
            raise InvalidCookingConsumptionError()
        return quantity

    @staticmethod
    def _validate_explicit_consumption(
        recipe_ingredient: RecipeIngredientModel,
        ingredient: MasterIngredientModel,
        batch: InventoryBatchModel,
        quantity: float,
        now: datetime,
    ) -> None:
        if not batch_matches_line(batch, recipe_ingredient, ingredient):
            raise InvalidCookingConsumptionError(
                "Batch does not match recipe ingredient"
            )
        if batch.expires_at is not None and batch.expires_at <= now:
            raise InvalidCookingConsumptionError(
                "Expired inventory batch cannot be consumed"
            )
        if not are_units_compatible(batch.unit, recipe_ingredient.unit, ingredient.source_code):
            raise InvalidCookingConsumptionError("Batch unit is incompatible")
        if quantity > batch.current_quantity + _QUANTITY_EPSILON:
            raise InsufficientInventoryError()

    @staticmethod
    def _to_fefo_candidates(
        batches: list[InventoryBatchModel],
        recipe_ingredient: RecipeIngredientModel,
        ingredient: MasterIngredientModel,
        remaining_by_batch: dict[UUID, float],
    ) -> list[FEFOCandidate]:
        return [
            FEFOCandidate(
                batch_id=batch.id,
                current_quantity=remaining_by_batch[batch.id],
                unit=batch.unit,
                expires_at=batch.expires_at,
                created_at=batch.created_at,
                source_code=ingredient.source_code,
            )
            for batch in batches
            if remaining_by_batch[batch.id] > _QUANTITY_EPSILON
            and batch_matches_line(batch, recipe_ingredient, ingredient)
        ]

    @staticmethod
    def _to_deduction_dtos(
        recipe_ingredient: RecipeIngredientModel,
        ingredient_id: UUID,
        allocations: list[FEFOAllocation],
    ) -> list[ProposedBatchDeductionDTO]:
        return [
            ProposedBatchDeductionDTO(
                recipe_ingredient_id=recipe_ingredient.id,
                master_ingredient_id=ingredient_id,
                batch_id=allocation.batch_id,
                quantity=allocation.batch_quantity,
                unit=allocation.batch_unit,
                recipe_quantity=allocation.recipe_quantity,
                recipe_unit=allocation.recipe_unit,
                expires_at=allocation.expires_at,
            )
            for allocation in allocations
        ]

    @staticmethod
    def _to_warning_dtos(
        ingredient_id: UUID,
        ingredient_name: str,
        allocation_result: FEFOAllocationResult,
    ) -> list[CookingPreviewWarningDTO]:
        warnings: list[CookingPreviewWarningDTO] = []
        warnings.extend(
            CookingPreviewWarningDTO(
                code=CookingPreviewWarningCode.EXPIRED_BATCH_EXCLUDED,
                message=f"{ingredient_name} batch is expired and was excluded.",
                batch_id=candidate.batch_id,
                master_ingredient_id=ingredient_id,
            )
            for candidate in allocation_result.expired_candidates
        )
        warnings.extend(
            CookingPreviewWarningDTO(
                code=CookingPreviewWarningCode.UNKNOWN_EXPIRATION_BATCH,
                message=(
                    f"{ingredient_name} batch has no expiration date and is considered "
                    "after dated batches."
                ),
                batch_id=candidate.batch_id,
                master_ingredient_id=ingredient_id,
            )
            for candidate in allocation_result.unknown_expiration_candidates
        )
        warnings.extend(
            CookingPreviewWarningDTO(
                code=CookingPreviewWarningCode.INCOMPATIBLE_UNIT_BATCH,
                message=f"{ingredient_name} batch has an incompatible unit.",
                batch_id=candidate.batch_id,
                master_ingredient_id=ingredient_id,
            )
            for candidate in allocation_result.incompatible_candidates
        )
        return warnings


def _as_decimal(value: Decimal | float) -> Decimal:
    """Normalize legacy floats and database Numeric values for calculation."""
    return Decimal(str(value))


def _serving_scale(
    servings: float,
    default_servings: Decimal | float,
) -> Decimal:
    """Return the precise multiplier for a current public float serving value."""
    return Decimal(str(servings)) / _as_decimal(default_servings)


def _scale_optional_value(
    value: Decimal | float | None,
    scale: Decimal,
) -> float | None:
    """Scale a nullable denormalized nutrition field."""
    if value is None:
        return None
    return float(_as_decimal(value) * scale)


def _scale_json_nutrient(value: object, scale: Decimal) -> object:
    """Scale numeric supplemental nutrients while retaining other metadata."""
    if isinstance(value, (int, float, Decimal)):
        return float(_as_decimal(value) * scale)
    return value
