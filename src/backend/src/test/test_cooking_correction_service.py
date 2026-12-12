"""Correction mutations preserve the original consumption and are idempotent."""
from typing import cast

import pytest
from sqlalchemy.ext.asyncio import AsyncSession

from src.model.base import generate_uuid7
from src.model.cooking_consumption_model import CookingConsumptionModel
from src.model.cooking_correction_model import CookingCorrectionModel
from src.model.cooking_session_model import CookingSessionModel
from src.model.enum_model import CookingSessionStatus, InventoryLedgerEventType
from src.model.inventory_batch_model import InventoryBatchModel
from src.model.inventory_ledger_entry_model import InventoryLedgerEntryModel
from src.module.cooking.cooking_correction_service import CookingCorrectionService
from src.module.cooking.cooking_dto import CookingCorrectionRequestDTO
from src.module.cooking.cooking_helper import (
    CookingCompletionConflictError,
    CookingSessionNotFoundError,
)
from src.module.inventory.inventory_service import InventoryConflictError
from src.test.test_cooking_completion_service import (
    BATCH_ID,
    RECIPE_INGREDIENT_ID,
    SESSION_ID,
    USER_ID,
    build_batch,
    build_session,
)


class Result:
    def __init__(self, values):
        self.values = values
    def scalar_one_or_none(self):
        return self.values[0] if self.values else None
    def scalar_one(self):
        assert len(self.values) == 1
        return self.values[0]
    def scalars(self):
        return self
    def all(self):
        return self.values


class Database:
    def __init__(self):
        self.session = build_session(status=CookingSessionStatus.COMPLETED)
        self.batch = build_batch(current_quantity=1)
        self.consumption = CookingConsumptionModel(cooking_session_id=SESSION_ID,
            recipe_ingredient_id=RECIPE_INGREDIENT_ID, inventory_batch_id=BATCH_ID,
            quantity=0.5, unit=self.batch.unit)
        self.corrections = []
        self.ledger = []
        self.added = []
        self.commits = 0
        self.rollbacks = 0

    async def execute(self, statement):
        model = statement.column_descriptions[0]['entity']
        values = statement.compile().params.values()
        if model is CookingSessionModel:
            return Result([self.session] if USER_ID in values and SESSION_ID in values else [])
        if model is InventoryBatchModel:
            return Result([self.batch] if USER_ID in values and BATCH_ID in values else [])
        if model is CookingConsumptionModel:
            return Result([self.consumption])
        if model is CookingCorrectionModel:
            keys = list(statement.compile().params.values())
            return Result([c for c in self.corrections if c.idempotency_key in keys] if any(isinstance(v, str) for v in keys)
                          else self.corrections)
        raise AssertionError(model)

    def add(self, item):
        self.added.append(item)

    async def flush(self):
        for item in self.added:
            if isinstance(item, InventoryLedgerEntryModel) and item.id is None:
                item.id = generate_uuid7()

    async def commit(self):
        self.commits += 1
        self.corrections.extend(item for item in self.added if isinstance(item, CookingCorrectionModel))
        self.ledger.extend(item for item in self.added if isinstance(item, InventoryLedgerEntryModel))
        self.added.clear()

    async def rollback(self):
        self.rollbacks += 1


@pytest.mark.anyio
async def test_correct_retry_and_correct_again_preserve_original():
    db = Database()
    service = CookingCorrectionService(cast(AsyncSession, db))
    first = CookingCorrectionRequestDTO(expected_quantity=0.5, corrected_quantity=0.2)
    assert await service.correct(USER_ID, SESSION_ID, BATCH_ID, 'first', first) == 0.2
    assert db.batch.current_quantity == pytest.approx(1.3)
    assert db.consumption.quantity == 0.5
    assert len(db.ledger) == 1 and db.ledger[0].event_type == InventoryLedgerEventType.CORRECTION
    assert db.ledger[0].cooking_session_id == SESSION_ID
    assert await service.correct(USER_ID, SESSION_ID, BATCH_ID, 'first', first) == 0.2
    assert db.commits == 1 and len(db.ledger) == 1
    second = CookingCorrectionRequestDTO(expected_quantity=0.2, corrected_quantity=0.6)
    await service.correct(USER_ID, SESSION_ID, BATCH_ID, 'second', second)
    assert db.batch.current_quantity == pytest.approx(0.9)
    assert (await service.get(USER_ID, SESSION_ID, BATCH_ID)).corrected_quantity == pytest.approx(0.6)


@pytest.mark.anyio
async def test_stale_or_reused_key_does_not_change_stock():
    db = Database()
    service = CookingCorrectionService(cast(AsyncSession, db))
    first = CookingCorrectionRequestDTO(expected_quantity=0.5, corrected_quantity=0.2)
    await service.correct(USER_ID, SESSION_ID, BATCH_ID, 'first', first)
    with pytest.raises(CookingCompletionConflictError):
        await service.correct(USER_ID, SESSION_ID, BATCH_ID, 'second', first)
    with pytest.raises(CookingCompletionConflictError):
        await service.correct(USER_ID, SESSION_ID, BATCH_ID, 'first',
            CookingCorrectionRequestDTO(expected_quantity=0.5, corrected_quantity=0.1))
    assert db.commits == 1 and db.batch.current_quantity == pytest.approx(1.3)


@pytest.mark.anyio
async def test_cannot_consume_more_than_remaining_stock():
    db = Database()
    service = CookingCorrectionService(cast(AsyncSession, db))
    with pytest.raises(InventoryConflictError):
        await service.correct(USER_ID, SESSION_ID, BATCH_ID, 'excess',
            CookingCorrectionRequestDTO(expected_quantity=0.5, corrected_quantity=2.0))
    assert db.commits == 0 and db.batch.current_quantity == 1


@pytest.mark.anyio
async def test_correct_to_zero_restores_the_full_deduction():
    db = Database()
    service = CookingCorrectionService(cast(AsyncSession, db))
    await service.correct(USER_ID, SESSION_ID, BATCH_ID, "restore",
        CookingCorrectionRequestDTO(expected_quantity=0.5, corrected_quantity=0))
    assert db.batch.current_quantity == pytest.approx(1.5)
    assert db.ledger[0].quantity_delta == pytest.approx(0.5)
    assert (await service.get(USER_ID, SESSION_ID, BATCH_ID)).corrected_quantity == 0


@pytest.mark.anyio
async def test_other_user_cannot_correct_the_session():
    db = Database()
    service = CookingCorrectionService(cast(AsyncSession, db))
    with pytest.raises(CookingSessionNotFoundError):
        await service.correct(generate_uuid7(), SESSION_ID, BATCH_ID, "foreign",
            CookingCorrectionRequestDTO(expected_quantity=0.5, corrected_quantity=0))
    assert db.commits == 0 and db.batch.current_quantity == 1
