"""Regressions for dietary safety and pantry batch ranking."""

from copy import deepcopy

import pytest

from AI.catalog.master_index import merge_pantry_items
from AI.recommendation.contextual_features import extract_contextual_features
from AI.recommendation.heuristic_baseline import compute_domain_heuristic_score
from AI.recommendation.ingredient_roles import IngredientRole, classify_ingredient_role
from AI.recommendation.quantity_elasticity import compute_quantity_elasticity
from AI.recommendation.scenario_rules import (
    has_animal_ingredients,
    has_gout_forbidden_ingredients,
)


@pytest.mark.parametrize("code", ["13005", "14001"])
def test_seasoning_code_prefix_is_not_shadowed_by_produce(code: str) -> None:
    assert classify_ingredient_role("unrecognized", code) == IngredientRole.STAPLE_SPICE


@pytest.mark.parametrize(
    "name",
    ["đậu phụ nhồi thịt", "nấm xào thịt bò", "món chay có thịt heo"],
)
@pytest.mark.parametrize(
    "field", ["cleaned_name", "raw_text", "master_ingredient_name", "name"]
)
def test_plant_words_do_not_hide_meat(name: str, field: str) -> None:
    assert has_animal_ingredients([{field: name}], {})


@pytest.mark.parametrize(
    "name",
    [
        "đậu phụ",
        "nấm đùi gà",
        "nấm mỡ",
        "nước mắm chay",
        "dầu hào chay",
        "thịt bò chay",
        "đậu gà",
        "tép tỏi",
        "khoai mỡ",
        "xà lách mỡ",
    ],
)
def test_plant_ingredient_names_are_not_mistaken_for_animals(name: str) -> None:
    assert not has_animal_ingredients([{"cleaned_name": name}], {})


@pytest.mark.parametrize(
    "field", ["cleaned_name", "raw_text", "master_ingredient_name", "name"]
)
def test_oyster_sauce_is_animal_even_under_a_non_animal_category(field: str) -> None:
    assert has_animal_ingredients(
        [{field: "dầu hào", "master_ingredient_code": "13027"}], {"13027": "Gia vị"}
    )
    assert has_animal_ingredients([{field: "dầu hào chay và dầu hào"}], {})


def test_authoritative_animal_category_is_not_hidden_by_vegetarian_text() -> None:
    assert has_animal_ingredients(
        [{"cleaned_name": "thịt chay", "master_ingredient_code": "7001"}],
        {"7001": "Thịt và sản phẩm chế biến"},
    )


def test_gout_filter_does_not_skip_mixed_dish_with_vegetarian_word() -> None:
    assert has_gout_forbidden_ingredients(
        [{"cleaned_name": "món chay kèm thịt bò"}], {}
    )
    assert not has_gout_forbidden_ingredients([{"cleaned_name": "thịt bò chay"}], {})


def test_fallback_ranking_adds_batches_and_keeps_earliest_expiry() -> None:
    first = {
        "name": "thịt heo",
        "code": "7001",
        "quantity_g": 200,
        "hours_to_expire": 6,
    }
    second = {
        "name": "thịt heo",
        "code": "7001",
        "quantity_g": 300,
        "hours_to_expire": 120,
    }
    recipe = {"default_servings": 4}
    ingredients = [
        {
            "cleaned_name": "thịt heo",
            "master_ingredient_code": "7001",
            "estimated_weight_g": 500,
        }
    ]
    pantry = {"items": [first, second], "household_size": 4}
    original = deepcopy(pantry)
    combined = {**first, "quantity_g": 500}
    expected = compute_domain_heuristic_score(
        {"items": [combined]}, recipe, ingredients
    )
    assert compute_domain_heuristic_score(pantry, recipe, ingredients) == pytest.approx(
        expected
    )
    assert compute_domain_heuristic_score(
        {"items": [second, first]}, recipe, ingredients
    ) == pytest.approx(expected)
    assert pantry == original


def test_fallback_ranking_merges_same_code_under_different_names() -> None:
    items = [
        {"name": "ba rọi", "code": "7001", "quantity_g": 200, "hours_to_expire": 6},
        {"name": "ba chỉ", "code": "7001", "quantity_g": 300, "hours_to_expire": 120},
    ]
    recipe = {"default_servings": 4}
    ingredients = [
        {
            "cleaned_name": "thịt heo",
            "master_ingredient_code": "7001",
            "estimated_weight_g": 500,
        }
    ]
    expected = compute_domain_heuristic_score(
        {"items": [{**items[0], "quantity_g": 500}]}, recipe, ingredients
    )
    assert compute_domain_heuristic_score(
        {"items": items}, recipe, ingredients
    ) == pytest.approx(expected)


def test_zero_hours_is_urgent_in_fallback_ranking() -> None:
    recipe = {"default_servings": 4}
    ingredients = [
        {
            "cleaned_name": "thịt heo",
            "master_ingredient_code": "7001",
            "estimated_weight_g": 100,
        }
    ]
    item = {"name": "thịt heo", "code": "7001", "quantity_g": 100}
    due_now = compute_domain_heuristic_score(
        {"items": [{**item, "hours_to_expire": 0}]}, recipe, ingredients
    )
    not_urgent = compute_domain_heuristic_score(
        {"items": [{**item, "hours_to_expire": 120}]}, recipe, ingredients
    )
    assert due_now - not_urgent == pytest.approx(0.45)


def test_seasoning_elasticity_has_no_cliff_at_twenty_percent() -> None:
    below = compute_quantity_elasticity(
        19.999, 100, "muối", IngredientRole.STAPLE_SPICE
    )
    boundary = compute_quantity_elasticity(20, 100, "muối", IngredientRole.STAPLE_SPICE)
    assert boundary["elastic_score"] - below["elastic_score"] <= 0.0001


@pytest.mark.parametrize("hours", [0, 6])
def test_rescue_features_match_code_and_count_only_urgent_stock(hours: int) -> None:
    pantry = {
        "items": [
            {
                "name": "ba rọi heo",
                "code": "7018",
                "quantity_g": 50,
                "hours_to_expire": hours,
            },
            {
                "name": "ba rọi heo",
                "code": "7018",
                "quantity_g": 500,
                "hours_to_expire": 120,
            },
        ]
    }
    ingredients = [
        {
            "cleaned_name": "thịt lợn ba chỉ",
            "master_ingredient_code": "7018",
            "estimated_weight_g": 200,
            "ingredient_role": "core",
        }
    ]
    pantry["items"] = merge_pantry_items(pantry["items"])
    features = extract_contextual_features(pantry, {"default_servings": 4}, ingredients * 2)
    assert features["core_coverage"] == 1.0
    assert features["rescue_weight_g"] == 50.0


def test_fallback_urgency_is_not_counted_twice_for_split_recipe_lines() -> None:
    pantry = {
        "items": [
            {
                "name": "thịt heo",
                "code": "7001",
                "quantity_g": 500,
                "hours_to_expire": 6,
            }
        ]
    }
    recipe = {"default_servings": 4}
    ingredient = {
        "cleaned_name": "thịt heo",
        "master_ingredient_code": "7001",
        "estimated_weight_g": 500,
    }
    whole = compute_domain_heuristic_score(pantry, recipe, [ingredient])
    split = compute_domain_heuristic_score(
        pantry,
        recipe,
        [
            {**ingredient, "estimated_weight_g": 200},
            {**ingredient, "estimated_weight_g": 300},
        ],
    )
    assert split == pytest.approx(whole)
