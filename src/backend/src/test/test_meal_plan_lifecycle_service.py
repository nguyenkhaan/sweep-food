"""Focused lifecycle guards for meal-plan items used by cooking sessions."""

from dataclasses import dataclass, field
from datetime import UTC, date, datetime
from types import SimpleNamespace
from typing import Any, cast
from uuid import UUID

import pytest
from fastapi import HTTPException
from sqlalchemy.ext.asyncio import AsyncSession

from src.model.cooking_session_model import CookingSessionModel
from src.model.enum_model import (
    CookingSessionStatus,
    MealPlanItemStatus,
    MealSlot,
)
from src.model.meal_plan_item_model import MealPlanItemModel
from src.model.meal_plan_model import MealPlanModel
from src.model.recipe_model import RecipeModel
from src.module.meal_plans.meal_plan_dto import (
    CreateMealPlanItemRequestDTO,
    UpdateMealPlanItemRequestDTO,
)
from src.module.meal_plans.meal_plan_safety import ensure_plan_recipe_allowed, plan_recipe_conflicts
from src.module.meal_plans.meal_plan_service import (
    MealPlanConflictError,
    MealPlanService,
)

USER_ID = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5c101")
PLAN_ID = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5c102")
ITEM_ID = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5c103")
RECIPE_ID = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5c104")
SESSION_ID = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5c105")


@dataclass
class _ScalarResult:
    value: object | None

    def scalar_one_or_none(self) -> object | None:
        return self.value

    def scalars(self):
        return self

    def all(self):
        return [] if self.value is None else [self.value]


@dataclass
class _MealPlanSession:
    results: list[_ScalarResult]
    deleted: list[object] = field(default_factory=list)
    executed: list[Any] = field(default_factory=list)
    commit_count: int = 0
    rollback_count: int = 0

    async def execute(self, statement: Any) -> _ScalarResult:
        self.executed.append(statement)
        return self.results.pop(0)

    async def commit(self) -> None:
        self.commit_count += 1

    async def rollback(self) -> None:
        self.rollback_count += 1

    async def delete(self, item: object) -> None:
        self.deleted.append(item)


def _plan() -> MealPlanModel:
    return MealPlanModel(
        id=PLAN_ID,
        user_id=USER_ID,
        name="Lifecycle plan",
        starts_on=date(2026, 9, 7),
        ends_on=date(2026, 9, 13),
    )


def _item(status: MealPlanItemStatus = MealPlanItemStatus.PLANNED) -> MealPlanItemModel:
    return MealPlanItemModel(
        id=ITEM_ID,
        meal_plan_id=PLAN_ID,
        recipe_id=RECIPE_ID,
        recommendation_run_id=None,
        planned_for=date(2026, 9, 7),
        meal_slot=MealSlot.DINNER,
        servings=2.0,
        status=status,
    )


def _recipe() -> RecipeModel:
    return RecipeModel(
        id=RECIPE_ID,
        name="Lifecycle recipe",
        description="Recipe used only by lifecycle service tests.",
        instructions={"steps": []},
        default_servings=2.0,
        estimated_cooking_minutes=15,
        tags={"values": []},
    )


def _session() -> CookingSessionModel:
    return CookingSessionModel(
        id=SESSION_ID,
        user_id=USER_ID,
        recipe_id=RECIPE_ID,
        meal_plan_item_id=ITEM_ID,
        servings=2.0,
        status=CookingSessionStatus.PLANNED,
        nutrition_snapshot={},
    )



@pytest.fixture(autouse=True)
def meal_plan_clock(monkeypatch):
    monkeypatch.setattr("src.module.meal_plans.meal_plan_time.meal_plan_now",
                        lambda: datetime(2026, 9, 7, 1, tzinfo=UTC))


@pytest.mark.anyio
@pytest.mark.parametrize("operation", ["add", "edit", "remove", "move_into", "move_out"])
async def test_sunday_rejects_past_meal_writes(monkeypatch, operation):
    # Sunday 18:30 ICT: lunch is closed, dinner is still open.
    monkeypatch.setattr("src.module.meal_plans.meal_plan_time.meal_plan_now",
                        lambda: datetime(2026, 9, 13, 11, 30, tzinfo=UTC))
    item = _item()
    if operation == "move_into":
        item.planned_for = date(2026, 9, 13)
    database = _MealPlanSession([_ScalarResult(_plan()), _ScalarResult(item)])
    service = MealPlanService(cast(AsyncSession, database))
    with pytest.raises(MealPlanConflictError, match="already passed"):
        if operation == "add":
            await service.add_item(USER_ID, PLAN_ID, CreateMealPlanItemRequestDTO(
                recipe_id=RECIPE_ID, planned_for=date(2026, 9, 13),
                meal_slot=MealSlot.LUNCH, servings=2))
        elif operation == "remove":
            await service.remove_item(USER_ID, PLAN_ID, ITEM_ID)
        else:
            patch = ({"planned_for": date(2026, 9, 13), "meal_slot": MealSlot.LUNCH}
                     if operation == "move_into" else
                     {"planned_for": date(2026, 9, 13)} if operation == "move_out" else
                     {"servings": 3})
            await service.update_item(USER_ID, PLAN_ID, ITEM_ID, UpdateMealPlanItemRequestDTO(**patch))
    assert database.commit_count == 0 and database.rollback_count == 1
    assert not database.deleted and item.servings == 2


@pytest.mark.anyio
async def test_update_rejects_an_item_referenced_by_a_cooking_session() -> None:
    """A session reference preserves its recipe and serving snapshot from plan edits."""
    completed = _session()
    completed.status = CookingSessionStatus.COMPLETED
    database = _MealPlanSession(
        [_ScalarResult(_plan()), _ScalarResult(_item()), _ScalarResult(completed)]
    )
    service = MealPlanService(cast(AsyncSession, database))

    with pytest.raises(MealPlanConflictError) as error:
        await service.update_item(
            USER_ID,
            PLAN_ID,
            ITEM_ID,
            UpdateMealPlanItemRequestDTO(servings=3.0),
        )

    assert error.value.status_code == 409
    assert database.commit_count == 0
    assert database.rollback_count == 1


@pytest.mark.anyio
async def test_delete_rejects_a_completed_meal_plan_item() -> None:
    """Completion history remains intact even if no session lookup is needed."""
    item = _item(MealPlanItemStatus.COMPLETED)
    database = _MealPlanSession([_ScalarResult(_plan()), _ScalarResult(item)])
    service = MealPlanService(cast(AsyncSession, database))

    with pytest.raises(MealPlanConflictError) as error:
        await service.remove_item(USER_ID, PLAN_ID, ITEM_ID)

    assert error.value.status_code == 409
    assert not database.deleted
    assert database.commit_count == 0
    assert database.rollback_count == 1


@pytest.mark.anyio
async def test_update_keeps_an_unused_planned_item_editable(monkeypatch) -> None:
    """The lifecycle guard leaves the existing planned-item CRUD path unchanged."""
    item = _item()
    database = _MealPlanSession(
        [
            _ScalarResult(_plan()),
            _ScalarResult(item),
            _ScalarResult(None),
            _ScalarResult(_recipe()),
            _ScalarResult({}),
        ]
    )
    async def load_snapshot(_session):
        return SimpleNamespace(recipes_by_id={}, ingredients_by_recipe={}, master_by_code={})

    monkeypatch.setattr("src.module.meal_plans.meal_plan_safety.get_catalog_snapshot", load_snapshot)
    service = MealPlanService(cast(AsyncSession, database))

    response = await service.update_item(
        USER_ID,
        PLAN_ID,
        ITEM_ID,
        UpdateMealPlanItemRequestDTO(servings=3.0),
    )

    assert response.servings == 3.0
    assert item.servings == 3.0
    assert database.commit_count == 1
    assert database.rollback_count == 0


@pytest.mark.anyio
@pytest.mark.parametrize("flag", ["nutrition_anomaly_flag", "incomplete_flag"])
async def test_picker_blocks_invalid_catalog_rows_only_when_write_gate_applies(monkeypatch, flag):
    snapshot = _safety_snapshot()
    snapshot.recipes_by_id[str(RECIPE_ID)][flag] = 1
    snapshot.recipes_by_id[str(ITEM_ID)] = {"id": str(ITEM_ID)}
    snapshot.ingredients_by_recipe[str(ITEM_ID)] = [{"cleaned_name": "carrot"}]
    for recipe in snapshot.recipes_by_id.values():
        recipe["instructions"] = {"steps": [{"step": 1, "text": "Wash carrots."}]}

    async def load_snapshot(_session):
        return snapshot

    monkeypatch.setattr("src.module.meal_plans.meal_plan_safety.get_catalog_snapshot", load_snapshot)
    database = cast(AsyncSession, _MealPlanSession([]))
    profile = {"scenario_types": [], "allergies": [], "disliked_ingredients": ["mushroom"]}
    assert await plan_recipe_conflicts(database, profile, [RECIPE_ID, ITEM_ID]) == {RECIPE_ID: None}
    profile["disliked_ingredients"] = []
    assert await plan_recipe_conflicts(database, profile, [RECIPE_ID]) == {}


def _safety_snapshot():
    return SimpleNamespace(
        recipes_by_id={str(RECIPE_ID): {"id": str(RECIPE_ID)}},
        ingredients_by_recipe={str(RECIPE_ID): [{"cleaned_name": "carrot"}]},
        master_by_code={},
    )


@pytest.mark.anyio
@pytest.mark.parametrize("operation", ["add", "update"])
@pytest.mark.parametrize("profile", [
    {"allergies": ["sesame"]},
    {"health_conditions": ["nguoi_tieu_duong"]},
])
async def test_manual_plan_write_rechecks_saved_restrictions(monkeypatch, operation, profile):
    item = _item()
    responses = (
        [_ScalarResult(_plan()), _ScalarResult(_recipe()), _ScalarResult(profile)]
        if operation == "add"
        else [
            _ScalarResult(_plan()), _ScalarResult(item), _ScalarResult(None),
            _ScalarResult(_recipe()), _ScalarResult(profile),
        ]
    )
    database = _MealPlanSession(responses)

    async def load_snapshot(_session):
        snapshot = _safety_snapshot()
        if "health_conditions" in profile:
            snapshot.recipes_by_id[str(RECIPE_ID)]["name"] = "Chè đậu xanh"
            snapshot.ingredients_by_recipe[str(RECIPE_ID)] = [
                {"cleaned_name": "đường", "estimated_weight_g": 40}
            ]
        else:
            snapshot.ingredients_by_recipe[str(RECIPE_ID)] = [{"cleaned_name": "dầu mè"}]
        return snapshot

    monkeypatch.setattr("src.module.meal_plans.meal_plan_safety.get_catalog_snapshot", load_snapshot)
    service = MealPlanService(cast(AsyncSession, database))
    with pytest.raises(HTTPException) as error:
        if operation == "add":
            await service.add_item(
                USER_ID, PLAN_ID,
                CreateMealPlanItemRequestDTO(
                    recipe_id=RECIPE_ID, planned_for=date(2026, 9, 7),
                    meal_slot=MealSlot.DINNER, servings=2,
                ),
            )
        else:
            await service.update_item(
                USER_ID, PLAN_ID, ITEM_ID,
                UpdateMealPlanItemRequestDTO(servings=3),
            )
    assert error.value.status_code == 409
    assert database.commit_count == 0
    assert database.rollback_count == 1
    assert item.servings == 2


@pytest.mark.anyio
async def test_swap_rejects_recipe_after_allergy_change_without_mutation(monkeypatch):
    replacement_id = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5c106")
    replacement = _recipe()
    replacement.id = replacement_id
    item = _item()
    database = _MealPlanSession([
        _ScalarResult(_plan()), _ScalarResult(item), _ScalarResult(None),
        _ScalarResult(replacement), _ScalarResult({"allergies": ["sesame"]}),
    ])

    async def load_snapshot(_session):
        return SimpleNamespace(
            recipes_by_id={str(replacement_id): {"id": str(replacement_id)}},
            ingredients_by_recipe={
                str(replacement_id): [{"id": "sauce", "cleaned_name": "dầu mè"}],
            },
            master_by_code={},
        )

    monkeypatch.setattr("src.module.meal_plans.meal_plan_safety.get_catalog_snapshot", load_snapshot)
    service = MealPlanService(cast(AsyncSession, database))
    with pytest.raises(HTTPException) as error:
        await service.update_item(
            USER_ID, PLAN_ID, ITEM_ID,
            UpdateMealPlanItemRequestDTO(recipe_id=replacement_id),
        )
    assert error.value.status_code == 409
    assert item.recipe_id == RECIPE_ID
    assert database.commit_count == 0
    assert database.rollback_count == 1


@pytest.mark.anyio
async def test_swap_rechecks_avoided_ingredient_in_steps(monkeypatch):
    replacement_id = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5c106")
    replacement = _recipe()
    replacement.id = replacement_id
    item = _item()
    database = _MealPlanSession([
        _ScalarResult(_plan()), _ScalarResult(item), _ScalarResult(None),
        _ScalarResult(replacement), _ScalarResult({"disliked_ingredients": ["tương ớt"]}),
    ])

    async def load_snapshot(_session):
        return SimpleNamespace(
            recipes_by_id={str(replacement_id): {
                "id": str(replacement_id),
                "instructions": {"steps": [{"text": "Pha sốt với tương ớt."}]},
            }},
            ingredients_by_recipe={str(replacement_id): [{"cleaned_name": "carrot"}]},
            master_by_code={},
        )

    monkeypatch.setattr("src.module.meal_plans.meal_plan_safety.get_catalog_snapshot", load_snapshot)
    with pytest.raises(HTTPException) as error:
        await MealPlanService(cast(AsyncSession, database)).update_item(
            USER_ID, PLAN_ID, ITEM_ID, UpdateMealPlanItemRequestDTO(recipe_id=replacement_id),
        )
    assert error.value.status_code == 409
    assert "tương ớt" in error.value.detail
    assert item.recipe_id == RECIPE_ID and database.commit_count == 0


@dataclass
class _RecordingSession:
    """Record executed statements and return a stored restriction profile."""

    profile: dict[str, object]
    executed: list[object] = field(default_factory=list)

    async def execute(self, statement: object) -> _ScalarResult:
        self.executed.append(statement)
        return _ScalarResult(self.profile)


@pytest.mark.anyio
async def test_plan_recipe_check_uses_cached_snapshot(monkeypatch) -> None:
    """The safety gate reads the process cache instead of reloading the catalog."""
    database = _RecordingSession({"allergies": ["sesame"]})
    snapshot_sessions: list[object] = []

    async def get_catalog_snapshot(session):
        snapshot_sessions.append(session)
        return _safety_snapshot()

    async def load_snapshot(_session):
        raise AssertionError("the safety check must not reload the catalog")

    monkeypatch.setattr(
        "src.module.meal_plans.meal_plan_safety.get_catalog_snapshot",
        get_catalog_snapshot,
    )
    monkeypatch.setattr(
        "src.module.meal_plans.meal_plan_safety.load_snapshot",
        load_snapshot,
        raising=False,
    )

    await ensure_plan_recipe_allowed(cast(AsyncSession, database), USER_ID, RECIPE_ID)

    assert snapshot_sessions == [database]


@pytest.mark.anyio
@pytest.mark.parametrize(("lock_profile", "locked"), [(True, True), (False, False)])
async def test_plan_recipe_check_locks_profile_only_when_requested(
    monkeypatch, lock_profile, locked
) -> None:
    """Read-only callers can check safety without locking the user row."""
    database = _RecordingSession({"allergies": ["sesame"]})

    async def get_catalog_snapshot(_session):
        return _safety_snapshot()

    monkeypatch.setattr(
        "src.module.meal_plans.meal_plan_safety.get_catalog_snapshot",
        get_catalog_snapshot,
    )

    await ensure_plan_recipe_allowed(
        cast(AsyncSession, database), USER_ID, RECIPE_ID, lock_profile=lock_profile
    )

    assert ("FOR UPDATE" in str(database.executed[0])) is locked


@pytest.mark.anyio
async def test_plan_recipe_check_skips_snapshot_without_restrictions(monkeypatch) -> None:
    """Users without restrictions never touch the catalog snapshot."""
    database = _RecordingSession({})

    async def get_catalog_snapshot(_session):
        raise AssertionError("snapshot must not be read without restrictions")

    monkeypatch.setattr(
        "src.module.meal_plans.meal_plan_safety.get_catalog_snapshot",
        get_catalog_snapshot,
    )

    await ensure_plan_recipe_allowed(cast(AsyncSession, database), USER_ID, RECIPE_ID)


@pytest.mark.anyio
async def test_item_session_guard_locks_all_references_without_scalar_ambiguity() -> None:
    """Duplicate legacy sessions cannot turn the guard into a 500."""
    database = _MealPlanSession(
        [_ScalarResult(_plan()), _ScalarResult(_item()), _ScalarResult(_session())]
    )
    with pytest.raises(MealPlanConflictError):
        await MealPlanService(cast(AsyncSession, database)).remove_item(
            USER_ID, PLAN_ID, ITEM_ID
        )
    guard = str(database.executed[2].compile())
    assert "cooking_sessions.meal_plan_item_id" in guard
    assert "FOR UPDATE" in guard
    assert "LIMIT" not in guard


@pytest.mark.anyio
async def test_skip_and_restore_preserve_the_same_meal_item(monkeypatch):
    async def allowed(*_args, **_kwargs):
        return None
    monkeypatch.setattr("src.module.meal_plans.meal_plan_service.ensure_plan_recipe_allowed", allowed)
    item = _item()
    for target in (MealPlanItemStatus.SKIPPED, MealPlanItemStatus.PLANNED):
        database = _MealPlanSession([_ScalarResult(_plan()), _ScalarResult(item),
                                    _ScalarResult(None), _ScalarResult(_recipe())])
        result = await MealPlanService(cast(AsyncSession, database)).update_item(
            USER_ID, PLAN_ID, ITEM_ID, UpdateMealPlanItemRequestDTO(status=target))
        assert result.id == ITEM_ID and result.status == target
        assert database.commit_count == 1


def test_client_cannot_mark_a_meal_completed_without_cooking():
    from pydantic import ValidationError
    with pytest.raises(ValidationError):
        UpdateMealPlanItemRequestDTO(status="COMPLETED")


@pytest.mark.anyio
async def test_replacing_uncooked_dish_cancels_waiting_session(monkeypatch):
    async def allowed(*_args, **_kwargs):
        return None
    monkeypatch.setattr("src.module.meal_plans.meal_plan_service.ensure_plan_recipe_allowed", allowed)
    waiting = _session()
    database = _MealPlanSession([_ScalarResult(_plan()), _ScalarResult(_item()),
                                _ScalarResult(waiting), _ScalarResult(_recipe())])
    result = await MealPlanService(cast(AsyncSession, database)).update_item(
        USER_ID, PLAN_ID, ITEM_ID, UpdateMealPlanItemRequestDTO(servings=3))
    assert result.servings == 3
    assert waiting.status == CookingSessionStatus.CANCELLED
    assert waiting.servings == 2
    assert waiting.nutrition_snapshot["cancellation_reason"] == "MEAL_PLAN_CHANGED"
    assert database.commit_count == 1


@pytest.mark.anyio
async def test_retried_add_returns_same_owned_item_without_adding_another():
    from uuid import uuid4, uuid5
    request_id = uuid4()
    item = _item()
    item.id = uuid5(USER_ID, f"{PLAN_ID}:{request_id}")
    database = _MealPlanSession([_ScalarResult(_plan()), _ScalarResult(item), _ScalarResult(_recipe())])
    result = await MealPlanService(cast(AsyncSession, database)).add_item(
        USER_ID, PLAN_ID, CreateMealPlanItemRequestDTO(recipe_id=RECIPE_ID,
            planned_for=item.planned_for, meal_slot=item.meal_slot, servings=item.servings),
        request_id=request_id)
    assert result.id == item.id
    assert database.commit_count == 0 and database.rollback_count == 1


@pytest.mark.anyio
async def test_retried_add_rejects_a_different_recommendation_run():
    from uuid import uuid4, uuid5

    request_id = uuid4()
    item = _item()
    item.id = uuid5(USER_ID, f"{PLAN_ID}:{request_id}")
    item.recommendation_run_id = uuid4()
    database = _MealPlanSession([_ScalarResult(_plan()), _ScalarResult(item)])
    with pytest.raises(MealPlanConflictError):
        await MealPlanService(cast(AsyncSession, database)).add_item(
            USER_ID, PLAN_ID, CreateMealPlanItemRequestDTO(
                recipe_id=RECIPE_ID, planned_for=item.planned_for,
                meal_slot=item.meal_slot, servings=item.servings,
                recommendation_run_id=uuid4(),
            ), request_id=request_id,
        )
    assert database.commit_count == 0
