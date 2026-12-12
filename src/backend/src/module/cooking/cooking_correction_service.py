"""Correction of recorded cooking consumption without rewriting the audit trail."""

from math import fsum, isclose
from uuid import UUID

from fastapi import HTTPException
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError, SQLAlchemyError
from sqlalchemy.ext.asyncio import AsyncSession

from src.model.cooking_consumption_model import CookingConsumptionModel
from src.model.cooking_correction_model import CookingCorrectionModel
from src.model.cooking_session_model import CookingSessionModel
from src.model.enum_model import CookingSessionStatus, InventoryLedgerEventType
from src.model.inventory_batch_model import InventoryBatchModel
from src.module.cooking.cooking_dto import (
    CookingCorrectionRequestDTO,
    CookingCorrectionStateDTO,
)
from src.module.cooking.cooking_helper import (
    CookingCompletionConflictError,
    CookingSessionNotFoundError,
)
from src.module.inventory.inventory_service import (
    InventoryQuantityChange,
    apply_quantity_change,
)


class CookingCorrectionService:
    def __init__(self, db_session: AsyncSession) -> None:
        self.db = db_session

    async def _session(self, user_id: UUID, session_id: UUID, *, lock: bool) -> CookingSessionModel:
        statement = select(CookingSessionModel).where(
            CookingSessionModel.user_id == user_id, CookingSessionModel.id == session_id,
        )
        if lock:
            statement = statement.with_for_update()
        session = (await self.db.execute(statement)).scalar_one_or_none()
        if session is None:
            raise CookingSessionNotFoundError()
        if session.status != CookingSessionStatus.COMPLETED:
            raise CookingCompletionConflictError("Only completed sessions can be corrected")
        return session

    async def _state(self, user_id: UUID, session_id: UUID, batch_id: UUID, *, lock: bool) -> CookingCorrectionStateDTO:
        statement = select(InventoryBatchModel).where(
            InventoryBatchModel.user_id == user_id, InventoryBatchModel.id == batch_id,
        )
        if lock:
            statement = statement.with_for_update()
        batch = (await self.db.execute(statement)).scalar_one_or_none()
        if batch is None:
            raise CookingCompletionConflictError("Inventory batch is unavailable")
        lines = (await self.db.execute(select(CookingConsumptionModel).where(
            CookingConsumptionModel.cooking_session_id == session_id,
            CookingConsumptionModel.inventory_batch_id == batch_id,
        ))).scalars().all()
        if not lines or any(line.unit != batch.unit for line in lines):
            raise CookingCompletionConflictError("No compatible cooking consumption for this batch")
        corrections = (await self.db.execute(select(CookingCorrectionModel).where(
            CookingCorrectionModel.user_id == user_id,
            CookingCorrectionModel.cooking_session_id == session_id,
            CookingCorrectionModel.inventory_batch_id == batch_id,
        ))).scalars().all()
        original = fsum(line.quantity for line in lines)
        actual = original + fsum(c.corrected_quantity - c.expected_quantity for c in corrections)
        if actual < -1e-8:
            raise CookingCompletionConflictError("Cooking correction history is inconsistent")
        return CookingCorrectionStateDTO(original_quantity=original, corrected_quantity=max(0, actual),
                                         current_stock=batch.current_quantity, unit=batch.unit)

    async def get(self, user_id: UUID, session_id: UUID, batch_id: UUID) -> CookingCorrectionStateDTO:
        await self._session(user_id, session_id, lock=False)
        return await self._state(user_id, session_id, batch_id, lock=False)

    async def _find_receipt(self, user_id: UUID, key: str) -> CookingCorrectionModel | None:
        return (await self.db.execute(select(CookingCorrectionModel).where(
            CookingCorrectionModel.user_id == user_id, CookingCorrectionModel.idempotency_key == key,
        ))).scalar_one_or_none()

    @staticmethod
    def _verify_receipt(receipt: CookingCorrectionModel, session_id: UUID, batch_id: UUID,
                        request: CookingCorrectionRequestDTO) -> float:
        if (receipt.cooking_session_id != session_id or receipt.inventory_batch_id != batch_id
                or receipt.expected_quantity != request.expected_quantity
                or receipt.corrected_quantity != request.corrected_quantity):
            raise CookingCompletionConflictError("Idempotency key belongs to a different correction")
        return receipt.corrected_quantity

    async def correct(self, user_id: UUID, session_id: UUID, batch_id: UUID,
                      key: str, request: CookingCorrectionRequestDTO) -> float:
        try:
            receipt = await self._find_receipt(user_id, key)
            if receipt is not None:
                return self._verify_receipt(receipt, session_id, batch_id, request)
            await self._session(user_id, session_id, lock=True)
            receipt = await self._find_receipt(user_id, key)
            if receipt is not None:
                return self._verify_receipt(receipt, session_id, batch_id, request)
            state = await self._state(user_id, session_id, batch_id, lock=True)
            if not isclose(state.corrected_quantity, request.expected_quantity, rel_tol=0, abs_tol=1e-8):
                raise CookingCompletionConflictError("Cooking consumption changed; review it again")
            delta = state.corrected_quantity - request.corrected_quantity
            if abs(delta) <= 1e-9:
                raise CookingCompletionConflictError("The corrected quantity is unchanged")
            batch = (await self.db.execute(select(InventoryBatchModel).where(
                InventoryBatchModel.user_id == user_id, InventoryBatchModel.id == batch_id,
            ).with_for_update())).scalar_one()
            ledger = apply_quantity_change(self.db, batch, InventoryQuantityChange(
                user_id=user_id, quantity_delta=delta, event_type=InventoryLedgerEventType.CORRECTION,
                idempotency_key=key, reason="Cooking consumption correction", cooking_session_id=session_id,
            ))
            await self.db.flush()
            self.db.add(CookingCorrectionModel(user_id=user_id, cooking_session_id=session_id,
                inventory_batch_id=batch_id, inventory_ledger_entry_id=ledger.id,
                expected_quantity=request.expected_quantity, corrected_quantity=request.corrected_quantity,
                idempotency_key=key))
            await self.db.commit()
            return request.corrected_quantity
        except IntegrityError as error:
            await self.db.rollback()
            receipt = await self._find_receipt(user_id, key)
            if receipt is not None:
                return self._verify_receipt(receipt, session_id, batch_id, request)
            raise CookingCompletionConflictError("Cooking correction conflicted") from error
        except (SQLAlchemyError, HTTPException):
            await self.db.rollback()
            raise
