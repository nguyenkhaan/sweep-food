"""Database orchestration for cooking previews and session completion."""

from datetime import UTC, datetime, timedelta
from uuid import UUID

from fastapi import HTTPException
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError, SQLAlchemyError
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import joinedload

from src.model.cooking_consumption_model import CookingConsumptionModel
from src.model.cooking_session_model import CookingSessionModel
from src.model.enum_model import (
    CookingConsumptionMode,
    CookingSessionStatus,
    ExpirationSource,
    InventoryBatchStatus,
    InventoryBatchType,
    InventoryLedgerEventType,
    InventorySource,
    MealPlanItemStatus,
    MeasurementUnit,
)
from src.model.inventory_batch_model import InventoryBatchModel
from src.model.inventory_ledger_entry_model import InventoryLedgerEntryModel
from src.model.master_ingredient_model import MasterIngredientModel
from src.model.meal_plan_item_model import MealPlanItemModel
from src.model.meal_plan_model import MealPlanModel
from src.model.recipe_ingredient_model import RecipeIngredientModel
from src.model.recipe_model import RecipeModel
from src.module.cooking.cooking_dto import (
    CompleteCookingSessionRequestDTO,
    CookedLeftoverResponseDTO,
    CookingCompletionResponseDTO,
    CookingConsumptionDTO,
    CookingHistoryDetailResponseDTO,
    CookingHistoryListResponseDTO,
    CookingHistorySummaryDTO,
    CookingPreviewRequestDTO,
    CookingPreviewResponseDTO,
    CookingSessionDTO,
    CreateCookedLeftoverRequestDTO,
    CreateCookingSessionRequestDTO,
    RecipeAvailabilityRequestDTO,
    RecipeAvailabilityResponseDTO,
)
from src.module.cooking.cooking_helper import (
    CookingCompletionConflictError,
    CookingDomainError,
    CookingHelper,
    CookingSessionNotFoundError,
    InsufficientInventoryError,
    MealPlanItemNotFoundError,
    RecipeNotFoundError,
)
from src.module.meal_plans.meal_plan_safety import ensure_plan_recipe_allowed
from src.module.meal_plans.meal_plan_time import slot_is_past
from src.module.reports.report_service import stage_waste_reduction_events
from src.service.fefo_service import FEFOService
from src.service.ingredient_match import batch_matches_line
from src.service.recipe_quantity import is_excluded_line


class CookingService:
    """Orchestrate ownership-safe cooking queries and one transaction per completion."""

    def __init__(
        self,
        db_session: AsyncSession,
        fefo_service: FEFOService,
        warning_days: int = 3,
    ) -> None:
        """Store the request-scoped database session and cooking helpers."""
        if warning_days < 0:
            raise ValueError("warning_days must be non-negative")
        self.db_session = db_session
        self.helper = CookingHelper(db_session, fefo_service)
        self.warning_days = warning_days

    async def recipe_availability(
        self,
        user_id: UUID,
        request: RecipeAvailabilityRequestDTO,
    ) -> RecipeAvailabilityResponseDTO:
        """Check safe recipe stock without flushing or changing the session."""
        with self.db_session.no_autoflush:
            await ensure_plan_recipe_allowed(
                self.db_session, user_id, request.recipe_id, lock_profile=False
            )
            recipe = await self._find_recipe(request.recipe_id)
            ingredients = await self._find_recipe_ingredients(recipe.id)
            batches = await self._find_active_batches(user_id, ingredients)
            return self.helper.build_availability(
                recipe, ingredients, batches, request.servings
            )

    async def preview(
        self,
        user_id: UUID,
        request: CookingPreviewRequestDTO,
    ) -> CookingPreviewResponseDTO:
        """Return an ownership-safe, serving-scaled preview for one planned meal."""
        try:
            meal_plan_item = await self._find_meal_plan_item(
                user_id,
                request.meal_plan_item_id,
            )
            await ensure_plan_recipe_allowed(
                self.db_session,
                user_id,
                meal_plan_item.recipe_id,
                lock_profile=False,
            )
            recipe = await self._find_recipe(meal_plan_item.recipe_id)
            recipe_ingredients = await self._find_recipe_ingredients(recipe.id)
            batches = await self._find_active_batches(user_id, recipe_ingredients)
        except SQLAlchemyError:
            await self.db_session.rollback()
            raise
        return self.helper.build_preview(
            recipe,
            recipe_ingredients,
            batches,
            meal_plan_item.servings,
        )

    async def create_session(
        self,
        user_id: UUID,
        request: CreateCookingSessionRequestDTO,
    ) -> CookingSessionDTO:
        """Create a planned session from an owned meal-plan item without deduction."""
        try:
            meal_plan_item = await self._find_locked_meal_plan_item(
                user_id,
                request.meal_plan_item_id,
            )
            self._ensure_meal_plan_item_is_planned(meal_plan_item)
            existing_session = await self._find_planned_session_for_item(
                meal_plan_item.id
            )
            if existing_session is not None:
                # Idempotent retry: release the item locks, return the session.
                # Rollback expires ORM attributes even with expire_on_commit=False.
                # Materialize the response before rollback to avoid async lazy IO.
                response = self.helper.to_session_dto(existing_session)
                await self.db_session.rollback()
                return response
            await ensure_plan_recipe_allowed(
                self.db_session, user_id, meal_plan_item.recipe_id
            )
            recipe = await self._find_recipe(meal_plan_item.recipe_id)
            recipe_ingredients = await self._find_recipe_ingredients(recipe.id)
            batches = await self._find_active_batches(user_id, recipe_ingredients)
            availability = self.helper.build_availability(
                recipe,
                recipe_ingredients,
                batches,
                meal_plan_item.servings,
            )
            if availability.state == "unknown" or any(
                item.state == "unknown" and not item.is_optional
                for item in availability.items
            ):
                raise InsufficientInventoryError(
                    "Recipe availability cannot be determined"
                )
            invalid_optional_ids = {
                item.recipe_ingredient_id
                for item in availability.items
                if item.is_optional and item.required_quantity is None
            }
            recipe_ingredients = [
                (line, ingredient)
                for line, ingredient in recipe_ingredients
                if line.id not in invalid_optional_ids
            ]
            preview = self.helper.build_preview(
                recipe,
                recipe_ingredients,
                batches,
                meal_plan_item.servings,
            )
            nutrition_snapshot = preview.nutrition_estimate.model_dump()
            cooking_session = CookingSessionModel(
                user_id=user_id,
                recipe_id=recipe.id,
                meal_plan_item_id=meal_plan_item.id,
                servings=meal_plan_item.servings,
                status=CookingSessionStatus.PLANNED,
                nutrition_snapshot=nutrition_snapshot,
            )
            self.db_session.add(cooking_session)
            await self.db_session.commit()
            return self.helper.to_session_dto(cooking_session)
        except (HTTPException, SQLAlchemyError):
            await self.db_session.rollback()
            raise

    async def complete_session(
        self,
        user_id: UUID,
        session_id: UUID,
        idempotency_key: str,
        request: CompleteCookingSessionRequestDTO,
    ) -> CookingCompletionResponseDTO:
        """Atomically deduct locked batches and create auditable cooking records."""
        try:
            previous_session = await self._find_session_by_idempotency_key(
                user_id,
                idempotency_key,
            )
            if previous_session is not None:
                self._validate_completion_retry(previous_session, session_id, request)
                return await self._existing_completion_response(previous_session)

            session_reference = await self._find_session_by_id(user_id, session_id)
            meal_plan_item = await self._find_locked_meal_plan_item(
                user_id,
                self._meal_plan_item_id(session_reference),
            )
            cooking_session = await self._find_locked_session(user_id, session_id)
            previous_session = await self._find_session_by_idempotency_key(
                user_id,
                idempotency_key,
            )
            if previous_session is not None:
                self._validate_completion_retry(previous_session, session_id, request)
                return await self._existing_completion_response(previous_session)
            self._ensure_session_is_completable(cooking_session)
            self._ensure_session_matches_meal_plan_item(
                cooking_session,
                meal_plan_item,
            )
            self._ensure_meal_plan_item_is_planned(meal_plan_item)

            await ensure_plan_recipe_allowed(
                self.db_session, user_id, cooking_session.recipe_id
            )
            recipe = await self._find_recipe(cooking_session.recipe_id)
            recipe_ingredients = await self._find_recipe_ingredients(recipe.id)
            locked_batches = await self._find_locked_batches(
                user_id,
                recipe_ingredients,
            )
            availability = self.helper.build_availability(
                recipe,
                recipe_ingredients,
                locked_batches,
                cooking_session.servings
                * (
                    0.5
                    if request.consumption_mode is CookingConsumptionMode.HALF
                    else 1
                ),
            )
            if (
                availability.state == "unknown"
                or any(item.state == "unknown" and not item.is_optional
                       for item in availability.items)
                or (request.consumption_mode is not CookingConsumptionMode.CUSTOM
                    and availability.state != "sufficient")
            ):
                raise InsufficientInventoryError()
            invalid_optional_ids = {
                item.recipe_ingredient_id
                for item in availability.items
                if item.is_optional and item.required_quantity is None
            }
            recipe_ingredients = [
                (line, ingredient)
                for line, ingredient in recipe_ingredients
                if line.id not in invalid_optional_ids
            ]
            resolved_consumptions = self.helper.resolve_consumptions(
                cooking_session,
                recipe,
                recipe_ingredients,
                locked_batches,
                request,
            )
            cooking_session.idempotency_key = idempotency_key
            completion = self.helper.apply_completion(
                cooking_session,
                recipe,
                recipe_ingredients,
                locked_batches,
                resolved_consumptions,
                request.consumption_mode,
            )
            completed_at = cooking_session.completed_at
            if completed_at is None:
                raise ValueError("Cooking completion timestamp is missing")
            await self.db_session.flush()
            stage_waste_reduction_events(
                self.db_session,
                completion.waste_reduction_snapshots,
                consumed_at=completed_at,
                warning_days=self.warning_days,
            )
            meal_plan_item.status = MealPlanItemStatus.COMPLETED
            cooking_session.completion_receipt = {
                **completion.response.model_dump(mode="json"),
                "_request": request.model_dump(mode="json"),
            }
            await self.db_session.commit()
            return completion.response
        except IntegrityError as error:
            await self.db_session.rollback()
            raise CookingCompletionConflictError(
                "Cooking completion was already submitted",
            ) from error
        except (HTTPException, SQLAlchemyError, ValueError):
            await self.db_session.rollback()
            raise

    async def create_leftover(
        self,
        user_id: UUID,
        session_id: UUID,
        request: CreateCookedLeftoverRequestDTO,
    ) -> CookedLeftoverResponseDTO:
        """Create the single COOKED_FOOD batch linked to a completed cooking session."""
        try:
            # Locking the session serializes concurrent requests, so the
            # second one sees the first leftover and is rejected.
            cooking_session = await self._find_locked_session(user_id, session_id)
            if cooking_session.status is not CookingSessionStatus.COMPLETED:
                raise CookingCompletionConflictError(
                    "Leftovers can only be created for completed cooking sessions",
                )
            existing = await self._find_leftover_batch(cooking_session.id)
            if existing is not None:
                if (existing.initial_quantity == request.quantity and existing.unit == request.unit
                        and existing.storage_mode == request.storage_mode and existing.note == request.note
                        and (request.expires_at is None or existing.expires_at == request.expires_at)):
                    # Recover a lost response without adding a second batch or ledger row.
                    response = CookedLeftoverResponseDTO(
                        batch_id=existing.id, cooking_session_id=cooking_session.id,
                        batch_type=existing.batch_type, quantity=existing.current_quantity,
                        unit=existing.unit, storage_mode=existing.storage_mode,
                        expires_at=existing.expires_at, created_at=existing.created_at,
                    )
                    await self.db_session.rollback()
                    return response
                raise CookingCompletionConflictError(
                    "Leftover already exists with different values; review inventory",
                )
            # The mobile app records portions as PIECE. Mass and volume are
            # not comparable with the session's serving count.
            if request.unit == MeasurementUnit.PIECE and request.quantity > cooking_session.servings:
                raise CookingCompletionConflictError(
                    "Leftover portions cannot exceed cooked servings",
                )
            recipe = await self._find_recipe(cooking_session.recipe_id)

            now = datetime.now(UTC)
            expires_at = request.expires_at
            expiration_source = (
                ExpirationSource.USER_OVERRIDE
                if expires_at is not None
                else ExpirationSource.ESTIMATED
            )
            if expires_at is None:
                expires_at = now + timedelta(days=3)

            leftover_batch = InventoryBatchModel(
                user_id=user_id,
                master_ingredient_id=None,
                custom_name=recipe.name,
                batch_type=InventoryBatchType.COOKED_FOOD,
                initial_quantity=request.quantity,
                current_quantity=request.quantity,
                unit=request.unit,
                storage_mode=request.storage_mode,
                status=InventoryBatchStatus.ACTIVE,
                expires_at=expires_at,
                expiration_source=expiration_source,
                note=request.note,
                source=InventorySource.LEFTOVER,
                source_cooking_session_id=cooking_session.id,
            )
            self.db_session.add(leftover_batch)
            await self.db_session.flush()

            ledger_entry = InventoryLedgerEntryModel(
                user_id=user_id,
                inventory_batch_id=leftover_batch.id,
                event_type=InventoryLedgerEventType.LEFTOVER_CREATED,
                quantity_before=0.0,
                quantity_delta=request.quantity,
                quantity_after=request.quantity,
                unit=request.unit,
                cooking_session_id=cooking_session.id,
            )
            self.db_session.add(ledger_entry)
            await self.db_session.commit()

            return CookedLeftoverResponseDTO(
                batch_id=leftover_batch.id,
                cooking_session_id=cooking_session.id,
                batch_type=leftover_batch.batch_type,
                quantity=leftover_batch.current_quantity,
                unit=leftover_batch.unit,
                storage_mode=leftover_batch.storage_mode,
                expires_at=leftover_batch.expires_at,
                created_at=leftover_batch.created_at,
            )
        except (CookingDomainError, SQLAlchemyError):
            await self.db_session.rollback()
            raise

    async def get_cooking_history(
        self,
        user_id: UUID,
    ) -> CookingHistoryListResponseDTO:
        """List all completed cooking sessions for the authenticated user."""
        try:
            result = await self.db_session.execute(
                select(CookingSessionModel)
                .where(
                    CookingSessionModel.user_id == user_id,
                    CookingSessionModel.status == CookingSessionStatus.COMPLETED,
                )
                .order_by(CookingSessionModel.completed_at.desc()),
            )
            sessions = list(result.scalars().all())
            recipe_ids = [s.recipe_id for s in sessions]
            recipes_by_id = {}
            if recipe_ids:
                recipes_result = await self.db_session.execute(
                    select(RecipeModel).where(RecipeModel.id.in_(recipe_ids)),
                )
                for recipe in recipes_result.scalars().all():
                    recipes_by_id[recipe.id] = recipe

            items = [
                CookingHistorySummaryDTO(
                    session_id=s.id,
                    recipe_id=s.recipe_id,
                    recipe_name=recipes_by_id[s.recipe_id].name
                    if s.recipe_id in recipes_by_id
                    else "Unknown Recipe",
                    servings=s.servings,
                    status=s.status,
                    completed_at=s.completed_at,
                )
                for s in sessions
            ]
            return CookingHistoryListResponseDTO(items=items)
        except SQLAlchemyError:
            await self.db_session.rollback()
            raise

    async def get_cooking_history_detail(
        self,
        user_id: UUID,
        session_id: UUID,
    ) -> CookingHistoryDetailResponseDTO:
        """Get detail of one completed cooking session, consumptions, and leftover."""
        try:
            cooking_session = await self._find_session_by_id(user_id, session_id)
            recipe = await self._find_recipe(cooking_session.recipe_id)

            consumptions_result = await self.db_session.execute(
                select(CookingConsumptionModel)
                .where(CookingConsumptionModel.cooking_session_id == cooking_session.id)
                .order_by(CookingConsumptionModel.created_at),
            )
            consumptions = [
                CookingConsumptionDTO(
                    recipe_ingredient_id=c.recipe_ingredient_id,
                    inventory_batch_id=c.inventory_batch_id,
                    quantity=c.quantity,
                    unit=c.unit,
                )
                for c in consumptions_result.scalars().all()
            ]

            leftover_batch = await self._find_leftover_batch(cooking_session.id)

            return CookingHistoryDetailResponseDTO(
                session=self.helper.to_session_dto(cooking_session),
                recipe_id=recipe.id,
                recipe_name=recipe.name,
                consumptions=consumptions,
                leftover_batch_id=leftover_batch.id if leftover_batch else None,
                completed_at=cooking_session.completed_at,
            )
        except (CookingDomainError, SQLAlchemyError):
            await self.db_session.rollback()
            raise

    async def _find_planned_session_for_item(
        self,
        meal_plan_item_id: UUID,
    ) -> CookingSessionModel | None:
        """Return the oldest PLANNED session already created for a plan item."""
        result = await self.db_session.execute(
            select(CookingSessionModel)
            .where(
                CookingSessionModel.meal_plan_item_id == meal_plan_item_id,
                CookingSessionModel.status == CookingSessionStatus.PLANNED,
            )
            .order_by(CookingSessionModel.created_at, CookingSessionModel.id)
            .limit(1),
        )
        return result.scalar_one_or_none()

    async def _find_leftover_batch(
        self,
        session_id: UUID,
    ) -> InventoryBatchModel | None:
        """Return the oldest leftover of a session; legacy duplicates stay readable."""
        result = await self.db_session.execute(
            select(InventoryBatchModel)
            .where(
                InventoryBatchModel.source_cooking_session_id == session_id,
                InventoryBatchModel.source == InventorySource.LEFTOVER,
            )
            .order_by(InventoryBatchModel.created_at, InventoryBatchModel.id)
            .limit(1),
        )
        return result.scalar_one_or_none()

    async def _find_session_by_id(
        self,
        user_id: UUID,
        session_id: UUID,
    ) -> CookingSessionModel:
        result = await self.db_session.execute(
            select(CookingSessionModel).where(
                CookingSessionModel.id == session_id,
                CookingSessionModel.user_id == user_id,
            ),
        )
        cooking_session = result.scalar_one_or_none()
        if cooking_session is None:
            raise CookingSessionNotFoundError()
        return cooking_session

    async def _find_recipe(self, recipe_id: UUID) -> RecipeModel:
        result = await self.db_session.execute(
            select(RecipeModel).where(RecipeModel.id == recipe_id),
        )
        recipe = result.scalar_one_or_none()
        if recipe is None:
            raise RecipeNotFoundError()
        return recipe

    async def _find_meal_plan_item(
        self,
        user_id: UUID,
        meal_plan_item_id: UUID,
    ) -> MealPlanItemModel:
        result = await self.db_session.execute(
            select(MealPlanItemModel)
            .join(MealPlanModel, MealPlanModel.id == MealPlanItemModel.meal_plan_id)
            .where(
                MealPlanItemModel.id == meal_plan_item_id,
                MealPlanModel.user_id == user_id,
            ),
        )
        meal_plan_item = result.scalar_one_or_none()
        if meal_plan_item is None:
            raise MealPlanItemNotFoundError()
        return meal_plan_item

    async def _find_locked_meal_plan_item(
        self,
        user_id: UUID,
        meal_plan_item_id: UUID,
    ) -> MealPlanItemModel:
        """Lock the owning plan before its item for a cooking write."""
        plan = (
            await self.db_session.execute(
                select(MealPlanModel)
                .join(
                    MealPlanItemModel,
                    MealPlanItemModel.meal_plan_id == MealPlanModel.id,
                )
                .where(
                    MealPlanItemModel.id == meal_plan_item_id,
                    MealPlanModel.user_id == user_id,
                )
                .with_for_update(of=MealPlanModel)
            )
        ).scalar_one_or_none()
        if plan is None:
            raise MealPlanItemNotFoundError()
        meal_plan_item = (
            await self.db_session.execute(
                select(MealPlanItemModel)
                .where(
                    MealPlanItemModel.id == meal_plan_item_id,
                    MealPlanItemModel.meal_plan_id == plan.id,
                )
                .with_for_update()
            )
        ).scalar_one_or_none()
        if meal_plan_item is None:
            raise MealPlanItemNotFoundError()
        return meal_plan_item

    async def _find_session_by_idempotency_key(
        self,
        user_id: UUID,
        idempotency_key: str,
    ) -> CookingSessionModel | None:
        result = await self.db_session.execute(
            select(CookingSessionModel).where(
                CookingSessionModel.user_id == user_id,
                CookingSessionModel.idempotency_key == idempotency_key,
            ),
        )
        return result.scalar_one_or_none()

    async def _find_locked_session(
        self,
        user_id: UUID,
        session_id: UUID,
    ) -> CookingSessionModel:
        result = await self.db_session.execute(
            select(CookingSessionModel)
            .where(
                CookingSessionModel.id == session_id,
                CookingSessionModel.user_id == user_id,
            )
            .with_for_update(),
        )
        cooking_session = result.scalar_one_or_none()
        if cooking_session is None:
            raise CookingSessionNotFoundError()
        return cooking_session

    async def _find_recipe_ingredients(
        self,
        recipe_id: UUID,
    ) -> list[tuple[RecipeIngredientModel, MasterIngredientModel]]:
        result = await self.db_session.execute(
            select(RecipeIngredientModel, MasterIngredientModel)
            .join(
                MasterIngredientModel,
                MasterIngredientModel.id == RecipeIngredientModel.master_ingredient_id,
            )
            .options(joinedload(MasterIngredientModel.category))
            .where(RecipeIngredientModel.recipe_id == recipe_id)
            .order_by(RecipeIngredientModel.created_at),
        )
        return list(result.tuples().all())

    async def _find_active_batches(
        self,
        user_id: UUID,
        recipe_ingredients: list[tuple[RecipeIngredientModel, MasterIngredientModel]],
    ) -> list[InventoryBatchModel]:
        """Load the user's active stock; lines match batches by id or name alias."""
        if not recipe_ingredients:
            return []
        result = await self.db_session.execute(
            select(InventoryBatchModel)
            .options(joinedload(InventoryBatchModel.master_ingredient))
            .where(
                InventoryBatchModel.user_id == user_id,
                InventoryBatchModel.status == InventoryBatchStatus.ACTIVE,
                InventoryBatchModel.freshcheck_spoiled_at.is_(None),
                InventoryBatchModel.current_quantity > 0,
            )
            .order_by(InventoryBatchModel.created_at),
        )
        return list(result.scalars().all())

    async def _find_locked_batches(
        self,
        user_id: UUID,
        recipe_ingredients: list[tuple[RecipeIngredientModel, MasterIngredientModel]],
    ) -> list[InventoryBatchModel]:
        """Lock only the active batches that can satisfy a line of this recipe.

        Matching uses name aliases, which SQL cannot express, so candidates are
        read unlocked first and then the matching rows are locked and re-read.
        """
        candidates = await self._find_active_batches(user_id, recipe_ingredients)
        lines = [
            (line, ingredient)
            for line, ingredient in recipe_ingredients
            if not is_excluded_line(line)
        ]
        matching_ids = [
            batch.id
            for batch in candidates
            if any(
                batch_matches_line(batch, line, ingredient)
                for line, ingredient in lines
            )
        ]
        if not matching_ids:
            return []
        result = await self.db_session.execute(
            select(InventoryBatchModel)
            .options(joinedload(InventoryBatchModel.master_ingredient))
            .where(
                InventoryBatchModel.id.in_(matching_ids),
                InventoryBatchModel.user_id == user_id,
                InventoryBatchModel.status == InventoryBatchStatus.ACTIVE,
                InventoryBatchModel.freshcheck_spoiled_at.is_(None),
                InventoryBatchModel.current_quantity > 0,
            )
            # Stable lock order between concurrent completions.
            .order_by(InventoryBatchModel.id)
            .with_for_update(of=InventoryBatchModel)
            # The unlocked read put these rows in the identity map; refresh them
            # with the locked values so deductions never use a stale quantity.
            .execution_options(populate_existing=True),
        )
        return list(result.scalars().all())

    @staticmethod
    def _validate_completion_retry(
        cooking_session: CookingSessionModel,
        session_id: UUID,
        request: CompleteCookingSessionRequestDTO,
    ) -> None:
        if cooking_session.id != session_id or cooking_session.consumption_mode != request.consumption_mode:
            raise CookingCompletionConflictError("Idempotency key belongs to a different cooking request")
        receipt = cooking_session.completion_receipt or {}
        original_request = receipt.get("_request")
        if original_request is not None and original_request != request.model_dump(mode="json"):
            raise CookingCompletionConflictError("Idempotency key belongs to a different cooking request")

    async def _existing_completion_response(
        self,
        cooking_session: CookingSessionModel,
    ) -> CookingCompletionResponseDTO:
        if cooking_session.status is not CookingSessionStatus.COMPLETED:
            raise CookingCompletionConflictError(
                "Idempotency key belongs to an incomplete cooking session",
            )
        if cooking_session.completion_receipt is not None:
            return CookingCompletionResponseDTO.model_validate(cooking_session.completion_receipt)
        consumption_result = await self.db_session.execute(
            select(CookingConsumptionModel)
            .where(CookingConsumptionModel.cooking_session_id == cooking_session.id)
            .order_by(CookingConsumptionModel.created_at),
        )
        consumptions = list(consumption_result.scalars().all())
        batches = await self._find_current_batches_for_consumptions(consumptions)
        return self.helper.build_saved_completion_response(
            cooking_session,
            consumptions,
            batches,
        )

    async def _find_current_batches_for_consumptions(
        self,
        consumptions: list[CookingConsumptionModel],
    ) -> list[InventoryBatchModel]:
        batch_ids = [consumption.inventory_batch_id for consumption in consumptions]
        if not batch_ids:
            return []
        result = await self.db_session.execute(
            select(InventoryBatchModel).where(InventoryBatchModel.id.in_(batch_ids)),
        )
        return list(result.scalars().all())

    @staticmethod
    def _ensure_session_is_completable(cooking_session: CookingSessionModel) -> None:
        if cooking_session.status is CookingSessionStatus.COMPLETED:
            raise CookingCompletionConflictError("Cooking session is already completed")
        if cooking_session.status is CookingSessionStatus.CANCELLED:
            raise CookingCompletionConflictError(
                "Cancelled cooking session cannot complete"
            )

    @staticmethod
    def _meal_plan_item_id(cooking_session: CookingSessionModel) -> UUID:
        if cooking_session.meal_plan_item_id is None:
            raise CookingCompletionConflictError(
                "Cooking session is not linked to a meal plan item"
            )
        return cooking_session.meal_plan_item_id

    @staticmethod
    def _ensure_meal_plan_item_is_planned(meal_plan_item: MealPlanItemModel) -> None:
        if meal_plan_item.status is not MealPlanItemStatus.PLANNED:
            raise CookingCompletionConflictError(
                "Meal plan item is no longer available for cooking"
            )
        if slot_is_past(meal_plan_item.planned_for, meal_plan_item.meal_slot):
            raise CookingCompletionConflictError("Meal slot has already passed")

    @staticmethod
    def _ensure_session_matches_meal_plan_item(
        cooking_session: CookingSessionModel,
        meal_plan_item: MealPlanItemModel,
    ) -> None:
        if (
            cooking_session.meal_plan_item_id != meal_plan_item.id
            or cooking_session.recipe_id != meal_plan_item.recipe_id
            or cooking_session.servings != meal_plan_item.servings
        ):
            raise CookingCompletionConflictError(
                "Cooking session no longer matches its meal plan item"
            )
