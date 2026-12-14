# pylint: disable=duplicate-code
"""Unit tests for atomic, idempotent cooking completion."""

from __future__ import annotations

from dataclasses import dataclass, field
from datetime import UTC, date, datetime, timedelta
from decimal import Decimal
from typing import Any, cast
from uuid import UUID

import pytest
from sqlalchemy.dialects import postgresql
from sqlalchemy.exc import IntegrityError, SQLAlchemyError
from sqlalchemy.ext.asyncio import AsyncSession

from src.model.base import generate_uuid7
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
    MealSlot,
    MeasurementUnit,
    StorageMode,
)
from src.model.history_model import IngredientUsageHistoryModel
from src.model.inventory_batch_model import InventoryBatchModel
from src.model.inventory_ledger_entry_model import InventoryLedgerEntryModel
from src.model.master_ingredient_model import MasterIngredientModel
from src.model.meal_plan_item_model import MealPlanItemModel
from src.model.meal_plan_model import MealPlanModel
from src.model.recipe_ingredient_model import RecipeIngredientModel
from src.model.recipe_model import RecipeModel
from src.model.waste_reduction_event_model import WasteReductionEventModel
from src.module.cooking.cooking_dto import (
    CompleteCookingSessionRequestDTO,
    CookingConsumptionInputDTO,
    CreateCookingSessionRequestDTO,
)
from src.module.cooking.cooking_helper import (
    CookingCompletionConflictError,
    InsufficientInventoryError,
    InvalidCookingConsumptionError,
)
from src.module.cooking.cooking_service import CookingService
from src.service.fefo_service import FEFOService

USER_ID = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5a031")
RECIPE_ID = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5a032")
SESSION_ID = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5a033")
RECIPE_INGREDIENT_ID = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5a034")
INGREDIENT_ID = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5a035")
CATEGORY_ID = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5a036")
BATCH_ID = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5a037")
MEAL_PLAN_ID = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5a039")
MEAL_PLAN_ITEM_ID = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5a040")


@dataclass
class FakeScalarResult:
    """Expose the scalar result shape used by session and recipe queries."""

    value: (
        CookingSessionModel
        | MealPlanItemModel
        | MealPlanModel
        | RecipeModel
        | dict[str, object]
        | None
    )

    def scalar_one_or_none(
        self,
    ) -> (
        CookingSessionModel
        | MealPlanItemModel
        | MealPlanModel
        | RecipeModel
        | dict[str, object]
        | None
    ):
        """Return the queued scalar result."""
        return self.value


@dataclass
class FakeIngredientResult:
    """Expose joined recipe-ingredient rows."""

    rows: list[tuple[RecipeIngredientModel, MasterIngredientModel]]

    def tuples(self) -> FakeIngredientResult:
        """Return the tuple result wrapper."""
        return self

    def all(self) -> list[tuple[RecipeIngredientModel, MasterIngredientModel]]:
        """Return all joined rows."""
        return self.rows


@dataclass
class FakeBatchResult:
    """Expose scalar batches and consumption rows."""

    rows: list[InventoryBatchModel] | list[CookingConsumptionModel]

    def scalars(self) -> FakeBatchResult:
        """Return the scalar result wrapper."""
        return self

    def all(self) -> list[InventoryBatchModel] | list[CookingConsumptionModel]:
        """Return all queued rows."""
        return self.rows


@dataclass
class FakeDatabaseSession:
    """Minimal transaction-aware AsyncSession substitute for completion tests."""

    results: list[FakeScalarResult | FakeIngredientResult | FakeBatchResult]
    added: list[object] = field(default_factory=list)
    commit_count: int = 0
    rollback_count: int = 0
    raise_integrity_error_on_commit: bool = False
    raise_event_write_error: bool = False
    statements: list[Any] = field(default_factory=list)

    async def execute(
        self,
        statement: Any,
    ) -> FakeScalarResult | FakeIngredientResult | FakeBatchResult:
        """Record the statement and return queued results in execution order."""
        self.statements.append(statement)
        return self.results.pop(0)

    def add(self, record: object) -> None:
        """Record a pending insert in the transaction."""
        if self.raise_event_write_error and isinstance(
            record,
            WasteReductionEventModel,
        ):
            raise SQLAlchemyError("waste event insert failed")
        if isinstance(record, CookingSessionModel):
            record.id = SESSION_ID
        self.added.append(record)

    async def commit(self) -> None:
        """Record a successful transaction commit."""
        if self.raise_integrity_error_on_commit:
            raise IntegrityError(
                "statement", {}, Exception("unique constraint violation")
            )
        self.commit_count += 1

    async def flush(self) -> None:
        """Assign IDs as a database flush would before evidence is staged."""
        for record in self.added:
            if isinstance(record, InventoryLedgerEntryModel) and record.id is None:
                record.id = generate_uuid7()

    async def rollback(self) -> None:
        """Record a failed transaction rollback."""
        self.rollback_count += 1


def build_recipe() -> RecipeModel:
    """Build a two-serving recipe requiring 500 ml of milk."""
    return RecipeModel(
        id=RECIPE_ID,
        name="Fresh milk smoothie",
        description="Completion test recipe.",
        instructions={"steps": ["Blend"]},
        default_servings=2.0,
        estimated_cooking_minutes=5,
        estimated_cost=18000.0,
        total_calories=122.0,
        total_protein_g=6.4,
        total_fat_g=6.6,
        total_carbs_g=9.6,
        total_sugar_g=9.6,
        other_nutrients={"calcium_mg": 226.0},
        tags={"values": ["quick"]},
    )


def build_session(
    status: CookingSessionStatus = CookingSessionStatus.PLANNED,
    idempotency_key: str | None = None,
    meal_plan_item_id: UUID | None = MEAL_PLAN_ITEM_ID,
    servings: float = 2.0,
) -> CookingSessionModel:
    """Build a planned or completed user-owned cooking session."""
    return CookingSessionModel(
        id=SESSION_ID,
        user_id=USER_ID,
        recipe_id=RECIPE_ID,
        meal_plan_item_id=meal_plan_item_id,
        servings=servings,
        status=status,
        consumption_mode=(
            CookingConsumptionMode.EXACT
            if status is CookingSessionStatus.COMPLETED
            else None
        ),
        nutrition_snapshot={"calories": 122.0},
        idempotency_key=idempotency_key,
        completed_at=(
            datetime.now(UTC) if status is CookingSessionStatus.COMPLETED else None
        ),
    )


def build_recipe_ingredient() -> tuple[RecipeIngredientModel, MasterIngredientModel]:
    """Build the recipe ingredient and matching master catalog ingredient."""
    recipe_ingredient = RecipeIngredientModel(
        id=RECIPE_INGREDIENT_ID,
        recipe_id=RECIPE_ID,
        master_ingredient_id=INGREDIENT_ID,
        required_quantity=500.0,
        unit=MeasurementUnit.ML,
        is_optional=False,
    )
    ingredient = MasterIngredientModel(
        id=INGREDIENT_ID,
        name="Fresh milk",
        description="Completion test ingredient.",
        category_id=CATEGORY_ID,
        canonical_unit=MeasurementUnit.ML,
        other_nutrients={},
        default_storage_mode=StorageMode.REFRIGERATED,
    )
    return recipe_ingredient, ingredient


@pytest.fixture(autouse=True)
def meal_plan_clock(monkeypatch):
    monkeypatch.setattr("src.module.meal_plans.meal_plan_time.meal_plan_now",
                        lambda: datetime(2026, 8, 31, 1, tzinfo=UTC))


def build_meal_plan_item(servings: float = 2.0) -> MealPlanItemModel:
    """Build an owned meal-plan item that selects the completion-test recipe."""
    return MealPlanItemModel(
        id=MEAL_PLAN_ITEM_ID,
        meal_plan_id=MEAL_PLAN_ID,
        recipe_id=RECIPE_ID,
        recommendation_run_id=None,
        planned_for=date(2026, 8, 31),
        meal_slot=MealSlot.LUNCH,
        servings=servings,
        status=MealPlanItemStatus.PLANNED,
    )


def build_meal_plan() -> MealPlanModel:
    """Build the plan locked before a meal-plan item or cooking session."""
    return MealPlanModel(
        id=MEAL_PLAN_ID,
        user_id=USER_ID,
        name="Completion plan",
        starts_on=date(2026, 8, 31),
        ends_on=date(2026, 9, 6),
    )


def build_batch(current_quantity: float = 1.0) -> InventoryBatchModel:
    """Build an eligible liter batch for the session's authenticated user."""
    now = datetime.now(UTC)
    return InventoryBatchModel(
        id=BATCH_ID,
        user_id=USER_ID,
        master_ingredient_id=INGREDIENT_ID,
        batch_type=InventoryBatchType.RAW_INGREDIENT,
        initial_quantity=1.0,
        current_quantity=current_quantity,
        unit=MeasurementUnit.LITER,
        storage_mode=StorageMode.REFRIGERATED,
        status=InventoryBatchStatus.ACTIVE,
        expires_at=now + timedelta(days=1),
        expiration_source=ExpirationSource.MANUFACTURER,
        source=InventorySource.MANUAL,
        created_at=now,
        updated_at=now,
    )


def build_completion_database(
    batch: InventoryBatchModel,
    meal_plan_item: MealPlanItemModel | None = None,
    cooking_session: CookingSessionModel | None = None,
) -> FakeDatabaseSession:
    """Queue lookups for a new completion transaction and its locks."""
    recipe_ingredient, ingredient = build_recipe_ingredient()
    meal_plan_item = meal_plan_item or build_meal_plan_item()
    cooking_session = cooking_session or build_session()
    return FakeDatabaseSession(
        results=[
            FakeScalarResult(None),
            FakeScalarResult(cooking_session),
            FakeScalarResult(build_meal_plan()),
            FakeScalarResult(meal_plan_item),
            FakeScalarResult(cooking_session),
            FakeScalarResult(None),
            FakeScalarResult({}),
            FakeScalarResult(build_recipe()),
            FakeIngredientResult([(recipe_ingredient, ingredient)]),
            FakeBatchResult([batch]),
            FakeBatchResult([batch]),
        ]
    )


@pytest.mark.anyio
async def test_complete_session_atomically_deducts_and_records_ledger() -> None:
    """An exact completion commits batch, consumption, and ledger changes together."""
    batch = build_batch()
    database = build_completion_database(batch)
    service = CookingService(cast(AsyncSession, database), FEFOService())

    response = await service.complete_session(
        USER_ID,
        SESSION_ID,
        "completion-test-key",
        CompleteCookingSessionRequestDTO(consumption_mode=CookingConsumptionMode.EXACT),
    )

    assert batch.current_quantity == 0.5
    assert batch.status is InventoryBatchStatus.ACTIVE
    assert response.session.status is CookingSessionStatus.COMPLETED
    assert response.consumptions[0].quantity == 0.5
    assert response.consumptions[0].unit is MeasurementUnit.LITER
    assert response.updated_batches[0].current_quantity == 0.5
    assert database.commit_count == 1
    assert database.rollback_count == 0
    assert len(database.added) == 4
    assert isinstance(database.added[0], CookingConsumptionModel)
    usage_history = database.added[1]
    assert isinstance(usage_history, IngredientUsageHistoryModel)
    assert usage_history.user_id == USER_ID
    assert usage_history.ingredient == {"name": "Fresh milk", "type": "ingredient"}
    assert usage_history.recipe == {"name": "Fresh milk smoothie", "type": "recipe"}
    assert usage_history.quantity == 0.5
    assert usage_history.unit is MeasurementUnit.LITER
    assert isinstance(database.added[2], InventoryLedgerEntryModel)
    ledger_entry = database.added[2]
    assert ledger_entry.event_type is InventoryLedgerEventType.COOKING_CONSUMPTION
    assert ledger_entry.quantity_before == 1.0
    assert ledger_entry.quantity_delta == -0.5
    assert ledger_entry.quantity_after == 0.5
    waste_event = database.added[3]
    assert isinstance(waste_event, WasteReductionEventModel)
    assert waste_event.is_eligible is False
    assert waste_event.exclusion_reason == "UNSUPPORTED_UNIT"


@pytest.mark.anyio
async def test_complete_session_marks_its_meal_plan_item_completed() -> None:
    """A committed completion advances the linked plan item with the stock write."""
    meal_plan_item = build_meal_plan_item()
    database = build_completion_database(build_batch(), meal_plan_item)
    service = CookingService(cast(AsyncSession, database), FEFOService())

    await service.complete_session(
        USER_ID,
        SESSION_ID,
        "complete-plan-item-key",
        CompleteCookingSessionRequestDTO(consumption_mode=CookingConsumptionMode.EXACT),
    )

    assert meal_plan_item.status is MealPlanItemStatus.COMPLETED


@pytest.mark.anyio
async def test_elapsed_meal_cannot_complete_or_deduct_stock():
    item = build_meal_plan_item()
    item.planned_for = date(2026, 8, 30)
    batch = build_batch()
    database = build_completion_database(batch, item)
    service = CookingService(cast(AsyncSession, database), FEFOService())
    with pytest.raises(CookingCompletionConflictError, match="already passed"):
        await service.complete_session(
            USER_ID, SESSION_ID, "elapsed-lunch",
            CompleteCookingSessionRequestDTO(consumption_mode=CookingConsumptionMode.EXACT),
        )
    assert item.status is MealPlanItemStatus.PLANNED
    assert batch.current_quantity == 1 and not database.added
    assert database.rollback_count == 1 and database.commit_count == 0


@pytest.mark.anyio
async def test_complete_session_rolls_back_when_staging_waste_evidence_fails() -> None:
    """Evidence failures prevent the transaction from committing a completion."""
    database = build_completion_database(build_batch())
    database.raise_event_write_error = True
    service = CookingService(cast(AsyncSession, database), FEFOService())

    with pytest.raises(SQLAlchemyError, match="waste event insert failed"):
        await service.complete_session(
            USER_ID,
            SESSION_ID,
            "waste-event-write-error",
            CompleteCookingSessionRequestDTO(
                consumption_mode=CookingConsumptionMode.EXACT,
            ),
        )

    assert database.commit_count == 0
    assert database.rollback_count == 1


@pytest.mark.anyio
async def test_complete_session_rejects_another_session_for_a_completed_item() -> None:
    """A second planned session cannot deduct stock after the item was completed."""
    meal_plan_item = build_meal_plan_item()
    meal_plan_item.status = MealPlanItemStatus.COMPLETED
    batch = build_batch()
    database = build_completion_database(batch, meal_plan_item)
    service = CookingService(cast(AsyncSession, database), FEFOService())

    with pytest.raises(CookingCompletionConflictError):
        await service.complete_session(
            USER_ID,
            SESSION_ID,
            "second-session-key",
            CompleteCookingSessionRequestDTO(
                consumption_mode=CookingConsumptionMode.EXACT
            ),
        )

    assert batch.current_quantity == 1.0
    assert database.commit_count == 0
    assert database.rollback_count == 1
    assert not database.added


@pytest.mark.anyio
async def test_complete_session_rejects_a_stale_recipe_or_servings_snapshot() -> None:
    """A session cannot consume inventory after its source item no longer matches."""
    cooking_session = build_session(servings=3.0)
    batch = build_batch()
    database = build_completion_database(batch, cooking_session=cooking_session)
    service = CookingService(cast(AsyncSession, database), FEFOService())

    with pytest.raises(CookingCompletionConflictError):
        await service.complete_session(
            USER_ID,
            SESSION_ID,
            "stale-session-key",
            CompleteCookingSessionRequestDTO(
                consumption_mode=CookingConsumptionMode.EXACT
            ),
        )

    assert batch.current_quantity == 1.0
    assert database.commit_count == 0
    assert database.rollback_count == 1
    assert not database.added


@pytest.mark.anyio
async def test_create_session_derives_recipe_from_an_owned_meal_plan_item() -> None:
    """Session creation persists the recipe linked by the supplied plan item."""
    recipe_ingredient, ingredient = build_recipe_ingredient()
    database = FakeDatabaseSession(
        results=[
            FakeScalarResult(build_meal_plan()),
            FakeScalarResult(build_meal_plan_item(servings=4.0)),
            FakeScalarResult(None),
            FakeScalarResult({}),
            FakeScalarResult(build_recipe()),
            FakeIngredientResult([(recipe_ingredient, ingredient)]),
            FakeBatchResult([build_batch()]),
        ]
    )
    service = CookingService(cast(AsyncSession, database), FEFOService())

    response = await service.create_session(
        USER_ID,
        CreateCookingSessionRequestDTO(
            meal_plan_item_id=MEAL_PLAN_ITEM_ID,
        ),
    )

    assert response.id == SESSION_ID
    assert response.recipe_id == RECIPE_ID
    assert response.meal_plan_item_id == MEAL_PLAN_ITEM_ID
    assert response.servings == 4.0
    assert response.status is CookingSessionStatus.PLANNED
    assert database.commit_count == 1
    assert database.rollback_count == 0
    assert isinstance(database.added[0], CookingSessionModel)
    assert database.added[0].servings == 4.0


@pytest.mark.anyio
async def test_create_session_supports_decimal_backed_recipe_values() -> None:
    """Keep the meal-plan-only contract compatible with Numeric recipe fields."""
    recipe_ingredient, ingredient = build_recipe_ingredient()
    recipe = build_recipe()
    recipe.default_servings = Decimal("2.00")
    recipe.total_calories = Decimal("122.000")
    recipe_ingredient.required_quantity = Decimal("500.000")
    database = FakeDatabaseSession(
        results=[
            FakeScalarResult(build_meal_plan()),
            FakeScalarResult(build_meal_plan_item(servings=4.0)),
            FakeScalarResult(None),
            FakeScalarResult({}),
            FakeScalarResult(recipe),
            FakeIngredientResult([(recipe_ingredient, ingredient)]),
            FakeBatchResult([build_batch()]),
        ],
    )
    service = CookingService(cast(AsyncSession, database), FEFOService())

    response = await service.create_session(
        USER_ID,
        CreateCookingSessionRequestDTO(meal_plan_item_id=MEAL_PLAN_ITEM_ID),
    )

    assert response.meal_plan_item_id == MEAL_PLAN_ITEM_ID
    assert response.servings == 4.0
    created_session = cast(CookingSessionModel, database.added[0])
    assert created_session.nutrition_snapshot["calories"] is None


@pytest.mark.anyio
async def test_create_session_allows_missing_inventory_without_deduction() -> None:
    """A planned session may be completed later with explicit actual use."""
    recipe_ingredient, ingredient = build_recipe_ingredient()
    database = FakeDatabaseSession(
        results=[
            FakeScalarResult(build_meal_plan()),
            FakeScalarResult(build_meal_plan_item()),
            FakeScalarResult(None),
            FakeScalarResult({}),
            FakeScalarResult(build_recipe()),
            FakeIngredientResult([(recipe_ingredient, ingredient)]),
            FakeBatchResult([]),
        ]
    )
    service = CookingService(cast(AsyncSession, database), FEFOService())

    response = await service.create_session(
        USER_ID,
        CreateCookingSessionRequestDTO(meal_plan_item_id=MEAL_PLAN_ITEM_ID),
    )
    assert response.status is CookingSessionStatus.PLANNED
    assert database.commit_count == 1
    assert not any(isinstance(row, InventoryLedgerEntryModel) for row in database.added)


@pytest.mark.anyio
async def test_complete_session_rejects_insufficient_stock_without_writes() -> None:
    """Stock revalidation fails before any mutable record is created or committed."""
    database = build_completion_database(build_batch(current_quantity=0.25))
    service = CookingService(cast(AsyncSession, database), FEFOService())

    with pytest.raises(InsufficientInventoryError):
        await service.complete_session(
            USER_ID,
            SESSION_ID,
            "insufficient-stock-key",
            CompleteCookingSessionRequestDTO(
                consumption_mode=CookingConsumptionMode.EXACT
            ),
        )

    assert database.commit_count == 0
    assert database.rollback_count == 1
    assert not database.added


@pytest.mark.anyio
async def test_complete_session_returns_saved_result_for_an_idempotency_retry() -> None:
    """A retry returns saved records without a second deduction or commit."""
    session = build_session(
        status=CookingSessionStatus.COMPLETED,
        idempotency_key="retry-key",
    )
    consumption = CookingConsumptionModel(
        id=UUID("018f0f90-26e6-7ce7-8f61-8769f9e5a038"),
        cooking_session_id=SESSION_ID,
        recipe_ingredient_id=RECIPE_INGREDIENT_ID,
        inventory_batch_id=BATCH_ID,
        quantity=0.5,
        unit=MeasurementUnit.LITER,
    )
    database = FakeDatabaseSession(
        results=[
            FakeScalarResult(session),
            FakeBatchResult([consumption]),
            FakeBatchResult([build_batch(current_quantity=0.5)]),
        ]
    )
    service = CookingService(cast(AsyncSession, database), FEFOService())

    response = await service.complete_session(
        USER_ID,
        SESSION_ID,
        "retry-key",
        CompleteCookingSessionRequestDTO(consumption_mode=CookingConsumptionMode.EXACT),
    )

    assert response.session.id == SESSION_ID
    assert response.consumptions[0].inventory_batch_id == BATCH_ID
    assert response.updated_batches[0].current_quantity == 0.5
    assert database.commit_count == 0
    assert database.rollback_count == 0
    assert not database.added


@pytest.mark.anyio
async def test_completion_retry_rejects_a_key_used_for_another_session() -> None:
    session = build_session(status=CookingSessionStatus.COMPLETED, idempotency_key="retry-key")
    database = FakeDatabaseSession(results=[FakeScalarResult(session)])
    service = CookingService(cast(AsyncSession, database), FEFOService())

    with pytest.raises(CookingCompletionConflictError):
        await service.complete_session(
            USER_ID, UUID("018f0f90-26e6-7ce7-8f61-8769f9e5a099"), "retry-key",
            CompleteCookingSessionRequestDTO(consumption_mode=CookingConsumptionMode.EXACT),
        )
    assert database.commit_count == 0


@pytest.mark.anyio
async def test_completion_retry_rejects_a_changed_payload() -> None:
    session = build_session(status=CookingSessionStatus.COMPLETED, idempotency_key="retry-key")
    session.consumption_mode = CookingConsumptionMode.CUSTOM
    original = CompleteCookingSessionRequestDTO(
        consumption_mode=CookingConsumptionMode.CUSTOM, consumptions=[],
    )
    session.completion_receipt = {"_request": original.model_dump(mode="json")}
    changed = CompleteCookingSessionRequestDTO(
        consumption_mode=CookingConsumptionMode.CUSTOM,
        consumptions=[{"recipe_ingredient_id": RECIPE_INGREDIENT_ID,
                       "inventory_batch_id": BATCH_ID, "quantity": 0.5}],
    )
    database = FakeDatabaseSession(results=[FakeScalarResult(session)])
    service = CookingService(cast(AsyncSession, database), FEFOService())

    with pytest.raises(CookingCompletionConflictError):
        await service.complete_session(USER_ID, SESSION_ID, "retry-key", changed)
    assert database.commit_count == 0


@pytest.mark.anyio
async def test_completion_retry_replays_matching_request_without_deducting() -> None:
    from src.module.cooking.cooking_dto import CookingCompletionResponseDTO

    session = build_session(status=CookingSessionStatus.COMPLETED, idempotency_key="retry-key")
    request = CompleteCookingSessionRequestDTO(consumption_mode=CookingConsumptionMode.EXACT)
    database = FakeDatabaseSession(results=[FakeScalarResult(session)])
    service = CookingService(cast(AsyncSession, database), FEFOService())
    receipt = CookingCompletionResponseDTO(
        session=service.helper.to_session_dto(session), consumptions=[], updated_batches=[],
    )
    session.completion_receipt = {
        **receipt.model_dump(mode="json"), "_request": request.model_dump(mode="json"),
    }

    assert await service.complete_session(USER_ID, SESSION_ID, "retry-key", request) == receipt
    assert database.commit_count == 0
    assert not database.added


@pytest.mark.anyio
async def test_complete_session_maps_integrity_error_to_conflict() -> None:
    """A database integrity error during commit maps to a domain conflict error."""
    database = build_completion_database(build_batch())
    database.raise_integrity_error_on_commit = True
    service = CookingService(cast(AsyncSession, database), FEFOService())

    with pytest.raises(CookingCompletionConflictError) as error:
        await service.complete_session(
            USER_ID,
            SESSION_ID,
            "conflict-key",
            CompleteCookingSessionRequestDTO(
                consumption_mode=CookingConsumptionMode.EXACT
            ),
        )

    assert error.value.status_code == 409
    assert error.value.detail == "Cooking completion was already submitted"
    assert database.rollback_count == 1


@pytest.mark.anyio
async def test_repeated_ingredient_uses_each_batch_only_once() -> None:
    first, ingredient = build_recipe_ingredient()
    second, _ = build_recipe_ingredient()
    second.id = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5a041")
    second.required_quantity = 250.0
    early = build_batch(current_quantity=0.5)
    later = build_batch(current_quantity=0.25)
    later.id = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5a042")
    later.expires_at = early.expires_at + timedelta(days=1)
    database = build_completion_database(early)
    database.results[-3] = FakeIngredientResult(
        [(first, ingredient), (second, ingredient)]
    )
    database.results[-2] = FakeBatchResult([early, later])
    database.results[-1] = FakeBatchResult([early, later])
    service = CookingService(cast(AsyncSession, database), FEFOService())

    preview = service.helper.build_preview(
        build_recipe(), [(first, ingredient), (second, ingredient)], [early, later], 2.0
    )
    assert not preview.missing_ingredients
    assert [(d.batch_id, d.quantity) for d in preview.proposed_deductions] == [
        (early.id, 0.5),
        (later.id, 0.25),
    ]
    response = await service.complete_session(
        USER_ID,
        SESSION_ID,
        "repeated-ingredient",
        CompleteCookingSessionRequestDTO(consumption_mode=CookingConsumptionMode.EXACT),
    )
    assert [(c.inventory_batch_id, c.quantity) for c in response.consumptions] == [
        (early.id, 0.5),
        (later.id, 0.25),
    ]
    assert early.current_quantity == 0
    assert later.current_quantity == 0


@pytest.mark.anyio
@pytest.mark.parametrize(
    "mode", [CookingConsumptionMode.CUSTOM, CookingConsumptionMode.USE_ALL_MATCHED]
)
async def test_excluded_ingredient_cannot_be_explicitly_consumed(mode) -> None:
    batch = build_batch()
    database = build_completion_database(batch)
    ingredient_result = cast(FakeIngredientResult, database.results[-3])
    ingredient_result.rows[0][0].ai_attributes = {"nutrition_scope": "excluded"}
    valid_line, valid_ingredient = build_recipe_ingredient()
    valid_line.id = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5a043")
    ingredient_result.rows.append((valid_line, valid_ingredient))
    service = CookingService(cast(AsyncSession, database), FEFOService())
    request = CompleteCookingSessionRequestDTO(
        consumption_mode=mode,
        consumptions=[
            CookingConsumptionInputDTO(
                recipe_ingredient_id=RECIPE_INGREDIENT_ID,
                inventory_batch_id=BATCH_ID,
                quantity=0.1 if mode is CookingConsumptionMode.CUSTOM else None,
            )
        ],
    )
    with pytest.raises(InvalidCookingConsumptionError):
        await service.complete_session(USER_ID, SESSION_ID, "excluded-line", request)
    assert batch.current_quantity == 1.0
    assert database.commit_count == 0


@pytest.mark.anyio
async def test_complete_rejects_small_required_shortfall() -> None:
    batch = build_batch(current_quantity=0.499)
    database = build_completion_database(batch)
    service = CookingService(cast(AsyncSession, database), FEFOService())
    with pytest.raises(InsufficientInventoryError):
        await service.complete_session(
            USER_ID,
            SESSION_ID,
            "small-shortfall",
            CompleteCookingSessionRequestDTO(
                consumption_mode=CookingConsumptionMode.EXACT
            ),
        )
    assert batch.current_quantity == 0.499
    assert database.commit_count == 0
    assert not database.added


@pytest.mark.anyio
@pytest.mark.parametrize("quantity", [0.1, 0.3])
async def test_custom_completion_uses_actual_quantity_with_incomplete_stock(quantity) -> None:
    batch = build_batch(current_quantity=0.25)
    database = build_completion_database(batch)
    service = CookingService(cast(AsyncSession, database), FEFOService())
    request = CompleteCookingSessionRequestDTO(
        consumption_mode=CookingConsumptionMode.CUSTOM,
        consumptions=[
            CookingConsumptionInputDTO(
                recipe_ingredient_id=RECIPE_INGREDIENT_ID,
                inventory_batch_id=BATCH_ID,
                quantity=quantity,
            )
        ],
    )
    if quantity > 0.25:
        with pytest.raises(InsufficientInventoryError):
            await service.complete_session(USER_ID, SESSION_ID, "custom-shortfall", request)
        assert batch.current_quantity == 0.25
        assert database.commit_count == 0
        assert not database.added
    else:
        result = await service.complete_session(USER_ID, SESSION_ID, "custom-shortfall", request)
        assert batch.current_quantity == pytest.approx(0.15)
        assert result.consumptions[0].quantity == 0.1
        assert database.commit_count == 1


@pytest.mark.anyio
async def test_custom_empty_selection_records_cooking_without_inventory_deduction() -> None:
    batch = build_batch(current_quantity=0.25)
    database = build_completion_database(batch)
    service = CookingService(cast(AsyncSession, database), FEFOService())
    result = await service.complete_session(
        USER_ID, SESSION_ID, "custom-untracked",
        CompleteCookingSessionRequestDTO(
            consumption_mode=CookingConsumptionMode.CUSTOM, consumptions=[],
        ),
    )
    assert result.session.status is CookingSessionStatus.COMPLETED
    assert result.consumptions == []
    assert result.updated_batches == []
    assert batch.current_quantity == 0.25
    assert not any(isinstance(row, InventoryLedgerEntryModel) for row in database.added)


@pytest.mark.anyio
@pytest.mark.parametrize("quantity", [None, 0, -1])
async def test_create_rejects_indeterminate_recipe_without_writes(quantity) -> None:
    line, ingredient = build_recipe_ingredient()
    line.required_quantity = quantity
    batch = build_batch()
    database = FakeDatabaseSession(
        results=[
            FakeScalarResult(build_meal_plan()),
            FakeScalarResult(build_meal_plan_item()),
            FakeScalarResult(None),
            FakeScalarResult({}),
            FakeScalarResult(build_recipe()),
            FakeIngredientResult([(line, ingredient)]),
            FakeBatchResult([batch]),
        ]
    )
    service = CookingService(cast(AsyncSession, database), FEFOService())
    with pytest.raises(InsufficientInventoryError):
        await service.create_session(
            USER_ID, CreateCookingSessionRequestDTO(meal_plan_item_id=MEAL_PLAN_ITEM_ID)
        )
    assert batch.current_quantity == 1
    assert database.commit_count == 0
    assert not database.added


@pytest.mark.anyio
@pytest.mark.parametrize("quantity", [None, 0])
@pytest.mark.parametrize(
    "mode", [CookingConsumptionMode.EXACT, CookingConsumptionMode.HALF]
)
async def test_existing_session_rejects_indeterminate_recipe_without_writes(
    quantity, mode
) -> None:
    batch = build_batch()
    session = build_session()
    database = build_completion_database(batch, cooking_session=session)
    ingredient_result = cast(FakeIngredientResult, database.results[-3])
    ingredient_result.rows[0][0].required_quantity = quantity
    service = CookingService(cast(AsyncSession, database), FEFOService())
    with pytest.raises(InsufficientInventoryError):
        await service.complete_session(
            USER_ID,
            SESSION_ID,
            "invalid-recipe",
            CompleteCookingSessionRequestDTO(consumption_mode=mode),
        )
    assert batch.current_quantity == 1
    assert session.idempotency_key is None
    assert database.commit_count == 0
    assert not database.added


@pytest.mark.anyio
async def test_empty_recipe_rejects_creation_and_existing_completion() -> None:
    database = FakeDatabaseSession(
        results=[
            FakeScalarResult(build_meal_plan()),
            FakeScalarResult(build_meal_plan_item()),
            FakeScalarResult(None),
            FakeScalarResult({}),
            FakeScalarResult(build_recipe()),
            FakeIngredientResult([]),
        ]
    )
    service = CookingService(cast(AsyncSession, database), FEFOService())
    with pytest.raises(InsufficientInventoryError):
        await service.create_session(
            USER_ID, CreateCookingSessionRequestDTO(meal_plan_item_id=MEAL_PLAN_ITEM_ID)
        )
    assert database.commit_count == 0
    assert not database.added

    batch = build_batch()
    session = build_session()
    database = build_completion_database(batch, cooking_session=session)
    database.results[-3] = FakeIngredientResult([])
    service = CookingService(cast(AsyncSession, database), FEFOService())
    with pytest.raises(InsufficientInventoryError):
        await service.complete_session(
            USER_ID,
            SESSION_ID,
            "empty-recipe",
            CompleteCookingSessionRequestDTO(
                consumption_mode=CookingConsumptionMode.EXACT
            ),
        )
    assert batch.current_quantity == 1
    assert session.idempotency_key is None
    assert database.commit_count == 0
    assert not database.added


@pytest.mark.anyio
async def test_half_completion_accepts_stock_for_half_portion() -> None:
    batch = build_batch(current_quantity=0.25)
    database = build_completion_database(batch)
    service = CookingService(cast(AsyncSession, database), FEFOService())
    response = await service.complete_session(
        USER_ID,
        SESSION_ID,
        "half-portion",
        CompleteCookingSessionRequestDTO(consumption_mode=CookingConsumptionMode.HALF),
    )
    assert response.session.status is CookingSessionStatus.COMPLETED
    assert batch.current_quantity == 0
    assert database.commit_count == 1


@pytest.mark.anyio
async def test_create_session_returns_existing_planned_session() -> None:
    """A retried create returns the item's planned session instead of a duplicate."""
    existing = build_session()
    database = FakeDatabaseSession(
        results=[
            FakeScalarResult(build_meal_plan()),
            FakeScalarResult(build_meal_plan_item()),
            FakeScalarResult(existing),
        ]
    )
    service = CookingService(cast(AsyncSession, database), FEFOService())

    response = await service.create_session(
        USER_ID, CreateCookingSessionRequestDTO(meal_plan_item_id=MEAL_PLAN_ITEM_ID)
    )

    assert response.id == existing.id
    assert response.status is CookingSessionStatus.PLANNED
    assert not database.added
    assert database.commit_count == 0
    assert database.rollback_count == 1
    lookup = str(database.statements[2].compile())
    assert "cooking_sessions.meal_plan_item_id" in lookup
    assert "cooking_sessions.status" in lookup
    assert "LIMIT" in lookup


@pytest.mark.anyio
async def test_create_session_serializes_before_rollback_expires_orm() -> None:
    """A repeat create must not read expired ORM fields outside async IO."""
    existing = build_session()
    # Instrument rollback like AsyncSession.rollback: expiring every mapped field.
    class ExpiringDatabase(FakeDatabaseSession):
        async def rollback(self) -> None:
            from sqlalchemy import inspect

            inspect(existing)._expire_attributes(inspect(existing).dict, ["id", "status"])
            await super().rollback()

    database = ExpiringDatabase(results=[
        FakeScalarResult(build_meal_plan()),
        FakeScalarResult(build_meal_plan_item()),
        FakeScalarResult(existing),
    ])
    service = CookingService(cast(AsyncSession, database), FEFOService())
    response = await service.create_session(
        USER_ID, CreateCookingSessionRequestDTO(meal_plan_item_id=MEAL_PLAN_ITEM_ID)
    )
    assert response.id == SESSION_ID
    assert response.status is CookingSessionStatus.PLANNED
    assert database.rollback_count == 1


def build_unrelated_batch() -> InventoryBatchModel:
    """Build an active batch of an ingredient the recipe does not use."""
    unrelated = build_batch()
    unrelated.id = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5a050")
    unrelated.master_ingredient_id = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5a051")
    return unrelated


def _locked_batch_statements(database: FakeDatabaseSession) -> list[Any]:
    return [
        statement
        for statement in database.statements
        if "FOR UPDATE OF inventory_batches"
        in str(statement.compile(dialect=postgresql.dialect()))
    ]


@pytest.mark.anyio
async def test_complete_session_locks_only_matching_batches() -> None:
    """Completion locks the recipe's batches, not the user's whole pantry."""
    batch = build_batch()
    unrelated = build_unrelated_batch()
    database = build_completion_database(batch)
    database.results[-2] = FakeBatchResult([batch, unrelated])
    service = CookingService(cast(AsyncSession, database), FEFOService())

    await service.complete_session(
        USER_ID,
        SESSION_ID,
        "lock-matching",
        CompleteCookingSessionRequestDTO(consumption_mode=CookingConsumptionMode.EXACT),
    )

    [lock] = _locked_batch_statements(database)
    compiled = lock.compile(dialect=postgresql.dialect())
    bound = [
        value
        for param in compiled.params.values()
        for value in (param if isinstance(param, (list, tuple)) else [param])
    ]
    assert batch.id in bound
    assert unrelated.id not in bound
    assert "ORDER BY inventory_batches.id" in str(compiled)
    assert lock.get_execution_options().get("populate_existing") is True
    assert database.commit_count == 1


@pytest.mark.anyio
async def test_complete_session_without_matching_batches_takes_no_batch_lock() -> None:
    """Nothing is locked when no active batch can satisfy the recipe."""
    database = build_completion_database(build_batch())
    database.results[-2] = FakeBatchResult([build_unrelated_batch()])
    service = CookingService(cast(AsyncSession, database), FEFOService())

    with pytest.raises(InsufficientInventoryError):
        await service.complete_session(
            USER_ID,
            SESSION_ID,
            "no-match",
            CompleteCookingSessionRequestDTO(
                consumption_mode=CookingConsumptionMode.EXACT
            ),
        )

    assert _locked_batch_statements(database) == []
    assert database.commit_count == 0


@pytest.mark.anyio
async def test_retry_replays_persisted_receipt_without_reading_later_inventory():
    from src.module.cooking.cooking_dto import CookingCompletionResponseDTO
    session = build_session()
    session.status = CookingSessionStatus.COMPLETED
    database = FakeDatabaseSession(results=[])
    service = CookingService(cast(AsyncSession, database), FEFOService())
    response = CookingCompletionResponseDTO(session=service.helper.to_session_dto(session),
        consumptions=[], updated_batches=[])
    session.completion_receipt = response.model_dump(mode="json")
    replay = await service._existing_completion_response(session)
    assert replay == response
    assert database.commit_count == 0
