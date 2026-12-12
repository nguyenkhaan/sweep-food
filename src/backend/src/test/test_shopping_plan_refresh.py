"""Reconciliation changes only generated, unpicked, unpurchased quantities."""
from types import SimpleNamespace
from uuid import uuid4

import pytest

from src.model.enum_model import MeasurementUnit
from src.model.shopping_list_item_model import ShoppingListItemModel
from src.module.shopping_lists.shopping_service import ShoppingService, _Requirement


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
