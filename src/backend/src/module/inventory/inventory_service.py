"""Inventory calculations and database orchestration."""

import inspect
from collections.abc import Sequence
from dataclasses import dataclass
from datetime import datetime, timedelta
from math import isfinite
from typing import Any, Protocol
from uuid import UUID
from zoneinfo import ZoneInfo

from fastapi import HTTPException, status
from sqlalchemy import and_, func, or_, select
from sqlalchemy.exc import IntegrityError, SQLAlchemyError
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.sql.elements import ColumnElement
from sqlalchemy.sql.functions import count

from AI.kitchen_measures import KitchenUnit, canonical_measure
from src.model.cooking_session_model import CookingSessionModel
from src.model.enum_model import (
    ExpirationSource,
    InventoryBatchStatus,
    InventoryBatchType,
    InventoryLedgerEventType,
    InventorySource,
    MeasurementUnit,
    StorageMode,
)
from src.model.inventory_batch_model import InventoryBatchModel
from src.model.inventory_ledger_entry_model import InventoryLedgerEntryModel
from src.model.master_ingredient_model import MasterIngredientModel
from src.model.recipe_model import RecipeModel
from src.model.shelf_life_rule_model import ShelfLifeRuleModel
from src.module.extractions.extraction_service import normalize_catalog_code
from src.module.inventory.inventory_dto import (
    ConsumeInventoryBatchRequestDTO,
    CreateInventoryBatchRequestDTO,
    FreshnessState,
    InventoryAdjustmentRequestDTO,
    InventoryBatchDTO,
    InventoryBatchListResponseDTO,
    InventoryBatchQueryDTO,
    InventoryBatchSummaryDTO,
    InventoryLedgerEntryDTO,
    InventoryLedgerListResponseDTO,
    InventoryLedgerQueryDTO,
    InventorySummaryResponseDTO,
    MoveInventoryBatchRequestDTO,
    UpdateInventoryBatchRequestDTO,
    WasteIngredientListResponseDTO,
    WasteIngredientQueryDTO,
)
from src.service.fefo_service import are_units_compatible, convert_quantity
from src.service.freshcheck_repository import default_batch_expiry

_QUANTITY_EPSILON = 1e-9
_PRODUCT_TIMEZONE = ZoneInfo("Asia/Ho_Chi_Minh")


class RecordAdder(Protocol):
    """Smallest persistence surface needed by quantity mutation logic."""

    def add(self, instance: object) -> None:
        """Stage one ORM instance for persistence."""


class InventoryConflictError(HTTPException):
    """Reject an inventory mutation that conflicts with current stock."""

    def __init__(self, detail: str = "Inventory quantity conflict") -> None:
        super().__init__(status_code=status.HTTP_409_CONFLICT, detail=detail)


class InventoryBatchNotFoundError(HTTPException):
    """Hide whether an unknown batch belongs to another user."""

    def __init__(self) -> None:
        super().__init__(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Inventory batch was not found",
        )


class InventoryIngredientNotFoundError(HTTPException):
    """Reject a catalog identity that does not exist."""

    def __init__(self) -> None:
        super().__init__(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Ingredient was not found",
        )


class IngredientNotSupportedError(HTTPException):
    """Reject a custom ingredient name that the catalog cannot recognize."""

    def __init__(self, detail: str = "INGREDIENT_NOT_SUPPORTED") -> None:
        super().__init__(
            status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
            detail=detail,
        )


class IngredientResolver(Protocol):
    """Resolve free-text ingredient names to catalog master ingredient IDs."""

    async def resolve(self, name: str, session: AsyncSession) -> UUID | None:
        """Return the master ingredient ID if recognized, or None."""
        ...


class SmartParserIngredientResolver:
    """Resolve free-text ingredient names to master ingredient IDs using the deterministic smart parser."""

    def __init__(self, parser: Any | None = None) -> None:
        self._parser = parser

    def _get_parser(self) -> Any:
        if self._parser is not None:
            return self._parser
        from AI.extraction.service import get_ai_extraction_service

        return get_ai_extraction_service().pantry_parser

    async def resolve(self, name: str, session: AsyncSession) -> UUID | None:
        parser = self._get_parser()
        matched = parser.resolve_master_ingredient(name)
        if not matched:
            return None
        code = normalize_catalog_code(matched.get("code"))
        if not code:
            return None
        result = await session.execute(
            select(MasterIngredientModel.id).where(
                MasterIngredientModel.source_code == code
            )
        )
        return result.scalar_one_or_none()


@dataclass(frozen=True, slots=True)
class InventoryQuantityChange:
    """One validated quantity mutation shared by inventory and cooking."""

    user_id: UUID
    quantity_delta: float
    event_type: InventoryLedgerEventType
    idempotency_key: str | None
    reason: str | None
    cooking_session_id: UUID | None = None


def apply_quantity_change(
    db_session: RecordAdder,
    batch: InventoryBatchModel,
    change: InventoryQuantityChange,
) -> InventoryLedgerEntryModel:
    """Mutate one locked balance and stage its arithmetically matching ledger."""
    if batch.user_id != change.user_id:
        raise InventoryConflictError()
    if batch.status in {
        InventoryBatchStatus.ARCHIVED,
        InventoryBatchStatus.DISCARDED,
    }:
        raise InventoryConflictError("Inactive inventory batch cannot be adjusted")
    if batch.freshcheck_spoiled_at is not None and change.event_type in {
        InventoryLedgerEventType.MANUAL_CONSUMPTION,
        InventoryLedgerEventType.COOKING_CONSUMPTION,
    }:
        raise InventoryConflictError("FreshCheck marked this batch as spoiled")
    if (
        not isfinite(change.quantity_delta)
        or abs(change.quantity_delta) <= _QUANTITY_EPSILON
    ):
        raise InventoryConflictError("Quantity change must be finite and non-zero")

    quantity_before = batch.current_quantity
    quantity_after = quantity_before + change.quantity_delta
    if quantity_after < -_QUANTITY_EPSILON:
        raise InventoryConflictError("Inventory quantity cannot become negative")

    # DEPLETED and DISCARDED require exactly zero in the database.
    batch.current_quantity = 0.0 if quantity_after <= _QUANTITY_EPSILON else quantity_after
    if change.event_type is InventoryLedgerEventType.DISCARDED:
        if batch.current_quantity > _QUANTITY_EPSILON:
            raise InventoryConflictError("Discard must consume the full batch")
        batch.status = InventoryBatchStatus.DISCARDED
    elif batch.current_quantity <= _QUANTITY_EPSILON:
        batch.status = InventoryBatchStatus.DEPLETED
    else:
        batch.status = InventoryBatchStatus.ACTIVE

    ledger = InventoryLedgerEntryModel(
        user_id=change.user_id,
        inventory_batch_id=batch.id,
        event_type=change.event_type,
        quantity_before=quantity_before,
        quantity_delta=-quantity_before if batch.current_quantity == 0 else change.quantity_delta,
        quantity_after=batch.current_quantity,
        unit=batch.unit,
        cooking_session_id=change.cooking_session_id,
        idempotency_key=change.idempotency_key,
        reason=change.reason,
    )
    db_session.add(ledger)
    return ledger


class InventoryService:
    """Orchestrate ownership-safe inventory queries and atomic mutations."""

    def __init__(
        self,
        db_session: AsyncSession,
        warning_days: int = 3,
        ingredient_resolver: IngredientResolver | None = None,
    ) -> None:
        self.db_session = db_session
        self.warning_days = warning_days
        self._ingredient_resolver = (
            ingredient_resolver
            if ingredient_resolver is not None
            else SmartParserIngredientResolver()
        )

    async def _resolve_ingredient_name(self, name: str) -> UUID | None:
        resolver = self._ingredient_resolver
        if resolver is None:
            return None
        if hasattr(resolver, "resolve"):
            return await resolver.resolve(name, self.db_session)
        if callable(resolver):
            try:
                res = resolver(name, self.db_session)
            except TypeError:
                res = resolver(name)
            if inspect.isawaitable(res):
                return await res
            return res
        return None

    async def create_batch(
        self,
        user_id: UUID,
        body: CreateInventoryBatchRequestDTO,
        idempotency_key: str,
    ) -> InventoryBatchDTO:
        """Create one manual batch with an INITIAL_STOCK ledger entry."""
        existing = await self._find_idempotent_batch(
            user_id,
            idempotency_key,
            InventoryLedgerEventType.INITIAL_STOCK,
        )
        if existing is not None:
            return await self._to_batch_dto(existing)

        if body.custom_name is not None:
            master_id = await self._resolve_ingredient_name(body.custom_name)
            if master_id is None:
                raise IngredientNotSupportedError()
            body = body.model_copy(
                update={"master_ingredient_id": master_id, "custom_name": None}
            )

        try:
            batch = await self.stage_batch(
                user_id,
                body,
                idempotency_key,
                reason="Manual batch creation",
                skip_idempotency_check=True,
            )
            await self.db_session.commit()
            return await self._to_batch_dto(batch)
        except IntegrityError as error:
            await self.db_session.rollback()
            existing = await self._find_idempotent_batch(
                user_id,
                idempotency_key,
                InventoryLedgerEventType.INITIAL_STOCK,
            )
            if existing is not None:
                return await self._to_batch_dto(existing)
            raise InventoryConflictError(
                "Inventory batch creation conflicted"
            ) from error
        except (HTTPException, SQLAlchemyError):
            await self.db_session.rollback()
            raise

    async def stage_batch(
        self,
        user_id: UUID,
        body: CreateInventoryBatchRequestDTO,
        idempotency_key: str,
        *,
        reason: str,
        skip_idempotency_check: bool = False,
    ) -> InventoryBatchModel:
        """Stage initial stock without committing a caller-owned transaction."""
        if not skip_idempotency_check:
            existing = await self._find_idempotent_batch(
                user_id,
                idempotency_key,
                InventoryLedgerEventType.INITIAL_STOCK,
            )
            if existing is not None:
                return existing
        ingredient = await self._find_ingredient(body.master_ingredient_id)
        if isinstance(body.unit, KitchenUnit):
            quantity, unit = canonical_measure(body.quantity, body.unit, ingredient.source_code if ingredient else None)
            if not isfinite(quantity) or quantity <= 0:
                raise HTTPException(status_code=422, detail="Converted quantity must be finite")
            body = body.model_copy(update={
                "quantity": quantity, "unit": MeasurementUnit(unit),
                "unit_cost": None if body.unit_cost is None else body.unit_cost * (body.quantity / quantity),
            })
        entered_at = datetime.now(_PRODUCT_TIMEZONE)
        expires_at = body.expires_at
        expiration_source = ExpirationSource.MANUFACTURER
        if expires_at is None:
            expires_at = await default_batch_expiry(
                self.db_session, body.master_ingredient_id, body.storage_mode, entered_at
            )
            expiration_source = ExpirationSource.ESTIMATED
        batch = InventoryBatchModel(
            created_at=entered_at,
            user_id=user_id,
            master_ingredient_id=body.master_ingredient_id,
            custom_name=body.custom_name,
            batch_type=InventoryBatchType.RAW_INGREDIENT,
            initial_quantity=body.quantity,
            current_quantity=body.quantity,
            unit=body.unit,
            storage_mode=body.storage_mode,
            status=InventoryBatchStatus.ACTIVE,
            purchased_at=body.purchased_at,
            packaged_at=body.packaged_at,
            stored_at=body.stored_at,
            expires_at=expires_at,
            expiration_source=expiration_source,
            unit_cost=body.unit_cost,
            note=body.note,
            media_url=body.media_url,
            source=InventorySource.MANUAL,
        )
        self.db_session.add(batch)
        await self.db_session.flush()
        self.db_session.add(
            InventoryLedgerEntryModel(
                user_id=user_id,
                inventory_batch_id=batch.id,
                event_type=InventoryLedgerEventType.INITIAL_STOCK,
                quantity_before=0.0,
                quantity_delta=body.quantity,
                quantity_after=body.quantity,
                unit=body.unit,
                idempotency_key=idempotency_key,
                reason=reason,
            )
        )
        return batch

    async def list_batches(
        self,
        user_id: UUID,
        query: InventoryBatchQueryDTO,
    ) -> InventoryBatchListResponseDTO:
        """List owned batches with filters and deterministic ordering."""
        filters = self._batch_filters(
            user_id,
            query.batch_status,
            query.storage_mode,
            query.master_ingredient_id,
        )
        try:
            total = int(
                (
                    await self.db_session.execute(
                        select(count()).select_from(InventoryBatchModel).where(*filters)
                    )
                ).scalar_one()
            )
            result = await self.db_session.execute(
                select(InventoryBatchModel)
                .where(*filters)
                .order_by(
                    InventoryBatchModel.created_at.desc(),
                    InventoryBatchModel.id.desc(),
                )
                .offset((query.page - 1) * query.per_page)
                .limit(query.per_page)
            )
            batches = list(result.scalars().all())
            names = await self._ingredient_names(batches)
            return InventoryBatchListResponseDTO(
                items=[
                    self._map_batch(
                        batch,
                        names.get(batch.master_ingredient_id)
                        if batch.master_ingredient_id is not None
                        else None,
                    )
                    for batch in batches
                ],
                total=total,
                page=query.page,
                per_page=query.per_page,
            )
        except SQLAlchemyError:
            await self.db_session.rollback()
            raise

    async def list_waste(
        self,
        user_id: UUID,
        query: WasteIngredientQueryDTO,
    ) -> WasteIngredientListResponseDTO:
        """List expired batches that still contain the user's current stock."""
        filters = (
            InventoryBatchModel.user_id == user_id,
            InventoryBatchModel.status == InventoryBatchStatus.ACTIVE,
            InventoryBatchModel.current_quantity > 0,
            func.coalesce(InventoryBatchModel.freshcheck_spoiled_at, InventoryBatchModel.expires_at)
            <= datetime.now(_PRODUCT_TIMEZONE),
        )
        deadline = func.coalesce(InventoryBatchModel.freshcheck_spoiled_at, InventoryBatchModel.expires_at)
        expiration_order = deadline.asc() if query.order == "asc" else deadline.desc()
        id_order = (
            InventoryBatchModel.id.asc()
            if query.order == "asc"
            else InventoryBatchModel.id.desc()
        )
        try:
            total = int(
                (
                    await self.db_session.execute(
                        select(count()).select_from(InventoryBatchModel).where(*filters)
                    )
                ).scalar_one()
            )
            result = await self.db_session.execute(
                select(InventoryBatchModel)
                .where(*filters)
                .order_by(expiration_order, id_order)
                .offset(query.offset)
                .limit(query.limit)
            )
            batches = list(result.scalars().all())
            names = await self._ingredient_names(batches)
            return WasteIngredientListResponseDTO(
                items=[
                    self._map_batch(
                        batch,
                        names.get(batch.master_ingredient_id)
                        if batch.master_ingredient_id is not None
                        else None,
                    )
                    for batch in batches
                ],
                total=total,
                limit=query.limit,
                offset=query.offset,
            )
        except SQLAlchemyError:
            await self.db_session.rollback()
            raise

    async def get_batch(self, user_id: UUID, batch_id: UUID) -> InventoryBatchDTO:
        """Read one batch through an ownership-constrained query."""
        try:
            batch = await self._find_batch(user_id, batch_id, lock=False)
            return await self._to_batch_dto(batch)
        except (HTTPException, SQLAlchemyError):
            await self.db_session.rollback()
            raise

    async def update_batch(
        self,
        user_id: UUID,
        batch_id: UUID,
        body: UpdateInventoryBatchRequestDTO,
        idempotency_key: str,
    ) -> InventoryBatchDTO:
        """Update metadata once and append one zero-delta audit."""
        try:
            existing = await self._find_idempotent_batch(
                user_id,
                idempotency_key,
                InventoryLedgerEventType.METADATA_UPDATED,
                batch_id=batch_id,
            )
            if existing is not None:
                return await self._to_batch_dto(existing)
            batch = await self._find_batch(user_id, batch_id, lock=True)
            expiration_was_submitted = "expires_at" in body.model_fields_set
            if (
                expiration_was_submitted
                and body.expires_at is None
                and batch.expiration_source is ExpirationSource.MANUFACTURER
            ):
                raise InventoryConflictError(
                    "Manufacturer expiration cannot be cleared"
                )
            values = body.model_dump(
                exclude_unset=True,
                exclude={"expires_at", "reason"},
            )
            for field_name, value in values.items():
                setattr(batch, field_name, value)

            date_anchor_changed = bool(
                {"stored_at", "purchased_at"} & body.model_fields_set
            )
            if expiration_was_submitted and body.expires_at is not None:
                batch.expires_at = body.expires_at
                batch.expiration_source = ExpirationSource.USER_OVERRIDE
            elif expiration_was_submitted or (
                date_anchor_changed
                and batch.expiration_source is ExpirationSource.ESTIMATED
            ):
                await self._recalculate_estimated_expiration(batch)
            self._add_zero_delta_audit(
                batch,
                user_id,
                InventoryLedgerEventType.METADATA_UPDATED,
                idempotency_key,
                body.reason,
            )
            await self.db_session.commit()
            return await self._to_batch_dto(batch)
        except IntegrityError as error:
            await self.db_session.rollback()
            existing = await self._find_idempotent_batch(
                user_id,
                idempotency_key,
                InventoryLedgerEventType.METADATA_UPDATED,
                batch_id=batch_id,
            )
            if existing is not None:
                return await self._to_batch_dto(existing)
            raise InventoryConflictError("Inventory update conflicted") from error
        except (HTTPException, SQLAlchemyError):
            await self.db_session.rollback()
            raise

    async def archive_batch(
        self,
        user_id: UUID,
        batch_id: UUID,
        idempotency_key: str,
        reason: str,
    ) -> None:
        """Archive one owned batch once and retain an explicit audit."""
        try:
            existing = await self._find_idempotent_batch(
                user_id,
                idempotency_key,
                InventoryLedgerEventType.ARCHIVED,
                batch_id=batch_id,
            )
            if existing is not None:
                return
            batch = await self._find_batch(user_id, batch_id, lock=True)
            if batch.status is not InventoryBatchStatus.ARCHIVED:
                batch.status = InventoryBatchStatus.ARCHIVED
                batch.archived_at = datetime.now(_PRODUCT_TIMEZONE)
                self._add_zero_delta_audit(
                    batch,
                    user_id,
                    InventoryLedgerEventType.ARCHIVED,
                    idempotency_key,
                    reason,
                )
                await self.db_session.commit()
        except IntegrityError as error:
            await self.db_session.rollback()
            existing = await self._find_idempotent_batch(
                user_id,
                idempotency_key,
                InventoryLedgerEventType.ARCHIVED,
                batch_id=batch_id,
            )
            if existing is not None:
                return
            raise InventoryConflictError("Inventory archive conflicted") from error
        except (HTTPException, SQLAlchemyError):
            await self.db_session.rollback()
            raise

    async def adjust_batch(
        self,
        user_id: UUID,
        batch_id: UUID,
        body: InventoryAdjustmentRequestDTO,
        idempotency_key: str,
    ) -> InventoryBatchDTO:
        """Lock and mutate one batch exactly once for an idempotency key."""
        quantity_delta = body.quantity_delta
        if body.event_type is InventoryLedgerEventType.DISCARDED:
            quantity_delta = None
        return await self._change_quantity(
            user_id,
            batch_id,
            body.event_type,
            quantity_delta,
            body.reason,
            idempotency_key,
        )

    async def consume_batch(
        self,
        user_id: UUID,
        batch_id: UUID,
        body: ConsumeInventoryBatchRequestDTO,
        idempotency_key: str,
    ) -> InventoryBatchDTO:
        """Consume a positive batch-unit quantity exactly once."""
        return await self._change_quantity(
            user_id,
            batch_id,
            InventoryLedgerEventType.MANUAL_CONSUMPTION,
            -body.quantity,
            body.reason,
            idempotency_key,
        )

    # Each argument is retained in the immutable ledger record for this mutation.
    # pylint: disable-next=too-many-arguments,too-many-positional-arguments
    async def _change_quantity(
        self,
        user_id: UUID,
        batch_id: UUID,
        event_type: InventoryLedgerEventType,
        quantity_delta: float | None,
        reason: str,
        idempotency_key: str,
    ) -> InventoryBatchDTO:
        """Apply one locked, idempotent quantity mutation."""
        try:
            existing = await self._find_idempotent_batch(
                user_id,
                idempotency_key,
                event_type,
                batch_id=batch_id,
            )
            if existing is not None:
                return await self._to_batch_dto(existing)
            batch = await self._find_batch(user_id, batch_id, lock=True)
            if event_type is InventoryLedgerEventType.DISCARDED:
                quantity_delta = -batch.current_quantity
            if quantity_delta is None:
                raise InventoryConflictError("Quantity change is required")
            apply_quantity_change(
                self.db_session,
                batch,
                InventoryQuantityChange(
                    user_id=user_id,
                    quantity_delta=quantity_delta,
                    event_type=event_type,
                    idempotency_key=idempotency_key,
                    reason=reason,
                ),
            )
            await self.db_session.commit()
            await self.db_session.refresh(batch)
            return await self._to_batch_dto(batch)
        except IntegrityError as error:
            await self.db_session.rollback()
            existing = await self._find_idempotent_batch(
                user_id,
                idempotency_key,
                event_type,
                batch_id=batch_id,
            )
            if existing is not None:
                return await self._to_batch_dto(existing)
            raise InventoryConflictError("Inventory adjustment conflicted") from error
        except (HTTPException, SQLAlchemyError):
            await self.db_session.rollback()
            raise

    async def move_batch(
        self,
        user_id: UUID,
        batch_id: UUID,
        body: MoveInventoryBatchRequestDTO,
        idempotency_key: str,
    ) -> InventoryBatchDTO:
        """Move a batch once and refresh only non-authoritative estimates."""
        try:
            existing = await self._find_idempotent_batch(
                user_id,
                idempotency_key,
                InventoryLedgerEventType.MOVED,
                batch_id=batch_id,
            )
            if existing is not None:
                return await self._to_batch_dto(existing)
            batch = await self._find_batch(user_id, batch_id, lock=True)
            previous_storage_mode = batch.storage_mode
            if previous_storage_mode is body.storage_mode:
                return await self._to_batch_dto(batch)
            batch.storage_mode = body.storage_mode
            # An unknown expiry is not evidence for a storage-based recalculation.
            if batch.expiration_source is ExpirationSource.ESTIMATED:
                await self._recalculate_estimated_expiration(batch)
            self._add_zero_delta_audit(
                batch,
                user_id,
                InventoryLedgerEventType.MOVED,
                idempotency_key,
                f"{body.reason}; {previous_storage_mode.value} -> {body.storage_mode.value}",
            )
            await self.db_session.commit()
            return await self._to_batch_dto(batch)
        except IntegrityError as error:
            await self.db_session.rollback()
            existing = await self._find_idempotent_batch(
                user_id,
                idempotency_key,
                InventoryLedgerEventType.MOVED,
                batch_id=batch_id,
            )
            if existing is not None:
                return await self._to_batch_dto(existing)
            raise InventoryConflictError("Inventory move conflicted") from error
        except (HTTPException, SQLAlchemyError):
            await self.db_session.rollback()
            raise

    async def get_summary(self, user_id: UUID) -> InventorySummaryResponseDTO:
        """Aggregate compatible active quantities while preserving status counts."""
        try:
            result = await self.db_session.execute(
                select(InventoryBatchModel).where(
                    InventoryBatchModel.user_id == user_id,
                    InventoryBatchModel.status == InventoryBatchStatus.ACTIVE,
                    InventoryBatchModel.current_quantity > 0,
                )
            )
            batches = list(result.scalars().all())
            ingredients = await self._ingredients_by_id(batches)
            return InventorySummaryResponseDTO(
                items=self._summarize_batches(
                    batches,
                    ingredients,
                    warning_days=self.warning_days,
                )
            )
        except SQLAlchemyError:
            await self.db_session.rollback()
            raise

    async def list_ledger(
        self,
        user_id: UUID,
        query: InventoryLedgerQueryDTO,
    ) -> InventoryLedgerListResponseDTO:
        """Return immutable history for the authenticated owner only."""
        filters: list[ColumnElement[bool]] = [
            InventoryLedgerEntryModel.user_id == user_id
        ]
        if query.batch_id is not None:
            filters.append(
                InventoryLedgerEntryModel.inventory_batch_id == query.batch_id
            )
        if query.event_type is not None:
            filters.append(InventoryLedgerEntryModel.event_type == query.event_type)
        if query.created_from is not None:
            filters.append(InventoryLedgerEntryModel.created_at >= query.created_from)
        if query.created_to is not None:
            filters.append(InventoryLedgerEntryModel.created_at <= query.created_to)
        try:
            total = int(
                (
                    await self.db_session.execute(
                        select(count())
                        .select_from(InventoryLedgerEntryModel)
                        .where(*filters)
                    )
                ).scalar_one()
            )
            result = await self.db_session.execute(
                select(
                    InventoryLedgerEntryModel, InventoryBatchModel.master_ingredient_id,
                    func.coalesce(MasterIngredientModel.name, InventoryBatchModel.custom_name),
                    CookingSessionModel.recipe_id, RecipeModel.name,
                )
                .select_from(InventoryLedgerEntryModel)
                .outerjoin(InventoryBatchModel, and_(
                    InventoryBatchModel.id == InventoryLedgerEntryModel.inventory_batch_id,
                    InventoryBatchModel.user_id == user_id,
                ))
                .outerjoin(MasterIngredientModel, MasterIngredientModel.id == InventoryBatchModel.master_ingredient_id)
                .outerjoin(CookingSessionModel, and_(
                    CookingSessionModel.id == InventoryLedgerEntryModel.cooking_session_id,
                    CookingSessionModel.user_id == user_id,
                ))
                .outerjoin(RecipeModel, RecipeModel.id == CookingSessionModel.recipe_id)
                .where(*filters)
                .order_by(
                    InventoryLedgerEntryModel.created_at.desc(),
                    InventoryLedgerEntryModel.id.desc(),
                )
                .offset((query.page - 1) * query.per_page)
                .limit(query.per_page)
            )
            return InventoryLedgerListResponseDTO(
                items=[self._map_ledger(*row) for row in result],
                total=total,
                page=query.page,
                per_page=query.per_page,
            )
        except SQLAlchemyError:
            await self.db_session.rollback()
            raise

    async def _find_ingredient(
        self,
        ingredient_id: UUID | None,
    ) -> MasterIngredientModel | None:
        if ingredient_id is None:
            return None
        result = await self.db_session.execute(
            select(MasterIngredientModel).where(
                MasterIngredientModel.id == ingredient_id
            )
        )
        ingredient = result.scalar_one_or_none()
        if ingredient is None:
            raise InventoryIngredientNotFoundError()
        return ingredient

    async def _find_shelf_life_rules(
        self,
        ingredient: MasterIngredientModel | None,
        storage_mode: StorageMode,
    ) -> list[ShelfLifeRuleModel]:
        if ingredient is None:
            return []
        result = await self.db_session.execute(
            select(ShelfLifeRuleModel).where(
                ShelfLifeRuleModel.storage_mode == storage_mode,
                or_(
                    ShelfLifeRuleModel.master_ingredient_id == ingredient.id,
                    ShelfLifeRuleModel.category_id == ingredient.category_id,
                ),
            )
        )
        return list(result.scalars().all())

    async def _find_batch(
        self,
        user_id: UUID,
        batch_id: UUID,
        *,
        lock: bool,
    ) -> InventoryBatchModel:
        statement = select(InventoryBatchModel).where(
            InventoryBatchModel.id == batch_id,
            InventoryBatchModel.user_id == user_id,
        )
        if lock:
            statement = statement.with_for_update()
        result = await self.db_session.execute(statement)
        batch = result.scalar_one_or_none()
        if batch is None:
            raise InventoryBatchNotFoundError()
        return batch

    async def _find_idempotent_batch(
        self,
        user_id: UUID,
        idempotency_key: str,
        event_type: InventoryLedgerEventType,
        *,
        batch_id: UUID | None = None,
    ) -> InventoryBatchModel | None:
        statement = (
            select(InventoryBatchModel)
            .join(
                InventoryLedgerEntryModel,
                InventoryLedgerEntryModel.inventory_batch_id == InventoryBatchModel.id,
            )
            .where(
                InventoryLedgerEntryModel.user_id == user_id,
                InventoryLedgerEntryModel.idempotency_key == idempotency_key,
                InventoryLedgerEntryModel.event_type == event_type,
            )
        )
        if batch_id is not None:
            statement = statement.where(InventoryBatchModel.id == batch_id)
        result = await self.db_session.execute(statement)
        return result.scalar_one_or_none()

    async def _recalculate_estimated_expiration(
        self,
        batch: InventoryBatchModel,
    ) -> None:
        ingredient = await self._find_ingredient(batch.master_ingredient_id)
        rules = await self._find_shelf_life_rules(ingredient, batch.storage_mode)
        rule = (
            choose_shelf_life_rule(rules, master_ingredient_id=ingredient.id)
            if ingredient is not None
            else None
        )
        batch.expires_at, batch.expiration_source = resolve_expiration(
            manufacturer_expires_at=None,
            stored_at=batch.stored_at,
            purchased_at=batch.purchased_at,
            shelf_life_days=rule.default_days if rule is not None else None,
            now=datetime.now(_PRODUCT_TIMEZONE),
        )

    def _add_zero_delta_audit(
        self,
        batch: InventoryBatchModel,
        user_id: UUID,
        event_type: InventoryLedgerEventType,
        idempotency_key: str,
        reason: str,
    ) -> None:
        self.db_session.add(
            InventoryLedgerEntryModel(
                user_id=user_id,
                inventory_batch_id=batch.id,
                event_type=event_type,
                quantity_before=batch.current_quantity,
                quantity_delta=0.0,
                quantity_after=batch.current_quantity,
                unit=batch.unit,
                idempotency_key=idempotency_key,
                reason=reason,
            )
        )

    async def _to_batch_dto(self, batch: InventoryBatchModel) -> InventoryBatchDTO:
        ingredient_name: str | None = None
        if batch.master_ingredient_id is not None:
            ingredient = await self._find_ingredient(batch.master_ingredient_id)
            if ingredient is not None:
                ingredient_name = ingredient.name
        return self._map_batch(batch, ingredient_name)

    def _map_batch(
        self,
        batch: InventoryBatchModel,
        ingredient_name: str | None,
    ) -> InventoryBatchDTO:
        return InventoryBatchDTO(
            id=batch.id,
            master_ingredient_id=batch.master_ingredient_id,
            custom_name=batch.custom_name,
            ingredient_name=ingredient_name
            or batch.custom_name
            or "Unknown ingredient",
            batch_type=batch.batch_type,
            initial_quantity=batch.initial_quantity,
            current_quantity=batch.current_quantity,
            unit=batch.unit,
            storage_mode=batch.storage_mode,
            status=batch.status,
            purchased_at=batch.purchased_at,
            packaged_at=batch.packaged_at,
            stored_at=batch.stored_at,
            expires_at=batch.expires_at,
            freshcheck_spoiled_at=batch.freshcheck_spoiled_at,
            expiration_source=batch.expiration_source,
            freshness=calculate_freshness(
                batch.freshcheck_spoiled_at or batch.expires_at,
                datetime.now(_PRODUCT_TIMEZONE),
                warning_days=self.warning_days,
            ),
            unit_cost=batch.unit_cost,
            note=batch.note,
            media_url=batch.media_url,
            source=batch.source,
            source_cooking_session_id=batch.source_cooking_session_id,
            created_at=batch.created_at,
            updated_at=batch.updated_at,
            archived_at=batch.archived_at,
        )

    async def _ingredient_names(
        self,
        batches: Sequence[InventoryBatchModel],
    ) -> dict[UUID, str]:
        ingredients = await self._ingredients_by_id(batches)
        return {ingredient_id: item.name for ingredient_id, item in ingredients.items()}

    async def _ingredients_by_id(
        self,
        batches: Sequence[InventoryBatchModel],
    ) -> dict[UUID, MasterIngredientModel]:
        ingredient_ids = {
            batch.master_ingredient_id
            for batch in batches
            if batch.master_ingredient_id is not None
        }
        if not ingredient_ids:
            return {}
        result = await self.db_session.execute(
            select(MasterIngredientModel).where(
                MasterIngredientModel.id.in_(ingredient_ids)
            )
        )
        return {ingredient.id: ingredient for ingredient in result.scalars().all()}

    @staticmethod
    def _batch_filters(
        user_id: UUID,
        batch_status: InventoryBatchStatus | None,
        storage_mode: StorageMode | None,
        master_ingredient_id: UUID | None,
    ) -> list[ColumnElement[bool]]:
        filters: list[ColumnElement[bool]] = [InventoryBatchModel.user_id == user_id]
        if batch_status is not None:
            filters.append(InventoryBatchModel.status == batch_status)
        if storage_mode is not None:
            filters.append(InventoryBatchModel.storage_mode == storage_mode)
        if master_ingredient_id is not None:
            filters.append(
                InventoryBatchModel.master_ingredient_id == master_ingredient_id
            )
        return filters

    @staticmethod
    def _summarize_batches(
        batches: Sequence[InventoryBatchModel],
        ingredients: dict[UUID, MasterIngredientModel],
        *,
        warning_days: int,
    ) -> list[InventoryBatchSummaryDTO]:
        grouped: dict[tuple[str, MeasurementUnit], InventoryBatchSummaryDTO] = {}
        now = datetime.now(_PRODUCT_TIMEZONE)
        for batch in batches:
            ingredient = (
                ingredients.get(batch.master_ingredient_id)
                if batch.master_ingredient_id is not None
                else None
            )
            target_unit = InventoryService._summary_unit(batch, ingredient)
            identity = (
                str(batch.master_ingredient_id)
                if batch.master_ingredient_id is not None
                else (batch.custom_name or "").casefold()
            )
            key = (identity, target_unit)
            freshness = calculate_freshness(
                batch.freshcheck_spoiled_at or batch.expires_at,
                now,
                warning_days=warning_days,
            )
            quantity = convert_quantity(
                batch.current_quantity,
                batch.unit,
                target_unit,
            )
            current = grouped.get(key)
            if current is None:
                grouped[key] = InventoryBatchSummaryDTO(
                    master_ingredient_id=batch.master_ingredient_id,
                    custom_name=batch.custom_name,
                    ingredient_name=(
                        ingredient.name
                        if ingredient is not None
                        else batch.custom_name or "Unknown ingredient"
                    ),
                    quantity=quantity,
                    unit=target_unit,
                    batch_count=1,
                    expiring_soon_count=int(freshness is FreshnessState.EXPIRING_SOON),
                    expired_count=int(freshness is FreshnessState.EXPIRED),
                )
            else:
                current.quantity += quantity
                current.batch_count += 1
                current.expiring_soon_count += int(
                    freshness is FreshnessState.EXPIRING_SOON
                )
                current.expired_count += int(freshness is FreshnessState.EXPIRED)
        return sorted(
            grouped.values(),
            key=lambda item: (item.ingredient_name.casefold(), item.unit.value),
        )

    @staticmethod
    def _summary_unit(
        batch: InventoryBatchModel,
        ingredient: MasterIngredientModel | None,
    ) -> MeasurementUnit:
        if ingredient is not None and are_units_compatible(
            batch.unit, ingredient.canonical_unit
        ):
            return ingredient.canonical_unit
        if are_units_compatible(batch.unit, MeasurementUnit.GRAM):
            return MeasurementUnit.GRAM
        if are_units_compatible(batch.unit, MeasurementUnit.ML):
            return MeasurementUnit.ML
        return batch.unit

    @staticmethod
    def _map_ledger(entry: InventoryLedgerEntryModel, ingredient_id: UUID | None,
                    ingredient_name: str | None, recipe_id: UUID | None,
                    recipe_name: str | None) -> InventoryLedgerEntryDTO:
        # Bulk cart transfers write all lines in one PostgreSQL transaction.
        # CURRENT_TIMESTAMP is constant for that transaction, not for the cart's lifetime.
        shopping_session_id = None
        if entry.event_type == InventoryLedgerEventType.INITIAL_STOCK and entry.reason == "Shopping item purchase":
            cart = (entry.idempotency_key or "").rpartition(":")[0]
            shopping_session_id = f"{cart}:{entry.created_at.isoformat()}" if cart else str(entry.id)
        return InventoryLedgerEntryDTO(
            id=entry.id,
            inventory_batch_id=entry.inventory_batch_id,
            ingredient_id=ingredient_id,
            ingredient_name=ingredient_name,
            recipe_id=recipe_id,
            recipe_name=recipe_name,
            shopping_session_id=shopping_session_id,
            event_type=entry.event_type,
            quantity_before=entry.quantity_before,
            quantity_delta=entry.quantity_delta,
            quantity_after=entry.quantity_after,
            unit=entry.unit,
            cooking_session_id=entry.cooking_session_id,
            idempotency_key=entry.idempotency_key,
            reason=entry.reason,
            created_at=entry.created_at,
        )


def resolve_expiration(
    *,
    manufacturer_expires_at: datetime | None,
    stored_at: datetime | None,
    purchased_at: datetime | None,
    shelf_life_days: int | None,
    now: datetime,
) -> tuple[datetime | None, ExpirationSource]:
    """Apply manufacturer precedence and seeded-rule estimation."""
    if manufacturer_expires_at is not None:
        return manufacturer_expires_at, ExpirationSource.MANUFACTURER
    if shelf_life_days is None:
        return None, ExpirationSource.UNKNOWN
    base_at = stored_at or purchased_at or now
    return base_at + timedelta(days=shelf_life_days), ExpirationSource.ESTIMATED


def calculate_freshness(
    expires_at: datetime | None,
    now: datetime,
    *,
    warning_days: int,
) -> FreshnessState:
    """Classify one expiration instant using an inclusive warning window."""
    if expires_at is None:
        return FreshnessState.UNKNOWN
    if expires_at <= now:
        return FreshnessState.EXPIRED
    if expires_at <= now + timedelta(days=warning_days):
        return FreshnessState.EXPIRING_SOON
    return FreshnessState.SAFE


def choose_shelf_life_rule(
    rules: Sequence[ShelfLifeRuleModel],
    *,
    master_ingredient_id: UUID,
) -> ShelfLifeRuleModel | None:
    """Prefer an ingredient-specific rule over its category fallback."""
    ingredient_rule = next(
        (rule for rule in rules if rule.master_ingredient_id == master_ingredient_id),
        None,
    )
    return ingredient_rule or next(iter(rules), None)
