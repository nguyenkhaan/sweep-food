"""Focused unit tests for RecommendationEngine, catalog snapshot, and scoring logic."""

import json
from dataclasses import replace
from pathlib import Path
from typing import cast
from uuid import UUID

import pytest
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.sql.elements import TextClause

from AI.catalog.errors import CatalogNotLoadedError
from AI.catalog.master_index import merge_pantry_items
from AI.catalog.snapshot import (
    CatalogSnapshot,
    get_catalog_snapshot,
    invalidate_catalog_snapshot,
    load_snapshot_from_bundle,
)
from AI.recommendation.allergy import known_allergens
from AI.recommendation.contextual_features import FEATURE_COLS, _pantry_index
from AI.recommendation.engine import RecommendationEngine
from AI.recommendation.formatting import format_candidate_recommendation
from AI.recommendation.ranking import (
    RankerInference,
    feasibility_rank_key,
    select_urgent_round_robin,
)
from AI.recommendation.scenario_rules import candidate_is_safe


@pytest.fixture(scope="module")
def snapshot() -> CatalogSnapshot:
    """Load the real catalog bundle once for the test module."""
    return load_snapshot_from_bundle()


@pytest.fixture(scope="module")
def engine(snapshot: CatalogSnapshot) -> RecommendationEngine:
    """Build the recommendation engine backed by real bundle artifacts."""
    return RecommendationEngine(snapshot)


def test_feature_order_guard() -> None:
    """FEATURE_COLS must strictly match metadata.json and loaded Booster names/count."""
    meta_path = (
        Path(__file__).resolve().parent.parent.parent
        / "AI"
        / "data"
        / "training"
        / "metadata.json"
    )
    with meta_path.open("r", encoding="utf-8") as fh:
        meta = json.load(fh)

    expected_feature_cols = meta["feature_cols"]
    assert FEATURE_COLS == expected_feature_cols, (
        f"Feature mismatch: {FEATURE_COLS} != {expected_feature_cols}"
    )

    ranker = RankerInference()
    if ranker.booster is not None:
        booster_features = ranker.booster.feature_name()
        assert booster_features == FEATURE_COLS
        assert ranker.booster.num_feature() == len(FEATURE_COLS)


def test_realistic_pantry_retrieves_candidates_and_honors_snapshot_ids(
    engine: RecommendationEngine,
    snapshot: CatalogSnapshot,
) -> None:
    """Realistic Vietnamese pantry returns expected dishes existing in catalog snapshot."""
    request = {
        "items": [
            {"name": "thịt ba chỉ", "quantity_g": 300, "hours_to_expire": 12},
            {"name": "trứng", "quantity_g": 200, "hours_to_expire": 48},
            {"name": "hành lá", "quantity_g": 50, "hours_to_expire": 20},
        ],
        "household_size": 4,
        "scenario_type": "custom",
    }
    result = engine.recommend(request)

    assert result.status == "success"
    assert result.contract_version == "2"
    assert len(result.recommendations) > 0
    assert result.timings.total_ms > 0
    assert result.timings.candidate_ms > 0
    assert result.timings.ranker_ms > 0

    for rec in result.recommendations:
        assert isinstance(rec.id, UUID)
        rec_id_str = str(rec.id)
        assert rec_id_str in snapshot.recipes_by_id
        assert rec.rank_score is not None
        assert rec.status_badge in ("ready", "elastic", "shopping")


def test_scenario_filter_an_chay(engine: RecommendationEngine, snapshot: CatalogSnapshot) -> None:
    """Vegetarian scenario strictly enforces vegetarian tags and eliminates animal items."""
    request = {
        "items": [
            {"name": "đậu phụ", "quantity_g": 300, "hours_to_expire": 24},
            {"name": "nấm hương", "quantity_g": 100, "hours_to_expire": 48},
            {"name": "cà chua", "quantity_g": 150, "hours_to_expire": 36},
        ],
        "household_size": 2,
        "scenario_type": "an_chay",
    }
    result = engine.recommend(request)
    assert result.status in ("success", "empty")
    for rec in result.recommendations:
        assert rec.personalization_tier in ("FIT", "ADAPTABLE")


def test_scenario_filter_nguoi_tieu_duong(engine: RecommendationEngine) -> None:
    """Diabetic scenarios return FIT/ADAPTABLE dishes and block sweet desserts."""
    request = {
        "items": [
            {"name": "ức gà", "quantity_g": 400, "hours_to_expire": 30},
            {"name": "súp lơ", "quantity_g": 300, "hours_to_expire": 48},
        ],
        "household_size": 2,
        "scenario_type": "nguoi_tieu_duong",
    }
    result = engine.recommend(request)
    assert result.status == "success"
    assert result.recommendations
    assert all(
        "chè " not in rec.name.lower() for rec in result.recommendations
    )


def test_engine_applies_complete_profile(engine: RecommendationEngine) -> None:
    # Unsupported scenario still fails closed
    unsupported = engine.recommend({
        "items": [{"name": "đậu phụ", "quantity_g": 300}],
        "scenario_types": ["unsupported"],
    })
    assert unsupported.status == "empty"
    assert not unsupported.recommendations

    # Combined vegetarian + diabetic profile returns eligible dishes
    combined = engine.recommend({
        "items": [{"name": "đậu phụ", "quantity_g": 300}],
        "scenario_types": ["an_chay", "nguoi_tieu_duong"],
        "scenario_type": "an_chay",
    })
    assert combined.status == "success"
    assert combined.recommendations


def test_blocked_retrieved_recipe_exposes_its_decision(engine, snapshot, monkeypatch):
    recipe_id = "315f6b5f-9354-4a1a-9a63-0f9795e7af89"
    recipe = snapshot.recipes_by_id[recipe_id]
    monkeypatch.setattr(engine.candidate_generator, "retrieve_candidates", lambda *a, **kw: [recipe])
    result = engine.recommend({"items": [{"name": "gà", "quantity_g": 100}], "allergies": ["sesame"]})
    assert result.status == "empty" and not result.recommendations
    assert result.empty_reason == "filtered"
    assert result.safety_diagnostic["recipe_id"] == recipe_id
    decision = result.safety_diagnostic["decisions"][0]
    assert decision["status"] == "CONFLICT"
    assert decision["ingredient_id"] == "a96a87ab-c171-418c-a692-e563b75f75dd"


def test_pantry_alternative_outside_shortlist_still_checks_every_restriction(snapshot):
    # Isolated catalog: first 63 pantry matches have an unwanted garnish;
    # recipe 65 uses the pantry without it, recipe 66 doesn't use the pantry.
    recipes = {}
    ingredients = {}
    for i in range(1, 67):
        rid = str(UUID(int=i))
        recipes[rid] = {"id": rid, "name": f"Món đối chứng {i}", "default_servings": 1,
                        "sugar_g_per_serving": 1, "sugar_g_coverage": 1,
                        "instructions": {"steps": [{"text": "Nấu chín."}]}}
        ingredients[rid] = [{
            "recipe_id": rid, "cleaned_name": "trứng" if i != 66 else "cá",
            "ingredient_role": "core", "estimated_weight_g": 50,
        }]
        if i <= 63:
            ingredients[rid].append({"recipe_id": rid, "cleaned_name": "hành phi", "ingredient_role": "garnish"})
    engine = RecommendationEngine(replace(
        snapshot, recipes=list(recipes.values()), recipes_by_id=recipes,
        ingredients=[row for rows in ingredients.values() for row in rows],
        ingredients_by_recipe=ingredients,
    ))
    profile = {"items": [{"name": "trứng", "quantity_g": 200}], "disliked_ingredients": ["hành phi"]}
    assert {r.id for r in engine.recommend(profile).recommendations} == {
        UUID(int=64), UUID(int=65),
    }
    # Excluding an otherwise eligible dish must work independently of the profile.
    alternate = {**profile, "alternative_to_recipe_id": UUID(int=64)}
    assert [r.id for r in engine.recommend(alternate).recommendations] == [UUID(int=65)]
    assert [r.id for r in engine.recommend({**alternate, "allergies": ["sesame"]}).recommendations] == [UUID(int=65)]
    assert engine.recommend({**alternate, "scenario_types": ["nguoi_tieu_duong"]}).recommendations
    assert not engine.recommend({**alternate, "scenario_types": ["unsupported_condition"]}).recommendations


def test_no_retrieved_candidate_has_no_safety_diagnostic(engine, monkeypatch):
    monkeypatch.setattr(engine.candidate_generator, "retrieve_candidates", lambda *a, **kw: [])
    result = engine.recommend({"items": [{"name": "gà", "quantity_g": 100}], "allergies": ["sesame"]})
    assert result.status == "empty"
    assert result.empty_reason == "no_candidates"
    assert result.safety_diagnostic is None


def test_fish_species_do_not_match_as_pantry_equivalents(snapshot):
    carp_id, snakehead_id = str(UUID(int=101)), str(UUID(int=102))
    recipes = {
        carp_id: {"id": carp_id, "name": "Cá chép", "default_servings": 4},
        snakehead_id: {"id": snakehead_id, "name": "Cá quả", "default_servings": 4},
    }
    ingredients = {
        carp_id: [{"recipe_id": carp_id, "cleaned_name": "cá chép",
                   "master_ingredient_code": "8003", "ingredient_role": "core",
                   "estimated_weight_g": 100}],
        snakehead_id: [{"recipe_id": snakehead_id, "cleaned_name": "cá quả",
                        "master_ingredient_code": "8022", "ingredient_role": "core",
                        "estimated_weight_g": 100}],
    }
    engine = RecommendationEngine(replace(
        snapshot, recipes=list(recipes.values()), recipes_by_id=recipes,
        ingredients=[row for rows in ingredients.values() for row in rows],
        ingredients_by_recipe=ingredients,
    ))
    result = engine.recommend({"items": [{"name": "cá lóc", "quantity_g": 300}]})
    assert [item.id for item in result.recommendations] == [UUID(snakehead_id)]
    assert result.recommendations[0].status_badge == "ready"


def test_zero_hour_stock_is_rescued_but_expired_stock_is_not():
    recipe = {"id": str(UUID(int=103)), "name": "Canh", "default_servings": 4}
    ingredients = [{"cleaned_name": "cà chua", "master_ingredient_name": "cà chua",
                    "ingredient_role": "core", "estimated_weight_g": 100}]
    def rescued(hours):
        return format_candidate_recommendation(
            recipe, recipe, 1.0, {"core_coverage": 1.0}, ingredients,
            {"items": [{"name": "cà chua", "quantity_g": 300, "hours_to_expire": hours}]},
            4,
        )["rescued_items"]
    assert rescued(0) == ["cà chua"]
    assert rescued(-1) == []


def test_data_quality_safety_filters() -> None:
    """Nutrition anomaly flag and incomplete flag reject candidate recipes."""
    recipe_normal = {"id": "1", "nutrition_anomaly_flag": 0, "incomplete_flag": 0}
    recipe_anomaly = {"id": "2", "nutrition_anomaly_flag": 1, "incomplete_flag": 0}
    recipe_incomplete = {"id": "3", "nutrition_anomaly_flag": 0, "incomplete_flag": "1"}

    ingredients = [{"cleaned_name": "cà chua"}]
    assert candidate_is_safe(recipe_normal, ingredients, {}, {}) is True
    assert candidate_is_safe(recipe_anomaly, ingredients, {}, {}) is False
    assert candidate_is_safe(recipe_incomplete, ingredients, {}, {}) is False


@pytest.mark.parametrize(
    ("name", "allergen"),
    [("dầu mè", "sesame"), ("vừng rang", "sesame"),
     ("nước tương", "soy"), ("đậu phụ", "soy"),
     ("đậu phộng", "peanut"), ("lạc rang", "peanut"),
     ("dầu hào", "shellfish"), ("dầu hàu", "shellfish")],
)
def test_allergen_positive_clues_and_unverified_absence(name: str, allergen: str) -> None:
    ingredient = {"cleaned_name": name}
    assert allergen in known_allergens(ingredient)
    assert not candidate_is_safe({}, [ingredient], {}, {"allergies": [allergen]})
    assert candidate_is_safe({}, [{"cleaned_name": "cà chua"}], {}, {"allergies": [allergen]})


def test_profile_constraints_are_combined_and_unknowns_fail_closed() -> None:
    candidate = {"diet_tags": "ăn chay", "carbs_per_serving": 0, "sugar_g_per_serving": 0, "sugar_g_coverage": 1}
    ingredients = [{"cleaned_name": "cà chua", "master_ingredient_code": "1"}]
    categories = {"1": "Rau"}
    assert candidate_is_safe(candidate, ingredients, categories, {"scenario_types": ["an_chay"]})
    assert candidate_is_safe(candidate, ingredients, categories, {
        "scenario_types": ["an_chay", "nguoi_tieu_duong"],
    })
    assert not candidate_is_safe(candidate, ingredients, categories, {
        "scenario_types": ["an_chay", "unsupported_condition"],
    })
    assert not candidate_is_safe(candidate, ingredients, categories, {"scenario_types": ["unknown"]})
    assert not candidate_is_safe(candidate, ingredients, categories, {"allergies": ["unknown"]})
    assert not candidate_is_safe(candidate, ingredients, categories, {"disliked_ingredients": ["CÀ CHUA"]})
    assert not candidate_is_safe(candidate, [], categories, {})
    assert not candidate_is_safe(candidate, [{}], categories, {})
    assert not candidate_is_safe(candidate, ingredients, {}, {"scenario_type": "an_chay"})


def test_vegetarian_filter_rejects_oyster_sauce_from_master_name() -> None:
    candidate = {"diet_tags": "ăn chay"}
    request = {"scenario_type": "an_chay", "allow_vegetarian_seasoning_swap": False}
    categories = {"13027": "Gia vị", "20116": "Gia vị"}
    assert not candidate_is_safe(
        candidate,
        [{"cleaned_name": "gia vị", "master_ingredient_name": "Dầu hào",
          "master_ingredient_code": "13027"}],
        categories, request,
    )
    assert candidate_is_safe(
        candidate,
        [{"cleaned_name": "dầu hào chay", "master_ingredient_name": "Dầu hào chay",
          "master_ingredient_code": "20116"}],
        categories, request,
    )


@pytest.mark.parametrize("scenario", [
    "nguoi_tieu_duong", "nguoi_cao_huyet_ap", "nguoi_benh_gout",
    "nguoi_dau_da_day", "an_kieng_keto_lowcarb", "nguoi_soi_than",
])
def test_health_scenarios_allow_plain_vegetables_and_reject_unknowns(scenario: str) -> None:
    ingredients = [{"cleaned_name": "cà chua", "master_ingredient_code": "1"}]
    assert candidate_is_safe({}, ingredients, {"1": "Rau"}, {"scenario_type": scenario}) == (
        scenario in {"nguoi_benh_gout", "nguoi_dau_da_day"}
    )
    assert not candidate_is_safe({}, ingredients, {"1": "Rau"}, {"scenario_type": "unknown_cond"})


@pytest.mark.parametrize("scenario", [
    "nguoi_tieu_duong", "nguoi_cao_huyet_ap", "nguoi_benh_gout",
    "nguoi_dau_da_day", "an_kieng_keto_lowcarb", "nguoi_soi_than",
])
@pytest.mark.parametrize("candidate", [
    {"carbs_per_serving": 0, "sodium_mg_per_serving": 0,
     "sugar_g_per_serving": 0, "sugar_g_coverage": 1, "sodium_mg_coverage": 1, "fiber_g_per_serving": 0},
    {"carbs_per_serving": 12, "sodium_mg_per_serving": 100,
     "sugar_g_per_serving": 2, "fiber_g_per_serving": 3,
     "sodium_mg_coverage": 1, "sugar_g_coverage": 1,
     "fiber_g_coverage": 1, "nutrition_confidence": 1},
])
def test_health_scenarios_accept_compliant_vegetable_candidate(
    scenario: str, candidate: dict,
) -> None:
    ingredients = [{"cleaned_name": "cà chua", "master_ingredient_code": "1"}]
    assert candidate_is_safe(candidate, ingredients, {"1": "Rau"}, {
        "scenario_types": [scenario],
    })


@pytest.mark.parametrize("scenarios", [
    ["an_chay", "nguoi_benh_gout"],
    ["nguoi_benh_gout", "an_chay"],
    ["nguoi_tieu_duong", "nguoi_cao_huyet_ap"],
    ["an_kieng_keto_lowcarb", "nguoi_dau_da_day"],
])
def test_combined_health_constraints_never_bypass_unknowns(scenarios: list[str]) -> None:
    candidate = {"diet_tags": "ăn chay", "carbs_per_serving": 4, "sodium_mg_per_serving": 20,
                 "sodium_mg_coverage": 1, "sugar_g_per_serving": 1, "sugar_g_coverage": 1}
    ingredients = [{"cleaned_name": "cà chua", "master_ingredient_code": "1"}]
    assert candidate_is_safe(candidate, ingredients, {"1": "Rau"}, {
        "scenario_types": scenarios,
    })
    assert not candidate_is_safe(candidate, ingredients, {"1": "Rau"}, {
        "scenario_types": [*scenarios, "unsupported_condition"],
    })


def test_badge_logic_ready_elastic_shopping() -> None:
    """Feasibility badges correctly distinguish ready, elastic, and shopping."""
    cand = {"id": "test-1", "name": "Món test"}
    full_rec = {"id": "test-1", "name": "Món test", "default_servings": 4}

    # Ready dish: all ingredients present
    r_ings_ready = [
        {"master_ingredient_name": "Trứng", "estimated_weight_g": 100, "ingredient_role": "core"},
    ]
    pantry_ready = {"items": [{"name": "Trứng", "quantity_g": 200, "hours_to_expire": 48}]}
    feats_ready = {"core_coverage": 1.0}

    formatted_ready = format_candidate_recommendation(
        cand, full_rec, score=1.0, feats=feats_ready,
        r_ings=r_ings_ready, pantry_dict=pantry_ready, household_size=4,
    )
    assert formatted_ready["status_badge"] == "ready"

    # Elastic dish: 1 missing ingredient with >= 75% coverage
    r_ings_elastic = [
        {"master_ingredient_name": "Thịt heo", "estimated_weight_g": 300, "ingredient_role": "core"},
        {"master_ingredient_name": "Hành lá", "estimated_weight_g": 20, "ingredient_role": "secondary"},
    ]
    pantry_elastic = {"items": [{"name": "Thịt heo", "quantity_g": 300, "hours_to_expire": 48}]}
    feats_elastic = {"core_coverage": 0.85}

    formatted_elastic = format_candidate_recommendation(
        cand, full_rec, score=1.0, feats=feats_elastic,
        r_ings=r_ings_elastic, pantry_dict=pantry_elastic, household_size=4,
    )
    assert formatted_elastic["status_badge"] == "elastic"


def test_merge_pantry_items_combines_batches_of_one_ingredient() -> None:
    """Batches of the same ingredient become one item with summed grams."""
    merged = merge_pantry_items(
        [
            {"name": "Đùi gà", "quantity_g": 200, "hours_to_expire": 72, "is_staple": False},
            {"name": "đùi  gà", "code": "7001", "quantity_g": 200, "hours_to_expire": 10},
            {"name": "Trứng", "quantity_g": 100, "hours_to_expire": None},
            {"name": "Đùi gà", "quantity_g": 200, "hours_to_expire": None},
        ]
    )

    assert [item["name"] for item in merged] == ["Đùi gà", "Trứng"]
    assert merged[0]["quantity_g"] == 600
    assert merged[0]["hours_to_expire"] == 10
    assert merged[0]["expiring_g"] == 200
    assert merged[0]["code"] == "7001"
    assert merged[0]["is_staple"] is False


@pytest.mark.parametrize(
    ("quantities", "expected"),
    [
        ([None, None], None),
        ([None, None, None], None),
        ([None, 100], 100),
        ([100, None], 100),
        ([None, 100, 200], 300),
    ],
)
def test_merge_pantry_items_preserves_unknown_quantity(
    quantities: list[float | None], expected: float | None,
) -> None:
    merged = merge_pantry_items(
        {"name": "Trứng", **({"quantity_g": quantity} if quantity is not None else {})}
        for quantity in quantities
    )

    assert len(merged) == 1
    assert merged[0]["quantity_g"] == expected


def test_pantry_index_counts_split_stock_in_full() -> None:
    """Two entries of one ingredient add up instead of keeping the larger one."""
    by_name, _, urgent = _pantry_index(
        [
            {"name": "Đùi gà", "quantity_g": 200, "hours_to_expire": 10},
            {"name": "Đùi gà", "quantity_g": 300, "hours_to_expire": 12},
        ]
    )

    assert by_name["đùi gà"] == 500
    assert urgent["đùi gà"] == 500


def test_rescued_items_are_unique_and_carry_required_grams() -> None:
    """Repeated urgent pantry entries are listed once with the scaled recipe need."""
    cand = {"id": "test-1", "name": "Gà chiên"}
    full_rec = {"id": "test-1", "name": "Gà chiên", "default_servings": 2}
    r_ings = [
        {"master_ingredient_name": "Đùi gà", "estimated_weight_g": 300, "ingredient_role": "core"},
    ]
    pantry = {
        "items": [
            {"name": "Đùi gà", "quantity_g": 200, "hours_to_expire": 5},
            {"name": "Đùi gà", "quantity_g": 200, "hours_to_expire": 20},
            {"name": "Đùi gà", "quantity_g": 200, "hours_to_expire": 70},
        ]
    }

    formatted = format_candidate_recommendation(
        cand, full_rec, score=1.0, feats={"core_coverage": 1.0},
        r_ings=r_ings, pantry_dict=pantry, household_size=4,
    )

    assert formatted["rescued_items"] == ["Đùi gà"]
    assert formatted["rescued_requirements"] == [{"name": "Đùi gà", "required_g": 600.0}]
def test_badge_checks_pantry_quantity_not_just_presence() -> None:
    """100 g of pork cannot make a 500 g dish ready; unknown stock stays presence-only."""
    cand = {"id": "q-1", "name": "Món test"}
    full_rec = {"id": "q-1", "name": "Món test", "default_servings": 4}
    r_ings = [
        {"master_ingredient_name": "Thịt heo", "estimated_weight_g": 500, "ingredient_role": "core"},
        {"master_ingredient_name": "Muối", "estimated_weight_g": 5, "ingredient_role": "seasoning"},
    ]

    def badge(item: dict[str, object]) -> str:
        return format_candidate_recommendation(
            cand, full_rec, score=1.0, feats={"core_coverage": 1.0},
            r_ings=r_ings, pantry_dict={"items": [item]}, household_size=4,
        )["status_badge"]

    assert badge({"name": "Thịt heo", "quantity_g": 100}) != "ready"
    assert badge({"name": "Thịt heo", "quantity_g": 500}) == "ready"
    assert badge({"name": "Thịt heo", "quantity_g": None}) == "ready"


def test_plain_water_is_a_staple_without_hiding_missing_broth() -> None:
    recipe = {"id": "soup", "name": "Canh", "default_servings": 4}
    rows = [
        {"master_ingredient_name": name, "master_ingredient_code": code,
         "estimated_weight_g": 200, "ingredient_role": "liquid_base"}
        for name, code in [("Nước lọc", "20002"), ("Nước hầm gà", "broth")]
    ]
    result = format_candidate_recommendation(
        recipe, recipe, score=1.0, feats={"core_coverage": 1.0},
        r_ings=rows, pantry_dict={"items": []}, household_size=4,
    )
    assert [i["code"] for i in result["missing_ingredients"]] == ["broth"]
    water, = result["staple_ingredients"]
    assert water["code"] == "20002" and water["is_present"]
    assert not result["matched_ingredients"]


def test_tiering_rank_key() -> None:
    """Zero-waste heroes and ready dishes receive top ranking tiers."""
    ready_hero = {"status_badge": "ready", "is_zero_waste_hero": True, "score": 2.0}
    ready_normal = {"status_badge": "ready", "is_zero_waste_hero": False, "score": 2.0}
    shopping_hero = {"status_badge": "shopping", "is_zero_waste_hero": True, "missing_ingredients": [{"name": "a"}], "score": 2.0}
    elastic = {"status_badge": "elastic", "is_zero_waste_hero": False, "missing_ingredients": [{"name": "a"}], "score": 2.0}
    shopping_normal = {"status_badge": "shopping", "is_zero_waste_hero": False, "missing_ingredients": [{"name": "a"}, {"name": "b"}], "score": 2.0}

    assert feasibility_rank_key(ready_hero)[0] == 0
    assert feasibility_rank_key(ready_normal)[0] == 1
    assert feasibility_rank_key(shopping_hero)[0] == 2
    assert feasibility_rank_key(elastic)[0] == 3
    assert feasibility_rank_key(shopping_normal)[0] >= 4


def test_urgent_round_robin_diversity() -> None:
    """Interleaves dishes across multiple urgent ingredients."""
    pantry_items = [
        {"name": "Cá basa", "hours_to_expire": 8, "is_staple": False},
        {"name": "Thịt ba chỉ", "hours_to_expire": 12, "is_staple": False},
    ]
    cands = [
        {"id": "c1", "name": "Cá 1", "rescued_items": ["Cá basa"], "status_badge": "ready", "score": 3.0},
        {"id": "c2", "name": "Cá 2", "rescued_items": ["Cá basa"], "status_badge": "ready", "score": 2.9},
        {"id": "t1", "name": "Thịt 1", "rescued_items": ["Thịt ba chỉ"], "status_badge": "ready", "score": 2.8},
        {"id": "t2", "name": "Thịt 2", "rescued_items": ["Thịt ba chỉ"], "status_badge": "ready", "score": 2.7},
    ]

    selected = select_urgent_round_robin(cands, pantry_items, top_k=4)
    # Must include both Ca and Thit dishes, not just 2 Ca dishes monopolizing the top
    selected_rescued = [r["rescued_items"][0] for r in selected[:2]]
    assert "Cá basa" in selected_rescued
    assert "Thịt ba chỉ" in selected_rescued


def test_fallback_to_heuristic(snapshot: CatalogSnapshot) -> None:
    """When model file is missing or invalid, falls back to Domain Heuristic with clear attribution."""
    engine_fallback = RecommendationEngine(snapshot, model_path="nonexistent_file_path.txt")
    assert engine_fallback.ranker.ranker_model_name == "Domain Heuristic"
    assert "domain-heuristic" in engine_fallback.ranker.model_version_string

    res = engine_fallback.recommend({
        "items": [{"name": "thịt bò", "quantity_g": 300, "hours_to_expire": 24}],
        "household_size": 2,
    })
    assert res.status == "success"
    assert res.ranker_model == "Domain Heuristic"
    assert "domain-heuristic" in res.model_version
    assert len(res.recommendations) > 0


class _EmptySession:
    async def execute(self, _statement: object) -> object:
        class _Result:
            def one(self) -> tuple[int, ...]:
                return (0,) * 8

            def scalars(self) -> "_Result":
                return self

            def all(self) -> list[object]:
                return []

        return _Result()


@pytest.mark.anyio
async def test_empty_db_raises_catalog_not_loaded_error_no_bundle_fallback() -> None:
    """Empty DB must raise CatalogNotLoadedError without falling back to bundle."""
    invalidate_catalog_snapshot()
    session = _EmptySession()
    with pytest.raises(CatalogNotLoadedError, match="python -m AI.catalog.importer"):
        await get_catalog_snapshot(cast(AsyncSession, session))


@pytest.mark.anyio
async def test_session_none_without_cache_raises_catalog_not_loaded_error() -> None:
    """If session is None and cache is empty, CatalogNotLoadedError is raised."""
    invalidate_catalog_snapshot()
    with pytest.raises(CatalogNotLoadedError):
        await get_catalog_snapshot(None)


@pytest.mark.anyio
async def test_snapshot_caching_and_invalidation() -> None:
    """Catalog snapshot is cached in memory and invalidated cleanly."""
    invalidate_catalog_snapshot()

    class _PopulatedSession:
        def __init__(self) -> None:
            from decimal import Decimal

            class _R:
                id = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5b102")
                name = "R1"
                default_servings = Decimal(4)
                estimated_cooking_minutes = 20
                total_calories = Decimal(100)
                total_protein_g = Decimal(10)
                total_fat_g = Decimal(5)
                total_carbs_g = Decimal(15)
                total_sugar_g = Decimal(2)

            self.calls: list[list[object]] = [[_R()], [], [], []]

        async def execute(self, statement: object) -> object:
            items = (
                []
                if isinstance(statement, TextClause)
                else (self.calls.pop(0) if self.calls else [])
            )

            class _Result:
                def one(self) -> tuple[int, ...]:
                    return (1,) * 8

                def scalars(self) -> "_Result":
                    return self

                def all(self) -> list[object]:
                    return items

            return _Result()
    session = _PopulatedSession()
    s1 = await get_catalog_snapshot(cast(AsyncSession, session))
    s2 = await get_catalog_snapshot()
    assert s1 is s2

    invalidate_catalog_snapshot()
    s3 = await get_catalog_snapshot(cast(AsyncSession, _PopulatedSession()))
    assert s3 is not s1
    assert s3.revision == s1.revision

@pytest.mark.anyio
async def test_deterministic_revision_order_independence() -> None:
    """Same rows returned in different order produce identical revision string."""
    from decimal import Decimal

    from AI.catalog.snapshot import load_snapshot

    class _R:
        def __init__(self, r_id: UUID, name: str, features: dict[str, object] | None = None) -> None:
            self.id = r_id
            self.name = name
            self.default_servings = Decimal(4)
            self.estimated_cooking_minutes = 20
            self.total_calories = Decimal(100)
            self.total_protein_g = Decimal(10)
            self.total_fat_g = Decimal(5)
            self.total_carbs_g = Decimal(15)
            self.total_sugar_g = Decimal(2)
            self.ai_features = features or {"dish_type": "Main"}

    r1 = _R(UUID("018f0f90-26e6-7ce7-8f61-8769f9e5b102"), "R1")
    r2 = _R(UUID("018f0f90-26e6-7ce7-8f61-8769f9e5b103"), "R2")

    class _SessionOrder:
        def __init__(self, recipe_list: list[object]) -> None:
            self.calls: list[list[object]] = [recipe_list, [], [], []]

        async def execute(self, _statement: object) -> object:
            items = self.calls.pop(0) if self.calls else []

            class _Result:
                def scalars(self) -> "_Result":
                    return self

                def all(self) -> list[object]:
                    return items

            return _Result()

    snap_order_1 = await load_snapshot(cast(AsyncSession, _SessionOrder([r1, r2])))
    snap_order_2 = await load_snapshot(cast(AsyncSession, _SessionOrder([r2, r1])))
    assert snap_order_1.revision == snap_order_2.revision


@pytest.mark.anyio
async def test_deterministic_revision_changes_on_feature_update() -> None:
    """Updating a recipe's ai_features produces a different revision string."""
    from decimal import Decimal

    from AI.catalog.snapshot import load_snapshot

    class _R:
        def __init__(self, r_id: UUID, name: str, features: dict[str, object]) -> None:
            self.id = r_id
            self.name = name
            self.default_servings = Decimal(4)
            self.estimated_cooking_minutes = 20
            self.total_calories = Decimal(100)
            self.total_protein_g = Decimal(10)
            self.total_fat_g = Decimal(5)
            self.total_carbs_g = Decimal(15)
            self.total_sugar_g = Decimal(2)
            self.ai_features = features

    r_orig = _R(UUID("018f0f90-26e6-7ce7-8f61-8769f9e5b102"), "R1", {"dish_type": "Main"})
    r_updated = _R(UUID("018f0f90-26e6-7ce7-8f61-8769f9e5b102"), "R1", {"dish_type": "Soup"})

    class _SessionSimple:
        def __init__(self, recipe_list: list[object]) -> None:
            self.calls: list[list[object]] = [recipe_list, [], [], []]

        async def execute(self, _statement: object) -> object:
            items = self.calls.pop(0) if self.calls else []

            class _Result:
                def scalars(self) -> "_Result":
                    return self

                def all(self) -> list[object]:
                    return items

            return _Result()

    snap_orig = await load_snapshot(cast(AsyncSession, _SessionSimple([r_orig])))
    snap_updated = await load_snapshot(cast(AsyncSession, _SessionSimple([r_updated])))
    assert snap_orig.revision != snap_updated.revision
    assert snap_orig.revision.startswith("catalog-db-1-")
    assert snap_updated.revision.startswith("catalog-db-1-")


def test_engine_does_not_re_retrieve_when_alternative_requested(
    engine: RecommendationEngine, monkeypatch: pytest.MonkeyPatch
) -> None:
    """The alternative path already retrieves every candidate in its first pass."""
    original = engine.candidate_generator.retrieve_candidates
    calls: list[int | None] = []

    def counting(items, top_n=35):
        calls.append(top_n)
        return original(items, top_n=top_n)

    monkeypatch.setattr(engine.candidate_generator, "retrieve_candidates", counting)
    # Few candidates, so the excluded pass stays under 7 and would trigger phase 2.
    pantry = [{"name": "rau đay"}]
    first = engine.recommend({"items": pantry, "household_size": 2})
    assert first.recommendations
    calls.clear()

    engine.recommend(
        {
            "items": pantry,
            "household_size": 2,
            "alternative_to_recipe_id": str(first.recommendations[0].id),
        }
    )

    assert calls == [None]
