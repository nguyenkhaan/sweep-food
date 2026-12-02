"""Proposal confirmation revalidates ownership, safety and atomicity."""
from datetime import date
from datetime import UTC, datetime
from decimal import Decimal
from typing import cast
from types import SimpleNamespace
from uuid import uuid4

import pytest
from fastapi import HTTPException
from sqlalchemy.ext.asyncio import AsyncSession

from AI.meal_planning.optimizer import Stock, requirements, solve
from src.model.enum_model import MeasurementUnit
from src.model.inventory_batch_model import InventoryBatchModel
from src.model.master_ingredient_model import MasterIngredientModel
from src.model.meal_plan_item_model import MealPlanItemModel
from src.model.recipe_ingredient_model import RecipeIngredientModel
from src.model.recipe_model import RecipeModel
from src.module.cooking.cooking_helper import CookingHelper
from src.module.inventory.inventory_service import InventoryService
from src.module.shopping_lists.shopping_service import ShoppingService
from src.service.fefo_service import FEFOService

from src.model.enum_model import MealSlot
from src.module.meal_plans.meal_plan_dto import ConfirmProposalRequestDTO
from src.module.meal_plans.meal_plan_proposal_service import MealPlanProposalService


class _Result:
    def __init__(self, value):
        self.value = value

    def scalar_one_or_none(self):
        return self.value

    def tuples(self):
        return self

    def scalars(self):
        return self

    def all(self):
        return self.value


class _Session:
    def __init__(self, values):
        self.values = list(values)
        self.added = []
        self.commits = 0
        self.rollbacks = 0

    async def execute(self, statement):
        return _Result(self.values.pop(0))

    def add_all(self, items):
        self.added.extend(items)

    async def commit(self):
        self.commits += 1

    async def rollback(self):
        self.rollbacks += 1


def _request(recipe_id):
    return ConfirmProposalRequestDTO(items=[{
        'recipe_id': recipe_id,
        'planned_for': date(2026, 12, 7),
        'meal_slot': 'LUNCH',
        'servings': 2,
    }])


def _snapshot(recipe_id):
    recipe = {'id': str(recipe_id), 'name': 'Dish', 'default_servings': 2}
    row = {'master_ingredient_code': '1', 'cleaned_name': 'carrot',
           'required_quantity': 100, 'unit': 'GRAM', 'ingredient_role': 'core'}
    return SimpleNamespace(recipes_by_id={str(recipe_id): recipe},
        ingredients_by_recipe={str(recipe_id): [row]}, master_by_code={})


@pytest.mark.anyio
async def test_confirmation_rejects_changed_allergy_without_writes(monkeypatch):
    recipe_id = uuid4()
    plan = SimpleNamespace(starts_on=date(2026, 12, 7), ends_on=date(2026, 12, 13))
    session = _Session([plan, {'allergies': ['peanut']}, []])
    async def load_snapshot(_session):
        return _snapshot(recipe_id)
    monkeypatch.setattr('src.module.meal_plans.meal_plan_proposal_service.load_snapshot', load_snapshot)
    with pytest.raises(HTTPException) as error:
        await MealPlanProposalService(session).confirm(uuid4(), uuid4(), _request(recipe_id))
    assert error.value.status_code == 409
    assert session.commits == 0 and session.added == [] and session.rollbacks == 1


@pytest.mark.anyio
async def test_confirmation_rejects_occupied_slot_without_writes(monkeypatch):
    recipe_id = uuid4()
    plan = SimpleNamespace(starts_on=date(2026, 12, 7), ends_on=date(2026, 12, 13))
    session = _Session([plan, {}, [(date(2026, 12, 7), MealSlot.LUNCH)]])
    async def load_snapshot(_session):
        return _snapshot(recipe_id)
    monkeypatch.setattr('src.module.meal_plans.meal_plan_proposal_service.load_snapshot', load_snapshot)
    with pytest.raises(HTTPException) as error:
        await MealPlanProposalService(session).confirm(uuid4(), uuid4(), _request(recipe_id))
    assert error.value.status_code == 409
    assert session.commits == 0 and session.added == [] and session.rollbacks == 1


@pytest.mark.anyio
async def test_confirmation_requires_owned_plan():
    session = _Session([None])
    with pytest.raises(HTTPException) as error:
        await MealPlanProposalService(session).confirm(uuid4(), uuid4(), _request(uuid4()))
    assert error.value.status_code == 404
    assert session.commits == 0 and session.added == []


@pytest.mark.anyio
async def test_confirmation_commits_all_items_in_one_transaction(monkeypatch):
    first, second = uuid4(), uuid4()
    plan = SimpleNamespace(starts_on=date(2026, 12, 7), ends_on=date(2026, 12, 13))
    session = _Session([plan, {}, []])
    snapshot = _snapshot(first)
    other = _snapshot(second)
    snapshot.recipes_by_id.update(other.recipes_by_id)
    snapshot.ingredients_by_recipe.update(other.ingredients_by_recipe)

    async def load_snapshot(_session):
        return snapshot

    monkeypatch.setattr('src.module.meal_plans.meal_plan_proposal_service.load_snapshot', load_snapshot)
    first_item = _request(first).items[0]
    second_item = _request(second).items[0]
    request = ConfirmProposalRequestDTO(items=[first_item, second_item])
    result = await MealPlanProposalService(session).confirm(uuid4(), uuid4(), request)
    assert result == {'status': 'CONFIRMED'}
    assert session.commits == 1 and session.rollbacks == 0
    assert {item.recipe_id for item in session.added} == {first, second}


@pytest.mark.anyio
async def test_proposal_confirmation_shopping_and_cooking_share_requirements(monkeypatch):
    recipe_id, ingredient_id, plan_id = uuid4(), uuid4(), uuid4()
    snapshot = _snapshot(recipe_id)
    record = snapshot.recipes_by_id[str(recipe_id)]
    rows = snapshot.ingredients_by_recipe[str(recipe_id)]
    needed = requirements(record, rows, 2)
    status, proposed = solve(
        [record], [needed], [0], [Stock("1", "GRAM", 100, date(2030, 1, 1))],
        date(2026, 12, 7), 1, ["LUNCH"], 2,
    )
    assert status in {"OPTIMAL", "FEASIBLE"}

    session = _Session([SimpleNamespace(starts_on=date(2026, 12, 7),
        ends_on=date(2026, 12, 13)), {}, []])
    async def load_snapshot(_session):
        return snapshot
    monkeypatch.setattr('src.module.meal_plans.meal_plan_proposal_service.load_snapshot', load_snapshot)
    await MealPlanProposalService(session).confirm(
        uuid4(), plan_id, ConfirmProposalRequestDTO(items=[{
            "recipe_id": proposed[0]["recipe_id"],
            "planned_for": proposed[0]["planned_for"],
            "meal_slot": proposed[0]["meal_slot"],
            "servings": proposed[0]["servings"],
        }]),
    )
    selected = cast(MealPlanItemModel, session.added[0])
    recipe = RecipeModel(id=recipe_id, name="Dish", default_servings=Decimal(2), other_nutrients={})
    ingredient = MasterIngredientModel(id=ingredient_id, name="carrot", category_id=uuid4(),
        canonical_unit=MeasurementUnit.GRAM, other_nutrients={})
    line = RecipeIngredientModel(id=uuid4(), recipe_id=recipe_id,
        master_ingredient_id=ingredient_id, required_quantity=Decimal(100),
        unit=MeasurementUnit.GRAM, is_optional=False)
    batch = InventoryBatchModel(id=uuid4(), master_ingredient_id=ingredient_id,
        current_quantity=100, unit=MeasurementUnit.GRAM,
        expires_at=datetime(2030, 1, 1, tzinfo=UTC), created_at=datetime(2026, 1, 1, tzinfo=UTC))
    shopping_session = _Session([[(selected, recipe, line, ingredient)], [batch]])
    shopping = ShoppingService(cast(AsyncSession, shopping_session), cast(InventoryService, object()))
    requirements_list = await shopping._requirements_for_plan(plan_id)
    available = await shopping._available_quantities(uuid4(), requirements_list)
    requirement = requirements_list[0]
    assert requirement.quantity == 100
    assert available[(ingredient_id, MeasurementUnit.GRAM)] == 100
    preview = CookingHelper(cast(AsyncSession, shopping_session), FEFOService()).build_preview(
        recipe, [(line, ingredient)], [batch], 2,
    )
    assert not preview.missing_ingredients
    assert preview.proposed_deductions[0].quantity == 100


@pytest.mark.anyio
async def test_urgent_pantry_recipe_survives_proposal_candidate_limit(monkeypatch):
    from datetime import timedelta
    from AI.recommendation.contextual_features import extract_contextual_features
    from src.module.meal_plans.meal_plan_dto import MealPlanProposalRequestDTO

    now = datetime(2026, 1, 1, 23, tzinfo=UTC)
    today = now.date()

    class FixedDateTime(datetime):
        @classmethod
        def now(cls, tz=None):
            return now
    recipes = [
        {"id": str(uuid4()), "name": f"other-{i}", "default_servings": 1}
        for i in range(50)
    ]
    urgent = {"id": str(uuid4()), "name": "urgent", "default_servings": 1}
    recipes.append(urgent)
    rows = {
        recipe["id"]: [{
            "master_ingredient_code": "x" if recipe is urgent else "y",
            "cleaned_name": "carrot" if recipe is urgent else "potato",
            "required_quantity": 100,
            "estimated_weight_g": 100,
            "unit": "GRAM",
            "ingredient_role": "core",
        }]
        for recipe in recipes
    }
    snapshot = SimpleNamespace(recipes=recipes, ingredients_by_recipe=rows)
    batch = SimpleNamespace(
        unit=MeasurementUnit.GRAM,
        current_quantity=100,
        expires_at=now + timedelta(hours=2),
    )
    master = SimpleNamespace(source_code="x", name="carrot")
    session = _Session([{}, [(batch, master)]])

    async def load_snapshot(_session):
        return snapshot

    class Ranker:
        def score_candidates(self, pantry, candidates, ingredients):
            scores = [
                extract_contextual_features(pantry, recipe, ingredients[recipe["id"]])["rescue_weight_g"]
                for recipe in candidates
            ]
            return scores, []

    class Engine:
        def __init__(self, _snapshot, model_path=None):
            self.categories_map = {}
            self.ranker = Ranker()

    monkeypatch.setattr("src.module.meal_plans.meal_plan_proposal_service.load_snapshot", load_snapshot)
    monkeypatch.setattr("src.module.meal_plans.meal_plan_proposal_service.RecommendationEngine", Engine)
    monkeypatch.setattr("src.module.meal_plans.meal_plan_proposal_service.datetime", FixedDateTime)
    body = MealPlanProposalRequestDTO(starts_on=today, days=1, slots=["LUNCH"], servings=1)
    result = await MealPlanProposalService(session).propose(uuid4(), body)
    assert "CANDIDATES_LIMITED_TO_TOP_50" in result.warnings
    assert any(str(item.recipe_id) == urgent["id"] for item in result.items)
