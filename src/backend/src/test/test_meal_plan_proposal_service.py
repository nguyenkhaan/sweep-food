"""Proposal confirmation revalidates ownership, safety and atomicity."""
from datetime import UTC, date, datetime
from decimal import Decimal
from types import SimpleNamespace
from typing import cast
from uuid import uuid4

import pytest
from fastapi import HTTPException
from sqlalchemy.ext.asyncio import AsyncSession

from AI.meal_planning.optimizer import requirements, solve
from AI.meal_planning.pantry import Stock
from src.model.enum_model import MealSlot, MeasurementUnit
from src.model.inventory_batch_model import InventoryBatchModel
from src.model.master_ingredient_model import MasterIngredientModel
from src.model.meal_plan_item_model import MealPlanItemModel
from src.model.recipe_ingredient_model import RecipeIngredientModel
from src.model.recipe_model import RecipeModel
from src.module.cooking.cooking_helper import CookingHelper
from src.module.inventory.inventory_service import InventoryService
from src.module.meal_plans.meal_plan_dto import (
    ConfirmProposalRequestDTO,
    MealPlanProposalRequestDTO,
)
from src.module.meal_plans.meal_plan_proposal_service import (
    MealPlanProposalService,
    _nutrition,
    _style_matches,
)
from src.module.shopping_lists.shopping_service import ShoppingService
from src.service.fefo_service import FEFOService


@pytest.fixture(autouse=True)
def meal_plan_clock(monkeypatch):
    monkeypatch.setattr("src.module.meal_plans.meal_plan_time.meal_plan_now",
                        lambda: datetime(2026, 1, 1, 0, tzinfo=UTC))


def test_proposal_uses_catalog_duration_and_per_serving_protein(monkeypatch):
    module = "src.module.meal_plans.meal_plan_proposal_service"
    ranker = SimpleNamespace(score_candidates=lambda *args: ([0.0], None))
    engine = SimpleNamespace(ranker=ranker, categories_map={})
    monkeypatch.setattr(f"{module}.evaluate_candidate_restrictions", lambda *args: (True, [], [], "FIT"))
    monkeypatch.setattr(f"{module}.requirements", lambda *args: {("x", "GRAM"): 1})
    captured = {}

    def capture_solve(candidates, needs, scores, *args, **kwargs):
        captured["scores"] = scores
        captured["nutrition"] = kwargs["recipe_nutrition"]
        return "FEASIBLE", []

    monkeypatch.setattr(f"{module}.solve", capture_solve)
    snapshot = SimpleNamespace(
        recipes=[{
            "id": "r", "name": "Recipe", "estimated_cooking_minutes": 20,
            "calories_per_serving": 500, "protein_per_serving": 30,
            "sodium_mg_per_serving": 250, "sodium_mg_coverage": 1,
            "nutrition_confidence": 0.8, "incomplete_flag": 0,
            "nutrition_anomaly_flag": 0,
        }],
        ingredients_by_recipe={"r": [{"cleaned_name": "Cà rốt"}]},
    )
    body = MealPlanProposalRequestDTO(
        starts_on=date(2026, 1, 1), days=1, slots=["LUNCH"], servings=1,
        cooking_styles=["quick_easy"], loved_ingredients=["cà rốt"],
        target_daily_protein_g=100,
    )
    result = MealPlanProposalService._solve(engine, snapshot, {"scenario_type": "default"}, [], body, [])
    assert captured["scores"] == pytest.approx([0.3249])
    assert captured["nutrition"] == [(500, 30)]
    assert "PARTIAL_NUTRITION_DATA" not in result.warnings


@pytest.mark.parametrize(("style", "recipe", "rows"), [
    ("home_rice", {"diet_tags": "Món cơm gia đình"}, []),
    ("quick_easy", {"estimated_cooking_minutes": 30}, []),
    ("batch_cooking", {"default_servings": 4}, []),
    ("spicy_bold", {}, [{"cleaned_name": "ớt"}]),
    ("light_veggie", {"cooking_method": "Luộc"}, []),
    ("eat_clean", {"name": "Salad rau"}, []),
    ("noodle_soup", {"name": "Phở gà"}, []),
    ("budget_friendly", {}, []),
])
def test_each_cooking_style_has_catalog_signal(style, recipe, rows):
    assert _style_matches(recipe, rows, {("x", "GRAM"): 1}, {"x"}, {style}) > 0


def test_quick_and_budget_proxy_boundaries():
    needs = {("x", "GRAM"): 1, ("y", "GRAM"): 1}
    assert _style_matches({"estimated_cooking_minutes": 30}, [], needs, set(), {"quick_easy"}) == 1
    assert _style_matches({"estimated_cooking_minutes": 31}, [], needs, set(), {"quick_easy"}) == 0
    assert _style_matches({}, [], needs, {"x", "y"}, {"budget_friendly"}) > _style_matches({}, [], needs, {"x"}, {"budget_friendly"}) > _style_matches({}, [], needs, set(), {"budget_friendly"})


def test_nutrition_requires_complete_confident_finite_evidence():
    recipe = {"calories_per_serving": 500, "protein_per_serving": 30,
              "nutrition_confidence": 0.5, "incomplete_flag": 0, "nutrition_anomaly_flag": 0}
    assert _nutrition(recipe) == (500, 30)
    for patch in ({"nutrition_confidence": 0.49}, {"incomplete_flag": 1},
                  {"nutrition_anomaly_flag": 1}, {"protein_per_serving": None},
                  {"calories_per_serving": float("nan")}):
        assert _nutrition({**recipe, **patch}) is None


@pytest.mark.parametrize(("self_managed", "input_kcal", "input_protein", "kcal", "protein"), [
    (False, 1000, 40, 1000, 40),
    (True, 1000, 40, 800, 32),
    (True, 4500, 250, 3600, 200),
])
def test_self_managed_breakfast_reserves_daily_target_share(monkeypatch, self_managed, input_kcal, input_protein, kcal, protein):
    module = "src.module.meal_plans.meal_plan_proposal_service"
    ranker = SimpleNamespace(score_candidates=lambda *args: ([0.0], None))
    engine = SimpleNamespace(ranker=ranker, categories_map={})
    monkeypatch.setattr(f"{module}.evaluate_candidate_restrictions", lambda *a: (True, [], [], "FIT"))
    monkeypatch.setattr(f"{module}.requirements", lambda *a: {("x", "GRAM"): 1})
    captured = {}
    def capture(*args, **kwargs):
        captured.update(kwargs)
        return "FEASIBLE", []
    monkeypatch.setattr(f"{module}.solve", capture)
    snapshot = SimpleNamespace(recipes=[{"id": "r", "name": "Canh"}], ingredients_by_recipe={"r": []})
    body = MealPlanProposalRequestDTO(starts_on=date(2026, 1, 1), days=1, slots=["LUNCH"], servings=1,
                                      target_daily_kcal=input_kcal, target_daily_protein_g=input_protein, breakfast_self_managed=self_managed,
                                      lunch_style="warm")
    MealPlanProposalService._solve(engine, snapshot, {"scenario_type": "default"}, [], body, [])
    assert captured["target_daily_kcal"] == kcal
    assert captured["target_daily_protein_g"] == protein
    assert captured["lunch_scores"] == [1]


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
async def test_sunday_proposal_only_offers_open_meals_and_rejects_stale_bundle(monkeypatch):
    monday, sunday = date(2026, 12, 7), date(2026, 12, 13)
    recipe_id = uuid4()
    snapshot = _snapshot(recipe_id)
    snapshot.recipes = list(snapshot.recipes_by_id.values())
    engine = SimpleNamespace(categories_map={},
                             ranker=SimpleNamespace(score_candidates=lambda *_: ([1.0], None)))
    now = datetime(2026, 12, 13, 11, 29, tzinfo=UTC)
    proposal = MealPlanProposalService._solve(
        engine, snapshot, {"scenario_type": "custom"}, [],
        MealPlanProposalRequestDTO(starts_on=monday, days=7, slots=["BREAKFAST", "LUNCH", "DINNER"], servings=1),
        [], now=now,
    )
    assert {(item.planned_for, item.meal_slot) for item in proposal.items} == {
        (sunday, MealSlot.LUNCH), (sunday, MealSlot.DINNER),
    }
    monkeypatch.setattr("src.module.meal_plans.meal_plan_time.meal_plan_now",
                        lambda: datetime(2026, 12, 13, 11, 30, tzinfo=UTC))
    async def load_snapshot(_session):
        return snapshot
    monkeypatch.setattr("src.module.meal_plans.meal_plan_proposal_service.get_catalog_snapshot", load_snapshot)
    session = _Session([SimpleNamespace(starts_on=monday, ends_on=sunday), {}, []])
    body = ConfirmProposalRequestDTO(items=[
        dict(recipe_id=recipe_id, planned_for=sunday, meal_slot=slot, servings=1)
        for slot in (MealSlot.DINNER, MealSlot.LUNCH)
    ])
    with pytest.raises(HTTPException) as error:
        await MealPlanProposalService(session).confirm(uuid4(), uuid4(), body)
    assert error.value.status_code == 409 and "already passed" in error.value.detail
    assert not session.added and session.commits == 0 and session.rollbacks == 1


def test_infeasible_proposal_reports_evaluated_recipe_decision():
    engine = SimpleNamespace(categories_map={})
    recipe_id = uuid4()
    snapshot = _snapshot(recipe_id)
    snapshot.recipes = list(snapshot.recipes_by_id.values())
    snapshot.ingredients_by_recipe[str(recipe_id)] = [{"id": "line", "cleaned_name": "dầu mè"}]
    body = MealPlanProposalRequestDTO(starts_on=date(2026, 12, 7), days=1, slots=["LUNCH"], servings=1)
    result = MealPlanProposalService._solve(engine, snapshot, {"allergies": ["sesame"]}, [], body, [])
    assert result.status == "INFEASIBLE" and result.items == []
    assert "ALLERGEN_CHECK_REQUIRED" in result.warnings
    assert result.safety_diagnostic.recipe_id == str(recipe_id)
    decision = result.safety_diagnostic.decisions[0]
    assert (decision.status, decision.ingredient_id) == ("CONFLICT", "line")


@pytest.mark.anyio
async def test_confirmation_reports_changed_restriction_line(monkeypatch):
    recipe_id = uuid4()
    plan = SimpleNamespace(starts_on=date(2026, 12, 7), ends_on=date(2026, 12, 13))
    session = _Session([plan, {"allergies": ["sesame"]}, []])
    snapshot = _snapshot(recipe_id)
    snapshot.ingredients_by_recipe[str(recipe_id)] = [{"id": "sauce", "cleaned_name": "dầu mè"}]
    async def load_snapshot(_session):
        return snapshot
    monkeypatch.setattr("src.module.meal_plans.meal_plan_proposal_service.get_catalog_snapshot", load_snapshot)
    with pytest.raises(HTTPException) as error:
        await MealPlanProposalService(session).confirm(uuid4(), uuid4(), _request(recipe_id))
    assert error.value.status_code == 409
    assert "CONFLICT" in error.value.detail and "sauce" in error.value.detail
    assert session.commits == 0 and session.added == [] and session.rollbacks == 1

@pytest.mark.anyio
async def test_confirmation_does_not_save_a_partial_sodium_estimate(monkeypatch):
    recipe_id = uuid4()
    plan = SimpleNamespace(starts_on=date(2026, 12, 7), ends_on=date(2026, 12, 13))
    session = _Session([plan, {"health_conditions": ["nguoi_cao_huyet_ap"]}, []])
    snapshot = _snapshot(recipe_id)
    snapshot.recipes_by_id[str(recipe_id)].update(sodium_mg_per_serving=0, sodium_mg_coverage=0.5)

    async def load_snapshot(_session):
        return snapshot

    monkeypatch.setattr("src.module.meal_plans.meal_plan_proposal_service.get_catalog_snapshot", load_snapshot)
    with pytest.raises(HTTPException) as error:
        await MealPlanProposalService(session).confirm(uuid4(), uuid4(), _request(recipe_id))
    assert error.value.status_code == 409 and "UNKNOWN" in error.value.detail
    assert session.commits == 0 and session.added == []


@pytest.mark.anyio
async def test_confirmation_rechecks_avoided_ingredient_in_steps(monkeypatch):
    recipe_id = uuid4()
    plan = SimpleNamespace(starts_on=date(2026, 12, 7), ends_on=date(2026, 12, 13))
    session = _Session([plan, {"disliked_ingredients": ["tương ớt"]}, []])
    snapshot = _snapshot(recipe_id)
    snapshot.recipes_by_id[str(recipe_id)]["instructions"] = {
        "steps": [{"text": "Pha sốt với tương ớt."}],
    }

    async def load_snapshot(_session):
        return snapshot

    monkeypatch.setattr("src.module.meal_plans.meal_plan_proposal_service.get_catalog_snapshot", load_snapshot)
    with pytest.raises(HTTPException) as error:
        await MealPlanProposalService(session).confirm(uuid4(), uuid4(), _request(recipe_id))
    assert error.value.status_code == 409
    assert "tương ớt" in error.value.detail
    assert session.commits == 0 and session.added == [] and session.rollbacks == 1



@pytest.mark.anyio
async def test_confirmation_rejects_changed_allergy_without_writes(monkeypatch):
    recipe_id = uuid4()
    plan = SimpleNamespace(starts_on=date(2026, 12, 7), ends_on=date(2026, 12, 13))
    session = _Session([plan, {'allergies': ['peanut']}, []])
    async def load_snapshot(_session):
        snapshot = _snapshot(recipe_id)
        snapshot.ingredients_by_recipe[str(recipe_id)] = [{"cleaned_name": "đậu phộng"}]
        return snapshot
    monkeypatch.setattr('src.module.meal_plans.meal_plan_proposal_service.get_catalog_snapshot', load_snapshot)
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
    monkeypatch.setattr('src.module.meal_plans.meal_plan_proposal_service.get_catalog_snapshot', load_snapshot)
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
@pytest.mark.parametrize("profile", [{}, {"allergies": ["sesame"]}])
async def test_confirmation_commits_all_items_in_one_transaction(monkeypatch, profile):
    first, second = uuid4(), uuid4()
    plan = SimpleNamespace(starts_on=date(2026, 12, 7), ends_on=date(2026, 12, 13))
    session = _Session([plan, profile, []])
    snapshot = _snapshot(first)
    other = _snapshot(second)
    snapshot.recipes_by_id.update(other.recipes_by_id)
    snapshot.ingredients_by_recipe.update(other.ingredients_by_recipe)

    async def load_snapshot(_session):
        return snapshot

    monkeypatch.setattr('src.module.meal_plans.meal_plan_proposal_service.get_catalog_snapshot', load_snapshot)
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
        [record], [needed], [0], [Stock("1", "GRAM", 100, datetime(2030, 1, 1, tzinfo=UTC))],
        date(2026, 12, 7), 1, ["LUNCH"], 2,
    )
    assert status in {"OPTIMAL", "FEASIBLE"}

    session = _Session([SimpleNamespace(starts_on=date(2026, 12, 7),
        ends_on=date(2026, 12, 13)), {}, []])
    async def load_snapshot(_session):
        return snapshot
    monkeypatch.setattr('src.module.meal_plans.meal_plan_proposal_service.get_catalog_snapshot', load_snapshot)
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
    requirements_list = await shopping._project_requirements(uuid4(), plan_id, None)
    requirement = requirements_list[0]
    assert requirement.quantity == 100
    assert requirement.available == 100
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
    today = (now + timedelta(hours=7)).date()

    recipes = [
        {"id": str(uuid4()), "name": f"other-{i}", "default_servings": 1}
        for i in range(64)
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
        expires_at=now + timedelta(hours=7),  # Still fresh at local noon.
    )
    master = SimpleNamespace(source_code="x", name="carrot")
    session = _Session([{}, [(batch, master)], []])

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

    monkeypatch.setattr("src.module.meal_plans.meal_plan_proposal_service.get_catalog_snapshot", load_snapshot)
    monkeypatch.setattr(
        "src.module.meal_plans.meal_plan_proposal_service.engine_for_snapshot",
        lambda snap, model_path=None: Engine(snap, model_path),
    )
    monkeypatch.setattr("src.module.meal_plans.meal_plan_time.meal_plan_now", lambda: now)
    body = MealPlanProposalRequestDTO(starts_on=today, days=1, slots=["LUNCH"], servings=1)
    result = await MealPlanProposalService(session).propose(uuid4(), body)
    assert "CANDIDATES_LIMITED_TO_STRATIFIED_64" in result.warnings
    assert any(str(item.recipe_id) == urgent["id"] for item in result.items)


@pytest.mark.anyio
async def test_propose_normalizes_kg_liter_and_none_expiry(monkeypatch):
    """R10: StockNormalizer handles KG, LITER, and expires_at=None without crashing."""
    from datetime import timedelta

    now = datetime(2026, 1, 1, 4, tzinfo=UTC)
    today = now.date()
    monkeypatch.setattr("src.module.meal_plans.meal_plan_time.meal_plan_now", lambda: now)
    recipe = {"id": str(uuid4()), "name": "Canh", "default_servings": 1}
    snapshot = SimpleNamespace(
        recipes=[recipe],
        ingredients_by_recipe={
            recipe["id"]: [
                {
                    "master_ingredient_code": "1001",
                    "cleaned_name": "thịt gà",
                    "required_quantity": 500,
                    "estimated_weight_g": 500,
                    "unit": "GRAM",
                    "ingredient_role": "core",
                },
                {
                    "master_ingredient_code": "1002",
                    "cleaned_name": "nước dùng",
                    "required_quantity": 500,
                    "estimated_weight_g": 500,
                    "unit": "ML",
                    "ingredient_role": "secondary",
                },
            ]
        },
    )
    batches = [
        (SimpleNamespace(unit=MeasurementUnit.KG, current_quantity=1, expires_at=None), SimpleNamespace(source_code="1001", name="thịt gà")),
        (SimpleNamespace(unit=MeasurementUnit.LITER, current_quantity=1, expires_at=now + timedelta(days=3)), SimpleNamespace(source_code="1002", name="nước dùng")),
    ]
    session = _Session([{}, batches, []])

    async def load_snapshot(_session):
        return snapshot

    class Ranker:
        def score_candidates(self, pantry, candidates, ingredients):
            return [0.5 for _ in candidates], []

    class Engine:
        def __init__(self, _snapshot, model_path=None):
            self.categories_map = {}
            self.ranker = Ranker()

    monkeypatch.setattr("src.module.meal_plans.meal_plan_proposal_service.get_catalog_snapshot", load_snapshot)
    monkeypatch.setattr(
        "src.module.meal_plans.meal_plan_proposal_service.engine_for_snapshot",
        lambda snap, model_path=None: Engine(snap, model_path),
    )
    body = MealPlanProposalRequestDTO(starts_on=today, days=1, slots=["LUNCH"], servings=1)
    result = await MealPlanProposalService(session).propose(uuid4(), body)
    assert result.status in {"OPTIMAL", "FEASIBLE"}
    assert len(result.items) == 1


@pytest.mark.parametrize(("state", "hour", "replacing", "short"), [
    ("PLANNED", 1, False, 1), ("SKIPPED", 1, False, 0), ("COMPLETED", 1, False, 0),
    ("PLANNED", 5, False, 0), ("PLANNED", 1, True, 0),
])
def test_picker_accounts_for_open_reservations_only(state, hour, replacing, short):
    from src.model.enum_model import MealPlanItemStatus
    recipe_id, item_id = uuid4(), uuid4()
    snapshot = _snapshot(recipe_id)
    snapshot.recipes = list(snapshot.recipes_by_id.values())
    engine = SimpleNamespace(categories_map={}, ranker=SimpleNamespace(score_candidates=lambda *_: ([1], None)))
    day = date(2026, 12, 7)
    item = SimpleNamespace(id=item_id, planned_for=day, meal_slot=MealSlot.BREAKFAST,
                           recipe_id=recipe_id, servings=2, status=MealPlanItemStatus(state))
    body = MealPlanProposalRequestDTO(starts_on=day, days=1,
        slots=["BREAKFAST" if replacing else "DINNER"], servings=2,
        slot_choices=True, replacing_item_id=item_id if replacing else None)
    stock = [Stock("1", "GRAM", 150, None)]
    result = MealPlanProposalService._solve(engine, snapshot, {"scenario_type": "custom"},
        stock, body, [], [item], datetime(2026, 12, 7, hour, tzinfo=UTC))
    assert result.items[0].missing_ingredients == short
    assert stock[0].quantity == 150


def test_week_and_picker_respect_saved_weekday_exceptions():
    recipe_id = uuid4()
    snapshot = _snapshot(recipe_id)
    snapshot.recipes = list(snapshot.recipes_by_id.values())
    engine = SimpleNamespace(categories_map={}, ranker=SimpleNamespace(score_candidates=lambda *_: ([1], None)))
    profile = {"scenario_type": "custom", "schedule": {
        "meal_slots": ["LUNCH", "DINNER"], "planned_weekdays": [1, 2],
        "skipped_slots_by_weekday": {"1": ["LUNCH"]}}}
    monday = date(2026, 12, 7)
    body = MealPlanProposalRequestDTO(starts_on=monday, days=3, slots=["BREAKFAST", "LUNCH", "DINNER"], servings=2)
    result = MealPlanProposalService._solve(engine, snapshot, profile, [], body, [])
    assert {(i.planned_for.isoweekday(), i.meal_slot.value) for i in result.items} == {
        (1, "DINNER"), (2, "LUNCH"), (2, "DINNER")}
    picker = body.model_copy(update={"days": 1, "slots": [MealSlot.LUNCH], "slot_choices": True})
    assert not MealPlanProposalService._solve(engine, snapshot, profile, [], picker, []).items


@pytest.mark.parametrize(("slot", "current", "expiry", "missing"), [
    ("BREAKFAST", "2026-12-06T23:00", "2026-12-07T00:00", 1),  # exactly 07:00 VN
    ("BREAKFAST", "2026-12-06T23:00", "2026-12-07T00:01", 0),
    ("BREAKFAST", "2026-12-07T03:00", "2026-12-07T02:59", 1),  # open, already past 07:00
    ("LUNCH", "2026-12-07T03:00", "2026-12-07T05:00", 1),
    ("DINNER", "2026-12-07T03:00", "2026-12-07T16:30", 0),
    ("SNACK", "2026-12-07T03:00", "2026-12-07T16:30", 1),
    ("SNACK", "2026-12-07T03:00", "2026-12-07T17:00", 0),
])
def test_picker_counts_only_required_stock_fresh_at_mealtime(slot, current, expiry, missing):
    recipe_id = uuid4()
    snapshot = _snapshot(recipe_id)
    snapshot.recipes_by_id[str(recipe_id)]["media_url"] = "https://example.org/dish.jpg"
    snapshot.recipes = list(snapshot.recipes_by_id.values())
    base = snapshot.ingredients_by_recipe[str(recipe_id)][0]
    snapshot.ingredients_by_recipe[str(recipe_id)].extend([
        {**base, "master_ingredient_code": "sauce", "is_optional": True},
        {**base, "master_ingredient_code": "spice", "ingredient_role": "seasoning"},
        {**base, "master_ingredient_code": "dip", "ingredient_role": "accompaniment"},
    ])
    request = MealPlanProposalRequestDTO(starts_on=date(2026, 12, 7), days=1,
        slots=[slot], servings=1, slot_choices=True)
    engine = SimpleNamespace(categories_map={}, ranker=SimpleNamespace(score_candidates=lambda *_: ([1], None)))
    stock = [Stock("1", "GRAM", 49, None),
             Stock("1", "GRAM", 1, datetime.fromisoformat(expiry).replace(tzinfo=UTC))]
    result = MealPlanProposalService._solve(engine, snapshot, {"scenario_type": "custom"}, stock,
        request, [], now=datetime.fromisoformat(current).replace(tzinfo=UTC))
    assert [(i.servings, i.missing_ingredients) for i in result.items] == [(1, missing)]
    assert result.items[0].media_url == "https://example.org/dish.jpg"
