"""Reconciliation changes only generated, unpicked, unpurchased quantities."""
from types import SimpleNamespace
from datetime import UTC, date, datetime, timedelta
from uuid import uuid4

import pytest
from sqlalchemy import create_engine
from sqlalchemy.orm import Session

from src.model.enum_model import MealSlot, MeasurementUnit, ShoppingListStatus
from src.model.shopping_list_item_model import ShoppingListItemModel
from src.model.shopping_list_model import ShoppingListModel
from src.module.shopping_lists.shopping_service import ShoppingService, _Requirement
from src.module.shopping_lists.shopping_dto import GenerateShoppingListRequestDTO, ShoppingMealScopeDTO


@pytest.mark.anyio
async def test_active_list_follows_the_most_recently_generated_plan():
    """Generating an older week's list makes that list visible on the shopping tab."""
    engine = create_engine("sqlite://")
    ShoppingListModel.__table__.create(engine)
    owner = uuid4()
    earlier = datetime(2026, 1, 1, tzinfo=UTC)
    with Session(engine) as session:
        first = ShoppingListModel(id=uuid4(), user_id=owner, meal_plan_id=uuid4(),
            status=ShoppingListStatus.ACTIVE, created_at=earlier, updated_at=earlier,
            generated_at=earlier + timedelta(days=2))
        later = ShoppingListModel(id=uuid4(), user_id=owner, meal_plan_id=uuid4(),
            status=ShoppingListStatus.ACTIVE, created_at=earlier + timedelta(days=1),
            updated_at=earlier + timedelta(days=1), generated_at=earlier + timedelta(days=1))
        session.add_all([first, later])
        session.flush()

        class Database:
            async def scalar(self, statement):
                return session.scalar(statement)

        active = await ShoppingService(Database(), None)._latest_active(owner)
        assert active is not None and active.id == first.id
    engine.dispose()


@pytest.mark.anyio
async def test_refresh_preserves_manual_purchased_and_picked_rows():
    owner, cart_id, ingredient = uuid4(), uuid4(), uuid4()
    def row(quantity, *, generated=True, checked=False, picked=False):
        return ShoppingListItemModel(id=uuid4(), shopping_list_id=cart_id,
            master_ingredient_id=ingredient, unit=MeasurementUnit.GRAM,
            required_quantity=quantity, available_quantity=0, missing_quantity=quantity,
            is_checked=checked, source_metadata={"generated": generated, "picked": picked})
    generated, obsolete = row(999), row(123)
    obsolete.master_ingredient_id = uuid4()
    manual, purchased, picked = row(20, generated=False), row(30, checked=True), row(10, picked=True)
    rows = [generated, obsolete, manual, purchased, picked]
    class Database:
        deleted = []
        added = []
        async def execute(self, _statement):
            return SimpleNamespace(scalars=lambda: SimpleNamespace(all=lambda: rows))
        async def delete(self, item):
            self.deleted.append(item)
        def add(self, item):
            self.added.append(item)
    class Service(ShoppingService):
        async def _find_list(self, user, list_id, *, lock):
            assert user == owner and list_id == cart_id and lock
        async def _requirements_for_plan(self, _):
            return [_Requirement(ingredient, "Ingredient", 100, MeasurementUnit.GRAM, ["new-recipe"])]
        async def _available_quantities(self, user, requirements):
            return {(ingredient, MeasurementUnit.GRAM): 30}
    database = Database()
    cart = SimpleNamespace(id=cart_id, meal_plan_id=uuid4(), generated_at=None)
    await Service(database, None)._refresh_generated(owner, cart)
    assert generated.missing_quantity == 40  # 100 - stock 30 - manual 20 - picked 10
    assert generated.source_metadata["recipe_ids"] == ["new-recipe"]
    assert database.deleted == [obsolete]
    assert database.added == []
    assert manual.missing_quantity == 20
    assert purchased.missing_quantity == 30 and purchased.is_checked
    assert picked.source_metadata["picked"] and picked.missing_quantity == 10
    assert cart.generated_at is not None


@pytest.mark.anyio
async def test_switching_week_reuses_cart_and_automatic_refresh_keeps_scope():
    owner, plan_id, cart_id = uuid4(), uuid4(), uuid4()
    cart = SimpleNamespace(id=cart_id, meal_plan_id=uuid4(), plan_scope=None,
                           status=ShoppingListStatus.ACTIVE, generated_at=datetime.now(UTC))
    plan = SimpleNamespace(id=plan_id, starts_on=date(2026, 1, 5), ends_on=date(2026, 1, 11))
    class Database:
        async def execute(self, _): pass
        async def commit(self): pass
        async def rollback(self): pass
    class Service(ShoppingService):
        async def _find_plan(self, user, requested_id, *, lock):
            assert user == owner and requested_id == plan_id
            return plan
        async def _find_receipt(self, _): return None
        async def _latest_active(self, user, *, lock=False): return cart
        async def _refresh_generated(self, user, active):
            assert active is cart
        def _record_receipt(self, *args): pass
    service = Service(Database(), None)
    selection = [ShoppingMealScopeDTO(planned_for=date(2026, 1, 5), meal_slot=MealSlot.LUNCH)]
    result = await service.generate(owner, GenerateShoppingListRequestDTO(meal_plan_id=plan_id, meal_scope=selection), "first")
    assert result.body.id == cart_id and cart.meal_plan_id == plan_id
    assert cart.plan_scope == [{"planned_for": "2026-01-05", "meal_slot": "LUNCH"}]
    await service.generate(owner, GenerateShoppingListRequestDTO(meal_plan_id=plan_id), "automatic")
    assert cart.plan_scope == [{"planned_for": "2026-01-05", "meal_slot": "LUNCH"}]
    await service.generate(owner, GenerateShoppingListRequestDTO(meal_plan_id=plan_id, meal_scope=None), "whole-week")
    assert cart.plan_scope is None


def test_scope_rejects_days_outside_owned_plan():
    plan = SimpleNamespace(starts_on=date(2026, 1, 5), ends_on=date(2026, 1, 11))
    with pytest.raises(Exception) as error:
        ShoppingService._validate_scope(plan, [ShoppingMealScopeDTO(planned_for=date(2026, 1, 12), meal_slot=MealSlot.DINNER)])
    assert error.value.status_code == 422


@pytest.mark.anyio
async def test_selected_meals_filter_recipe_query():
    class Database:
        statement = None
        async def execute(self, statement):
            self.statement = statement
            return SimpleNamespace(tuples=lambda: SimpleNamespace(all=lambda: []))
    database = Database()
    scope = [ShoppingMealScopeDTO(planned_for=date(2026, 1, 5), meal_slot=MealSlot.LUNCH)]
    assert await ShoppingService(database, None)._requirements_for_plan(uuid4(), scope) == []
    params = database.statement.compile().params
    assert date(2026, 1, 5) in params.values()
    assert MealSlot.LUNCH in params.values()


@pytest.mark.anyio
async def test_preview_counts_existing_manual_and_picked_without_writing():
    owner, ingredient, plan_id, cart_id = uuid4(), uuid4(), uuid4(), uuid4()
    def row(amount, generated, picked=False):
        return ShoppingListItemModel(id=uuid4(), shopping_list_id=cart_id,
            master_ingredient_id=ingredient, unit=MeasurementUnit.GRAM,
            missing_quantity=amount, is_checked=False,
            source_metadata={"generated": generated, "picked": picked})
    rows = [row(20, False), row(10, True, True), row(999, True)]
    class Database:
        async def execute(self, _):
            return SimpleNamespace(scalars=lambda: SimpleNamespace(all=lambda: rows))
    class Service(ShoppingService):
        async def _find_plan(self, user, requested_id, *, lock):
            return SimpleNamespace(id=plan_id, starts_on=date(2026, 1, 5), ends_on=date(2026, 1, 11))
        async def _latest_active(self, user, *, lock=False): return SimpleNamespace(id=cart_id)
        async def _requirements_for_plan(self, _):
            return [_Requirement(ingredient, "Cà chua", 100, MeasurementUnit.GRAM)]
        async def _available_quantities(self, user, requirements):
            return {(ingredient, MeasurementUnit.GRAM): 30}
    preview = await Service(Database(), None).preview(owner, GenerateShoppingListRequestDTO(meal_plan_id=plan_id))
    line = preview.items[0]
    assert (line.required_quantity, line.available_quantity, line.covered_by_cart, line.missing_quantity) == (100, 30, 30, 40)
    assert rows[2].missing_quantity == 999
