"""Regression coverage for cooking's effect on generated shopping requirements."""

from __future__ import annotations

from dataclasses import dataclass
from datetime import UTC, datetime, timedelta
from decimal import Decimal
from typing import cast
from uuid import UUID, uuid4

import pytest
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.sql import Select

from src.model.enum_model import MealPlanItemStatus, MealSlot, MeasurementUnit
from src.model.inventory_batch_model import InventoryBatchModel
from src.model.master_ingredient_model import MasterIngredientModel
from src.model.meal_plan_item_model import MealPlanItemModel
from src.model.recipe_ingredient_model import RecipeIngredientModel
from src.model.recipe_model import RecipeModel
from src.module.cooking.cooking_helper import CookingHelper
from src.module.inventory.inventory_service import InventoryService
from src.module.shopping_lists.shopping_service import ShoppingService
from src.service.fefo_service import FEFOService

PLAN_ID = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5d101")


@dataclass
class _RequirementResult:
    def tuples(self) -> _RequirementResult:
        return self

    def all(self) -> list[tuple[object, object, object, object]]:
        return []


class _CapturingSession:
    def __init__(self) -> None:
        self.statement: object | None = None

    async def execute(self, statement: object) -> _RequirementResult:
        self.statement = statement
        return _RequirementResult()


@pytest.mark.anyio
async def test_new_shopping_requirements_query_only_planned_meal_plan_items() -> None:
    """Completion never refreshes a list; later generation excludes completed items."""
    database = _CapturingSession()
    service = ShoppingService(
        cast(AsyncSession, database),
        cast(InventoryService, object()),
    )

    requirements = await service._project_requirements(uuid4(), PLAN_ID, None)

    assert requirements == []
    assert database.statement is not None
    compiled = cast(Select[tuple[object]], database.statement).compile()
    assert MealPlanItemStatus.PLANNED in compiled.params.values()


@pytest.mark.anyio
async def test_shopping_shortfall_covers_cooking_with_repeated_ingredient() -> None:
    ingredient_id = uuid4()
    recipe_id = uuid4()
    recipe = RecipeModel(
        id=recipe_id,
        name="Test dish",
        default_servings=Decimal(2),
        total_calories=Decimal(100),
        other_nutrients={},
    )
    ingredient = MasterIngredientModel(
        id=ingredient_id,
        name="Milk",
        category_id=uuid4(),
        canonical_unit=MeasurementUnit.ML,
        other_nutrients={},
    )
    lines = [
        RecipeIngredientModel(
            id=uuid4(),
            recipe_id=recipe_id,
            master_ingredient_id=ingredient_id,
            required_quantity=Decimal(quantity),
            unit=MeasurementUnit.ML,
            is_optional=False,
        )
        for quantity in ("500", "250")
    ]
    item = MealPlanItemModel(servings=2.0, meal_plan_id=PLAN_ID, meal_slot=MealSlot.BREAKFAST,
                             planned_for=(datetime.now(UTC) + timedelta(days=1)).date())
    now = datetime.now(UTC)
    existing = InventoryBatchModel(
        id=uuid4(),
        master_ingredient_id=ingredient_id,
        current_quantity=0.5,
        unit=MeasurementUnit.LITER,
        expires_at=now + timedelta(days=2),
        created_at=now,
    )

    class Results:
        def __init__(self, rows):
            self.rows = rows

        def tuples(self):
            return self

        def scalars(self):
            return self

        def all(self):
            return self.rows

    class Database:
        async def execute(self, statement):
            del statement
            return self.results.pop(0)

    database = Database()
    database.results = [
        Results([(item, recipe, line, ingredient) for line in lines]),
        Results([existing]),
    ]
    shopping = ShoppingService(
        cast(AsyncSession, database), cast(InventoryService, object())
    )
    requirements = await shopping._project_requirements(uuid4(), PLAN_ID, None)
    assert len(requirements) == 1
    requirement = requirements[0]
    missing = requirement.quantity - requirement.available
    assert missing == 250

    purchased = InventoryBatchModel(
        id=uuid4(),
        master_ingredient_id=ingredient_id,
        current_quantity=missing,
        unit=requirement.unit,
        expires_at=now + timedelta(days=3),
        created_at=now,
    )
    preview = CookingHelper(cast(AsyncSession, database), FEFOService()).build_preview(
        recipe,
        [(line, ingredient) for line in lines],
        [existing, purchased],
        2.0,
    )
    assert not preview.missing_ingredients
    assert [(d.batch_id, d.quantity) for d in preview.proposed_deductions] == [
        (existing.id, 0.5),
        (purchased.id, 250.0),
    ]


@pytest.mark.anyio
@pytest.mark.parametrize(("scope_slot", "want", "covered"), [
    (None, 460, 230), (MealSlot.BREAKFAST, 230, 230), (MealSlot.DINNER, 230, 0),
])
async def test_scope_reports_only_its_share_of_open_meals(monkeypatch, scope_slot, want, covered):
    from types import SimpleNamespace
    from src.module.shopping_lists.shopping_dto import ShoppingMealScopeDTO

    now = datetime(2026, 12, 7, 4, tzinfo=UTC)  # 11:00 in Vietnam
    monkeypatch.setattr("src.module.meal_plans.meal_plan_time.meal_plan_now", lambda: now)
    ingredient = MasterIngredientModel(id=uuid4(), name="Pork", source_code="x")
    recipe = RecipeModel(id=uuid4(), default_servings=Decimal(1))
    line = RecipeIngredientModel(id=uuid4(), required_quantity=Decimal(230), unit=MeasurementUnit.GRAM)
    def planned(slot, days=0):
        return MealPlanItemModel(meal_plan_id=PLAN_ID, planned_for=(now + timedelta(days=days)).date(),
                                 meal_slot=slot, servings=1)
    entries = [planned(MealSlot.LUNCH, -1), planned(MealSlot.BREAKFAST), planned(MealSlot.DINNER)]
    def lot(amount, expiry):
        return InventoryBatchModel(master_ingredient_id=ingredient.id, current_quantity=amount,
                                   unit=MeasurementUnit.GRAM, expires_at=expiry)
    lots = [lot(200, None), lot(30, now + timedelta(minutes=1)), lot(50, now)]
    replies = iter([
        SimpleNamespace(tuples=lambda: SimpleNamespace(all=lambda: [(i, recipe, line, ingredient) for i in entries])),
        SimpleNamespace(scalars=lambda: SimpleNamespace(all=lambda: lots)),
    ])
    class Database:
        async def execute(self, statement):
            return next(replies)
    scope = [ShoppingMealScopeDTO(planned_for=now.date(), meal_slot=scope_slot)] if scope_slot else None
    req, = await ShoppingService(Database(), None)._project_requirements(uuid4(), PLAN_ID, scope)
    assert (req.quantity, req.available) == (want, covered)
    assert [lot.current_quantity for lot in lots] == [200, 30, 50]
