"""Tests for post-LightGBM profile re-ranking (R9) and fit_reasons generation."""

from __future__ import annotations

from AI.recommendation.culinary_adaptations import CulinaryAdaptation
from AI.recommendation.profile_reranker import compute_profile_adjustment


def test_r9_diet_profiles_shift_ranking_and_generate_fit_reasons():
    high_prot_recipe = {
        "calories_per_serving": 420,
        "protein_per_serving": 38,
        "fiber_g_per_serving": 1.0,
        "sodium_mg_per_serving": 500,
        "cooking_method": "Áp chảo",
    }
    low_cal_veg_recipe = {
        "calories_per_serving": 180,
        "protein_per_serving": 10,
        "fiber_g_per_serving": 4.5,
        "sodium_mg_per_serving": 350,
        "cooking_method": "Luộc",
    }
    veg_rows = [
        {"master_ingredient_code": "1", "estimated_weight_g": 200},
        {"master_ingredient_code": "2", "estimated_weight_g": 50},
    ]
    cats = {"1": "Rau, quả, củ dùng làm rau", "2": "Đậu, hạt và sản phẩm chế biến"}

    hp_a, reasons_hp = compute_profile_adjustment(
        high_prot_recipe, [], cats, diet="high_protein"
    )
    hp_b, _ = compute_profile_adjustment(
        low_cal_veg_recipe, veg_rows, cats, diet="high_protein"
    )
    assert hp_a > hp_b
    assert any("Giàu đạm" in r for r in reasons_hp)

    lc_a, _ = compute_profile_adjustment(
        high_prot_recipe, [], cats, diet="low_calorie"
    )
    lc_b, reasons_lc = compute_profile_adjustment(
        low_cal_veg_recipe, veg_rows, cats, diet="low_calorie"
    )
    assert lc_b > lc_a
    assert any("Nhẹ calo" in r for r in reasons_lc)

    mv_a, _ = compute_profile_adjustment(high_prot_recipe, [], cats, diet="more_veg")
    mv_b, reasons_mv = compute_profile_adjustment(
        low_cal_veg_recipe, veg_rows, cats, diet="more_veg"
    )
    assert mv_b > mv_a
    assert any("Nhiều rau xanh" in r for r in reasons_mv)


def test_fit_ranks_above_adaptable_on_tie():
    recipe = {"calories_per_serving": 300, "protein_per_serving": 20}
    fit_delta, _ = compute_profile_adjustment(recipe, [], {}, diet="balanced")
    adapt_delta, adapt_reasons = compute_profile_adjustment(
        recipe,
        [],
        {},
        diet="balanced",
        adaptations=[
            CulinaryAdaptation(
                restriction_type="health_condition",
                restriction="nguoi_tieu_duong",
                action="REDUCE",
                ingredient_name="Đường",
                ingredient_code="11001",
                original_display="Đường 2 mcf",
                suggested_display="Giảm 50%",
                suggested_display_en="Use half the sugar.",
                reason="Giảm đường",
            )
        ],
    )
    assert fit_delta > adapt_delta
    assert any("Gợi ý giảm Đường" in r for r in adapt_reasons)


def test_missing_or_partial_sodium_earns_no_balanced_diet_bonus():
    recipe = {"calories_per_serving": 300, "protein_per_serving": 20}

    def score(**nutrients):
        return compute_profile_adjustment({**recipe, **nutrients}, [], {})[0]

    assert score(sodium_mg_per_serving=0, sodium_mg_coverage=1) > score()
    assert score(sodium_mg_per_serving=0, sodium_mg_coverage=0.8) == score()
