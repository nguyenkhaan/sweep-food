"""Migration preserves data and unrelated unique constraints."""
import importlib.util
from pathlib import Path
from types import SimpleNamespace

import pytest


def migration():
    path = Path(__file__).resolve().parents[2] / "alembic/versions/b83f21d9c604_allow_multiple_dishes_per_meal.py"
    spec = importlib.util.spec_from_file_location("multi_dish", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def test_upgrade_only_drops_the_legacy_meal_constraint(monkeypatch):
    module = migration()
    dropped = []
    monkeypatch.setattr(module.op, "get_bind", lambda: object())
    monkeypatch.setattr(module.sa, "inspect", lambda _: SimpleNamespace(get_unique_constraints=lambda _table: [
        {"name": "legacy", "column_names": ["meal_slot", "planned_for", "meal_plan_id"]},
        {"name": "keep", "column_names": ["id"]},
    ], get_columns=lambda _: [{"name": "completion_receipt"}]))
    monkeypatch.setattr(module.op, "drop_constraint", lambda *args, **kwargs: dropped.append((args, kwargs)))
    module.upgrade()
    assert [args[0] for args, _ in dropped] == ["legacy"]


def test_downgrade_refuses_to_delete_multi_dish_meals(monkeypatch):
    module = migration()
    monkeypatch.setattr(module.op, "get_bind", lambda: SimpleNamespace(
        execute=lambda _: SimpleNamespace(first=lambda: (1,))))
    with pytest.raises(RuntimeError, match="no data was deleted"):
        module.downgrade()
