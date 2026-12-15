"""Unit tests for AI-backed recommendation orchestration."""

from dataclasses import replace
from datetime import UTC, datetime, timedelta
from decimal import Decimal
from typing import cast
from types import SimpleNamespace
from uuid import UUID, uuid4

import pytest
from sqlalchemy.ext.asyncio import AsyncSession

from AI.catalog.snapshot import CatalogSnapshot
from AI.recommendation.engine import (
    EngineIngredient,
    EngineRankingFeatures,
    EngineRecommendation,
    EngineRescuedItem,
    EngineResult,
    EngineTimings,
    RecommendationEngine,
)
from src.model.enum_model import MeasurementUnit
from src.module.recommendations.recommendation_ai_service import (
    RecommendationAIService,
)
from src.module.recommendations.recommendation_dto import RecommendationRequestDTO

USER_ID = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5b101")
RECIPE_ONE_ID = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5b102")
RECIPE_TWO_ID = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5b103")
UNKNOWN_RECIPE_ID = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5b199")
NOW = datetime(2026, 10, 16, 10, tzinfo=UTC)


def _batch_row(
    quantity: float,
    expires_in: timedelta | None,
    *,
    name: str = "Đùi gà",
    unit: MeasurementUnit = MeasurementUnit.GRAM,
    source_code: str | None = None,
) -> tuple[object, ...]:
    """Build one active-batch query row as `_load_stock` selects it."""
    return (
        uuid4(),
        None,
        name,
        source_code,
        quantity,
        unit,
        None if expires_in is None else NOW + expires_in,
        NOW - timedelta(days=1),
    )


def _empty_result() -> EngineResult:
    return EngineResult(
        status="empty",
        contract_version="2",
        model_version="lgbm-contextual-v3.1.0",
        catalog_revision="catalog-test",
        ranker_model="LightGBM LambdaMART",
        timings=EngineTimings(total_ms=1.0, candidate_ms=1.0, ranker_ms=0.0),
        recommendations=[],
    )


class _Recipe:
    def __init__(self, recipe_id: UUID, name: str) -> None:
        self.id = recipe_id
        self.name = name
        self.media_url = None
        self.estimated_cooking_minutes = 20
        self.default_servings = Decimal(2)
        self.total_calories = Decimal(300)
        self.total_protein_g = Decimal(10)
        self.total_fat_g = Decimal(5)
        self.total_carbs_g = Decimal(30)
        self.total_sugar_g = Decimal(2)
        self.other_nutrients: dict[str, object] = {}


class _Result:
    def __init__(self, value: object) -> None:
        self._value = value

    def scalars(self) -> "_Result":
        return self

    def all(self) -> list[object]:
        return cast(list[object], self._value)

    def scalar_one_or_none(self) -> object:
        return self._value


class _Session:
    def __init__(
        self,
        *,
        recipes: list[_Recipe],
        inventory_expiries: list[object] | None = None,
        user_preferences: dict[str, object] | None = None,
    ) -> None:
        self._values: list[object] = [
            user_preferences if user_preferences is not None else {},
            inventory_expiries or [],
            recipes,
        ]
        self.statements: list[object] = []

    async def execute(self, statement: object) -> _Result:
        self.statements.append(statement)
        return _Result(self._values.pop(0))


class _SequenceSession:
    """Return ordered query results for pantry enrichment tests."""

    def __init__(
        self,
        values: list[object],
        *,
        user_preferences: dict[str, object] | None = None,
    ) -> None:
        self._values: list[object] = [
            user_preferences if user_preferences is not None else {},
            *values,
        ]

    async def execute(self, _statement: object) -> _Result:
        return _Result(self._values.pop(0))


class _FakeEngine:
    def __init__(self, response: EngineResult) -> None:
        self.response = response
        self.requests: list[RecommendationRequestDTO] = []
        self.profile_contexts: list[dict[str, object] | None] = []

    def recommend(
        self,
        request: RecommendationRequestDTO,
        profile_context: dict[str, object] | None = None,
    ) -> EngineResult:
        self.requests.append(request)
        self.profile_contexts.append(profile_context)
        return self.response


def _engine_item(recipe_id: UUID, rank_score: float) -> EngineRecommendation:
    return EngineRecommendation(
        id=recipe_id,
        name="AI display name",
        rank_score=rank_score,
        ranking_features=EngineRankingFeatures(
            core_coverage=0.8,
            core_missing_count=1.0,
            secondary_coverage=0.7,
            shopping_gap_items=1.0,
            rescue_weight_g=300.0,
            nutrition_confidence=0.9,
            kcal_per_serving=450.0,
            protein_per_serving=25.0,
            prep_complexity=3.2,
        ),
        matched_ingredients=[
            EngineIngredient(
                name="Spinach",
                code="4001",
                required_g=300.0,
            )
        ],
        missing_ingredients=[
            EngineIngredient(
                name="Salt",
                code="13001",
                required_g=5.0,
            )
        ],
        optional_ingredients=[
            EngineIngredient(
                name="Pepper",
                code="13002",
                required_g=1.0,
            )
        ],
        rescued_items=["Spinach"],
        status_badge="ready",
    )


@pytest.mark.anyio
async def test_recommendation_uses_user_pantry_and_preserves_ai_order() -> None:
    session = _Session(
        recipes=[
            _Recipe(RECIPE_ONE_ID, "Backend soup"),
            _Recipe(RECIPE_TWO_ID, "Backend salad"),
        ],
        user_preferences={
            "household_size": 2,
            "diet": "balanced",
            "allergies": ["peanut"],
        },
    )
    fake_engine = _FakeEngine(
        EngineResult(
            status="success",
            contract_version="2",
            model_version="lgbm-contextual-v3.1.0",
            catalog_revision="catalog-test",
            ranker_model="LightGBM LambdaMART",
            timings=EngineTimings(
                total_ms=20.1,
                candidate_ms=2.3,
                ranker_ms=4.8,
            ),
            recommendations=[
                _engine_item(RECIPE_TWO_ID, 1.9),
                _engine_item(UNKNOWN_RECIPE_ID, 1.8),
                _engine_item(RECIPE_ONE_ID, 1.7),
            ],
        )
    )
    service = RecommendationAIService(
        cast(AsyncSession, session),
        cast(RecommendationEngine, fake_engine),
    )

    response = await service.recommend(
        USER_ID,
        RecommendationRequestDTO(
            items=[
                {
                    "name": "Spinach",
                    "code": "4001",
                    "quantity_g": 600,
                    "hours_to_expire": 0.5,
                }
            ],
            household_size=2,
            allergies=["peanut"],
        ),
    )

    assert len(fake_engine.requests) == 1
    request = fake_engine.requests[0]
    assert len(request.items) == 1
    assert request.items[0].quantity_g == 600
    assert request.items[0].hours_to_expire == 0.5
    assert request.items[0].code == "4001"
    assert request.household_size == 2
    assert request.allergies == ["peanut"]
    assert [item.recipe_id for item in response.items] == [
        RECIPE_TWO_ID,
        RECIPE_ONE_ID,
    ]
    assert response.items[0].recipe_name == "Backend salad"
    assert response.items[0].rank_score == 1.9
    assert response.items[0].matched_ingredients[0].code == "4001"
    assert response.items[0].missing_ingredients[0].required_g == 5.0
    assert response.items[0].optional_ingredients[0].name == "Pepper"
    assert response.items[0].provider == "SWEEP_FOOD_AI"
    assert response.contract_version == "2"
    assert response.ranker_model == "LightGBM LambdaMART"
    assert response.analysis.is_mock is False
    assert f"UNKNOWN_RECIPE_ID:{UNKNOWN_RECIPE_ID}" in response.warnings
    assert len(session.statements) == 3


@pytest.mark.anyio
async def test_real_engine_service_preserves_scaled_requirements_and_display() -> None:
    recipe_id = str(RECIPE_ONE_ID)
    recipe = {
        "id": recipe_id, "name": "Rau xào", "default_servings": 2,
        "total_calories": 999, "estimated_cooking_minutes": 20,
    }
    rows = [
        {
            "recipe_id": recipe_id, "master_ingredient_name": "Rau",
            "cleaned_name": "rau", "master_ingredient_code": "4001",
            "required_quantity": 0.014, "unit": "KG", "unit_vi": "kg",
            "display_quantity": 0.014, "display_unit": "kg",
            "estimated_weight_g": 14, "ingredient_role": "core",
            "calories": 10, "protein_g": 2, "fat_g": 1, "carbs_g": 3,
        }
        for _ in range(2)
    ]
    rows.append({
        "recipe_id": recipe_id, "master_ingredient_name": "Muối",
        "cleaned_name": "muối", "master_ingredient_code": "13001",
        "required_quantity": 5, "unit": "GRAM", "unit_vi": "g",
        "display_quantity": 5, "display_unit": "g",
        "estimated_weight_g": 5, "ingredient_role": "seasoning",
        "calories": 0, "protein_g": 0, "fat_g": 0, "carbs_g": 0,
    })
    snapshot = CatalogSnapshot(
        recipes=[recipe], recipes_by_id={recipe_id: recipe}, ingredients=rows,
        ingredients_by_recipe={recipe_id: rows}, master_rows=[], master_by_code={},
        master_alias_index={}, revision="test",
    )
    engine = RecommendationEngine(snapshot, model_path="missing-recommendation-model")
    session = _Session(
        recipes=[_Recipe(RECIPE_ONE_ID, "Rau xào")],
        user_preferences={"household_size": 4},
    )
    response = await RecommendationAIService(cast(AsyncSession, session), engine).recommend(
        USER_ID, RecommendationRequestDTO(items=[{"name": "Rau", "code": "4001", "quantity_g": 60}]),
    )
    item = response.model_dump(mode="json")["items"][0]
    assert item["missing_ingredients"][0]["required_g"] == 100
    assert item["status_badge"] != "ready"
    assert item["staple_ingredients"][0]["display"]
    assert item["staple_ingredients"][0]["is_staple"] is True
    assert item["servings"] == 4
    assert item["calories_total"] == 40
    assert item["calories_per_serving"] == 10
    assert item["protein_g"] == 8

    # Unmeasured seasoning makes nutrition unknown, not the stale recipe total.
    rows[-1]["weight_source"] = "vague_portion_fallback"
    rows[-1]["unit_vi"] = "vừa đủ"
    rows[-1]["display_unit"] = "vừa đủ"
    session = _Session(
        recipes=[_Recipe(RECIPE_ONE_ID, "Rau xào")],
        user_preferences={"household_size": 4},
    )
    response = await RecommendationAIService(cast(AsyncSession, session), engine).recommend(
        USER_ID, RecommendationRequestDTO(items=[{"name": "Rau", "code": "4001", "quantity_g": 60}]),
    )
    item = response.model_dump(mode="json")["items"][0]
    assert item["calories_total"] is None
    assert item["calories_per_serving"] is None
    assert item["protein_g"] is None


@pytest.mark.anyio
async def test_empty_pantry_and_empty_ai_result_are_explicit() -> None:
    session = _Session(recipes=[])
    fake_engine = _FakeEngine(
        EngineResult(
            status="empty",
            contract_version="2",
            model_version="lgbm-contextual-v3.1.0",
            catalog_revision="catalog-test",
            ranker_model="LightGBM LambdaMART",
            timings=EngineTimings(
                total_ms=1.0,
                candidate_ms=1.0,
                ranker_ms=0.0,
            ),
            recommendations=[],
        )
    )
    service = RecommendationAIService(
        cast(AsyncSession, session),
        cast(RecommendationEngine, fake_engine),
    )

    response = await service.recommend(
        USER_ID,
        RecommendationRequestDTO(items=[]),
    )

    assert fake_engine.requests[0].items == []
    assert response.items == []
    assert response.analysis.is_mock is False
    assert len(session.statements) == 0


@pytest.mark.anyio
@pytest.mark.parametrize("include_manual", [False, True])
async def test_expired_saved_stock_cannot_seed_candidates(include_manual: bool) -> None:
    session = _Session(recipes=[], inventory_expiries=[
        _batch_row(200, timedelta(days=-1)), _batch_row(100, timedelta(0)),
    ])
    engine = _FakeEngine(_empty_result())
    service = RecommendationAIService(
        cast(AsyncSession, session), cast(RecommendationEngine, engine), clock=lambda: NOW,
    )
    items = [{"name": "Đùi gà", "quantity_g": 300, "hours_to_expire": 72}]
    if include_manual:
        items.append({"name": "Cà chua", "quantity_g": 150})
    response = await service.recommend(USER_ID, RecommendationRequestDTO(items=items))
    expected = [("Cà chua", 150)] if include_manual else []
    assert [(i.name, i.quantity_g) for i in engine.requests[0].items] == expected
    if not include_manual:
        assert "NO_MATCH_AFTER_FILTERS" not in response.warnings


@pytest.mark.anyio
async def test_recommendation_uses_the_earliest_saved_batch_expiry() -> None:
    """The engine receives server-derived urgency instead of a stale client value."""
    now = NOW
    session = _SequenceSession(
        [[_batch_row(600, timedelta(hours=12, minutes=30), name="Spinach")]]
    )
    fake_engine = _FakeEngine(
        EngineResult(
            status="empty",
            contract_version="2",
            model_version="lgbm-contextual-v3.1.0",
            catalog_revision="catalog-test",
            ranker_model="LightGBM LambdaMART",
            timings=EngineTimings(
                total_ms=1.0,
                candidate_ms=1.0,
                ranker_ms=0.0,
            ),
            recommendations=[],
        )
    )
    service = RecommendationAIService(
        cast(AsyncSession, session),
        cast(RecommendationEngine, fake_engine),
        clock=lambda: now,
    )

    response = await service.recommend(
        USER_ID,
        RecommendationRequestDTO(
            items=[
                {
                    "name": "Spinach",
                    "quantity_g": 600,
                    "hours_to_expire": 999,
                }
            ]
        ),
    )

    assert fake_engine.requests[0].items[0].hours_to_expire == 12.5
    assert response.request.items[0].hours_to_expire == 12.5


@pytest.mark.anyio
async def test_batches_of_one_ingredient_reach_the_engine_as_one_item() -> None:
    """Per-batch entries merge into one item carrying the saved total and expiry."""
    session = _SequenceSession(
        [
            [
                _batch_row(200, timedelta(hours=10), source_code="7001"),
                _batch_row(0.2, timedelta(hours=20), unit=MeasurementUnit.KG),
                _batch_row(200, timedelta(hours=72)),
                _batch_row(300, timedelta(hours=-2)),
            ]
        ]
    )
    fake_engine = _FakeEngine(_empty_result())
    service = RecommendationAIService(
        cast(AsyncSession, session),
        cast(RecommendationEngine, fake_engine),
        clock=lambda: NOW,
    )

    await service.recommend(
        USER_ID,
        RecommendationRequestDTO(
            items=[
                {"name": "Đùi gà", "code": "batch-uuid", "quantity_g": 200},
                {"name": "đùi gà", "quantity_g": 200},
                {"name": "Đùi gà", "quantity_g": 200},
            ]
        ),
    )

    items = fake_engine.requests[0].items
    assert len(items) == 1
    assert items[0].quantity_g == 600
    assert items[0].hours_to_expire == 10
    assert items[0].expiring_g == 400
    assert items[0].code == "7001"


@pytest.mark.anyio
@pytest.mark.parametrize("saved_grams", [None, 300])
async def test_duplicate_items_without_grams_preserve_unknown_or_saved_quantity(
    saved_grams: float | None,
) -> None:
    session = _Session(
        recipes=[],
        inventory_expiries=(
            [_batch_row(saved_grams, timedelta(hours=10))]
            if saved_grams is not None else []
        ),
    )
    fake_engine = _FakeEngine(_empty_result())
    service = RecommendationAIService(
        cast(AsyncSession, session),
        cast(RecommendationEngine, fake_engine),
        clock=lambda: NOW,
    )

    response = await service.recommend(
        USER_ID,
        RecommendationRequestDTO(
            items=[{"name": "Đùi gà"}, {"name": "đùi gà", "quantity_g": None}],
        ),
    )

    assert len(response.request.items) == 1
    assert response.request.items[0].quantity_g == saved_grams
    assert fake_engine.requests[0].items[0].quantity_g == saved_grams


@pytest.mark.anyio
async def test_rescued_details_split_the_recipe_need_first_expired_first() -> None:
    """Rescued grams are the part of the need drawn from batches expiring soon."""
    session = _Session(
        recipes=[_Recipe(RECIPE_ONE_ID, "Gà chiên")],
        inventory_expiries=[
            _batch_row(200, timedelta(hours=72)),
            _batch_row(200, timedelta(hours=10)),
            _batch_row(200, timedelta(hours=20)),
        ],
    )
    recommendation = replace(
        _engine_item(RECIPE_ONE_ID, 1.0),
        rescued_items=["Đùi gà", "Đùi gà", "Đùi gà"],
        rescued_requirements=[EngineRescuedItem(name="Đùi gà", required_g=500.0)],
    )
    fake_engine = _FakeEngine(
        replace(_empty_result(), status="success", recommendations=[recommendation])
    )
    service = RecommendationAIService(
        cast(AsyncSession, session),
        cast(RecommendationEngine, fake_engine),
        clock=lambda: NOW,
    )

    response = await service.recommend(
        USER_ID,
        RecommendationRequestDTO(
            items=[{"name": "Đùi gà", "quantity_g": 200}] * 3,
            household_size=4,
        ),
    )

    item = response.items[0]
    assert item.rescued_items == ["Đùi gà"]
    assert len(item.rescued_details) == 1
    detail = item.rescued_details[0]
    assert detail.name == "Đùi gà"
    assert detail.required_g == 500
    assert detail.rescued_g == 400
    assert detail.expiring_g == 400
    assert detail.expires_at == NOW + timedelta(hours=10)


@pytest.mark.anyio
async def test_items_without_saved_stock_keep_client_urgency_for_rescue() -> None:
    """A rescued item absent from inventory uses the request quantity and expiry."""
    session = _Session(recipes=[_Recipe(RECIPE_ONE_ID, "Canh rau")])
    recommendation = replace(
        _engine_item(RECIPE_ONE_ID, 1.0),
        rescued_requirements=[EngineRescuedItem(name="Spinach", required_g=300.0)],
    )
    fake_engine = _FakeEngine(
        replace(_empty_result(), status="success", recommendations=[recommendation])
    )
    service = RecommendationAIService(
        cast(AsyncSession, session),
        cast(RecommendationEngine, fake_engine),
        clock=lambda: NOW,
    )

    response = await service.recommend(
        USER_ID,
        RecommendationRequestDTO(
            items=[
                {"name": "Spinach", "quantity_g": 100, "hours_to_expire": 2},
                {"name": "Spinach", "quantity_g": 200, "hours_to_expire": 200},
            ]
        ),
    )

    detail = response.items[0].rescued_details[0]
    assert detail.rescued_g == 100
    assert detail.expiring_g == 100
    assert detail.expires_at == NOW + timedelta(hours=2)


@pytest.mark.anyio
async def test_unknown_urgent_stock_does_not_report_guessed_rescue_grams() -> None:
    session = _Session(recipes=[_Recipe(RECIPE_ONE_ID, "Canh rau")])
    recommendation = replace(
        _engine_item(RECIPE_ONE_ID, 1.0),
        rescued_requirements=[EngineRescuedItem(name="Spinach", required_g=300.0)],
    )
    fake_engine = _FakeEngine(
        replace(_empty_result(), status="success", recommendations=[recommendation])
    )
    service = RecommendationAIService(
        cast(AsyncSession, session), cast(RecommendationEngine, fake_engine), clock=lambda: NOW,
    )
    response = await service.recommend(
        USER_ID,
        RecommendationRequestDTO(items=[{"name": "Spinach", "hours_to_expire": 6}]),
    )
    assert response.items[0].rescued_details == []


@pytest.mark.anyio
async def test_expired_saved_stock_is_found_through_unambiguous_catalog_alias() -> None:
    session = _Session(
        recipes=[],
        inventory_expiries=[_batch_row(300, timedelta(hours=-1), name="bí đao (bí xanh)", source_code="42")],
    )
    engine = _FakeEngine(_empty_result())
    engine.snapshot = SimpleNamespace(
        master_alias_index={"bí xanh": ("42",)},
        master_by_code={"42": {"id": "master-42"}},
    )
    service = RecommendationAIService(
        cast(AsyncSession, session), cast(RecommendationEngine, engine), clock=lambda: NOW,
    )
    response = await service.recommend(
        USER_ID,
        RecommendationRequestDTO(items=[{"name": "bí xanh", "quantity_g": 300}]),
    )
    assert response.request.items == []


class _EngineRecommendationWithFitReasons(EngineRecommendation):
    """Simulate the upcoming AI EngineRecommendation carrying `fit_reasons`."""

    fit_reasons: list[str]

    def __init__(self, base: EngineRecommendation, fit_reasons: list[str]) -> None:
        super().__init__(
            id=base.id,
            name=base.name,
            rank_score=base.rank_score,
            ranking_features=base.ranking_features,
            matched_ingredients=base.matched_ingredients,
            missing_ingredients=base.missing_ingredients,
            optional_ingredients=base.optional_ingredients,
            rescued_items=base.rescued_items,
            status_badge=base.status_badge,
            rescued_requirements=base.rescued_requirements,
        )
        object.__setattr__(self, "fit_reasons", fit_reasons)


@pytest.mark.anyio
async def test_recommendation_overrides_client_filters_with_user_nutrition_profile() -> (
    None
):
    """Backend reads authoritative preferences from DB and forwards fit_reasons."""
    session = _Session(
        recipes=[_Recipe(RECIPE_ONE_ID, "Đậu phụ sốt cà chua")],
        user_preferences={
            "household_size": 3,
            "diet": "vegetarian",
            "health_conditions": ["nguoi_cao_huyet_ap", "nguoi_tieu_duong"],
            "allergies": ["shellfish", "peanut"],
            "disliked_ingredients": ["rau mùi"],
        },
    )
    ai_item = _EngineRecommendationWithFitReasons(
        _engine_item(RECIPE_ONE_ID, 2.4),
        fit_reasons=[
            "Món ăn chay",
            "Ít muối, hợp người cao huyết áp",
            "Không có hải sản có vỏ",
        ],
    )
    fake_engine = _FakeEngine(
        replace(_empty_result(), status="success", recommendations=[ai_item])
    )
    service = RecommendationAIService(
        cast(AsyncSession, session),
        cast(RecommendationEngine, fake_engine),
        clock=lambda: NOW,
    )

    response = await service.recommend(
        USER_ID,
        RecommendationRequestDTO(
            items=[{"name": "Đậu phụ", "quantity_g": 300}],
            household_size=9,
            scenario_type="breakfast",
            dietary_restrictions=["high_protein"],
            allergies=[],
            disliked_ingredients=[],
        ),
    )

    forwarded = fake_engine.requests[0]
    assert forwarded.household_size == 3.0
    assert forwarded.diet == "vegetarian"
    assert forwarded.scenario_types == [
        "an_chay",
        "nguoi_cao_huyet_ap",
        "nguoi_tieu_duong",
    ]
    assert forwarded.scenario_type == "an_chay"
    assert forwarded.dietary_restrictions == ["vegetarian"]
    assert forwarded.allergies == ["shellfish", "peanut"]
    assert "ALLERGEN_CHECK_REQUIRED" in response.warnings
    assert forwarded.disliked_ingredients == ["rau mùi"]
    assert response.items[0].fit_reasons == [
        "Món ăn chay",
        "Ít muối, hợp người cao huyết áp",
        "Không có hải sản có vỏ",
    ]


@pytest.mark.anyio
async def test_empty_result_with_non_empty_pantry_emits_filter_warning() -> None:
    """When hard filters eliminate all candidates, BE surfaces a clear warning."""
    session = _Session(
        recipes=[],
        user_preferences={"diet": "vegetarian", "allergies": ["soy"]},
    )
    fake_engine = _FakeEngine(
        replace(
            _empty_result(),
            status="empty",
            message="Không tìm thấy món phù hợp với hồ sơ dinh dưỡng hiện tại.",
            empty_reason="filtered",
            safety_diagnostic={
                "recipe_id": "recipe-1",
                "decisions": [{
                    "restriction_type": "allergy", "restriction": "soy",
                    "status": "UNKNOWN", "reason": "Chưa có bằng chứng",
                }],
            },
        )
    )
    service = RecommendationAIService(
        cast(AsyncSession, session),
        cast(RecommendationEngine, fake_engine),
        clock=lambda: NOW,
    )

    response = await service.recommend(
        USER_ID,
        RecommendationRequestDTO(items=[{"name": "Thịt bò", "quantity_g": 300}]),
    )

    assert response.items == []
    assert "NO_MATCH_AFTER_FILTERS" in response.warnings
    assert response.safety_diagnostic.recipe_id == "recipe-1"
    assert response.safety_diagnostic.decisions[0].status == "UNKNOWN"
    assert (
        response.analysis.summary
        == "Không tìm thấy món phù hợp với hồ sơ dinh dưỡng hiện tại."
    )


@pytest.mark.anyio
async def test_unmatched_pantry_is_not_reported_as_filtered() -> None:
    session = _Session(recipes=[])
    engine = _FakeEngine(replace(_empty_result(), empty_reason="no_candidates"))
    service = RecommendationAIService(
        cast(AsyncSession, session), cast(RecommendationEngine, engine), clock=lambda: NOW,
    )
    response = await service.recommend(
        USER_ID, RecommendationRequestDTO(items=[{"name": "unknown", "quantity_g": 100}]),
    )
    assert "NO_CANDIDATE_MATCH" in response.warnings
    assert "NO_MATCH_AFTER_FILTERS" not in response.warnings


@pytest.mark.anyio
@pytest.mark.parametrize(
    ("field", "value"),
    [
        ("allergies", ["peanut", "unknown_allergy"]),
        ("allergies", [None]),
        ("allergies", None),
        ("health_conditions", ["nguoi_tieu_duong", "unknown_condition"]),
        ("health_conditions", "not-a-list"),
    ],
)
async def test_invalid_stored_safety_profile_is_forwarded_and_reported(
    field: str, value: object
) -> None:
    from src.module.user.nutrition_profile import INVALID_STORED_SAFETY_VALUE

    preferences = {field: value, "diet": "vegetarian"}
    session = _Session(recipes=[], user_preferences=preferences)
    fake_engine = _FakeEngine(_empty_result())
    service = RecommendationAIService(
        cast(AsyncSession, session), cast(RecommendationEngine, fake_engine), clock=lambda: NOW
    )
    response = await service.recommend(
        USER_ID, RecommendationRequestDTO(items=[{"name": "Đậu phụ", "quantity_g": 300}])
    )
    forwarded = fake_engine.requests[0]
    values = forwarded.allergies if field == "allergies" else forwarded.scenario_types
    assert INVALID_STORED_SAFETY_VALUE in values
    assert "INVALID_STORED_SAFETY_PROFILE" in response.warnings
    assert preferences[field] == value
    assert forwarded.diet == "vegetarian"


@pytest.mark.anyio
async def test_invalid_stored_diet_is_not_treated_as_balanced() -> None:
    from src.module.user.nutrition_profile import INVALID_STORED_SAFETY_VALUE

    session = _Session(recipes=[], user_preferences={"diet": "unrecognized"})
    fake_engine = _FakeEngine(_empty_result())
    service = RecommendationAIService(
        cast(AsyncSession, session), cast(RecommendationEngine, fake_engine), clock=lambda: NOW
    )
    response = await service.recommend(
        USER_ID, RecommendationRequestDTO(items=[{"name": "Đậu phụ", "quantity_g": 300}])
    )
    assert fake_engine.requests[0].diet == INVALID_STORED_SAFETY_VALUE
    assert "INVALID_STORED_SAFETY_PROFILE" in response.warnings
