"""Tests for 3-tier health rules (R1-R8, R11) and flexible vegetarian filtering."""

from __future__ import annotations

from AI.catalog.snapshot import load_snapshot_from_bundle
from AI.recommendation.scenario_rules import (
    candidate_is_safe,
    evaluate_candidate_restrictions,
)


def test_r1_r2_diabetes_blocks_desserts_and_adapts_savory_sugar_condensed_milk():
    dessert = {"name": "Chè đậu xanh đường phèn"}
    ok_des, dec_des, _, _ = evaluate_candidate_restrictions(
        dessert,
        [{"cleaned_name": "đậu xanh", "ingredient_role": "core"}],
        {},
        {"scenario_types": ["nguoi_tieu_duong"]},
    )
    assert not ok_des
    assert dec_des[0].status == "CONFLICT"

    savory = {"name": "Thịt kho tàu", "sugar_g_per_serving": 10.0}
    ok_sav, _, adapts, tier = evaluate_candidate_restrictions(
        savory,
        [
            {"cleaned_name": "thịt ba chỉ", "ingredient_role": "core"},
            {"cleaned_name": "đường", "raw_text": "Đường 2 mcf", "ingredient_role": "seasoning"},
            {"cleaned_name": "sữa đặc", "raw_text": "Sữa đặc 1 mcf", "ingredient_role": "seasoning"},
        ],
        {},
        {"scenario_types": ["nguoi_tieu_duong"]},
    )
    assert ok_sav
    assert tier == "ADAPTABLE"
    actions = {a.ingredient_name: a.action for a in adapts}
    assert actions["đường"] == "REDUCE"
    assert actions["sữa đặc"] == "OMIT"


def test_r3_allergy_always_overrides_health_adaptable():
    savory = {"name": "Gà nướng sữa đặc"}
    ok, decs, _, _ = evaluate_candidate_restrictions(
        savory,
        [
            {"cleaned_name": "thịt gà", "ingredient_role": "core"},
            {"cleaned_name": "sữa đặc", "ingredient_role": "seasoning"},
        ],
        {},
        {"allergies": ["dairy"], "scenario_types": ["nguoi_tieu_duong"]},
    )
    assert not ok
    assert any(d.restriction == "dairy" and d.status == "CONFLICT" for d in decs)


def test_r4_r5_r6_r7_r11_all_six_health_conditions():
    # R4 Hypertension
    assert not candidate_is_safe(
        {}, [{"cleaned_name": "cá khô"}], {}, {"scenario_types": ["nguoi_cao_huyet_ap"]}
    )
    ok_hyp, _, ad_hyp, tier_hyp = evaluate_candidate_restrictions(
        {"sodium_mg_per_serving": 800},
        [{"cleaned_name": "nước mắm", "ingredient_role": "seasoning"}],
        {},
        {"scenario_types": ["nguoi_cao_huyet_ap"]},
    )
    assert ok_hyp and tier_hyp == "ADAPTABLE" and ad_hyp[0].action == "REDUCE"

    # R5 Gout (mushrooms must not trigger shellfish/chicken false positives)
    assert not candidate_is_safe(
        {}, [{"cleaned_name": "lòng heo"}], {}, {"scenario_types": ["nguoi_benh_gout"]}
    )
    assert candidate_is_safe(
        {}, [{"cleaned_name": "nấm bào ngư (nấm sò)"}], {}, {"scenario_types": ["nguoi_benh_gout"]}
    )

    # R6 Gastritis
    assert not candidate_is_safe(
        {"cooking_method": "Chiên/Rán", "name": "Gà chiên giòn"},
        [{"cleaned_name": "thịt gà"}],
        {},
        {"scenario_types": ["nguoi_dau_da_day"]},
    )
    ok_gas, _, ad_gas, _ = evaluate_candidate_restrictions(
        {"cooking_method": "Hấp", "name": "Cá hấp"},
        [
            {"cleaned_name": "cá lóc", "ingredient_role": "core"},
            {"cleaned_name": "tiêu", "ingredient_role": "seasoning"},
        ],
        {},
        {"scenario_types": ["nguoi_dau_da_day"]},
    )
    assert ok_gas and ad_gas[0].action == "OMIT"

    # R7 Keto
    assert not candidate_is_safe(
        {"carbs_per_serving": 45},
        [{"cleaned_name": "bún tươi", "ingredient_role": "core"}],
        {},
        {"scenario_types": ["an_kieng_keto_lowcarb"]},
    )
    ok_keto, _, ad_keto, _ = evaluate_candidate_restrictions(
        {"carbs_per_serving": 12},
        [
            {"cleaned_name": "thịt gà", "ingredient_role": "core"},
            {"cleaned_name": "bột năng", "ingredient_role": "seasoning"},
        ],
        {},
        {"scenario_types": ["an_kieng_keto_lowcarb"]},
    )
    assert ok_keto and ad_keto[0].action == "OMIT"

    # R11 Kidney stone
    assert not candidate_is_safe(
        {}, [{"cleaned_name": "cải bó xôi"}], {}, {"scenario_types": ["nguoi_soi_than"]}
    )
    ok_ks, _, ad_ks, _ = evaluate_candidate_restrictions(
        {"sodium_mg_per_serving": 700},
        [{"cleaned_name": "muối", "ingredient_role": "seasoning"}],
        {},
        {"scenario_types": ["nguoi_soi_than"]},
    )
    assert ok_ks and ad_ks[0].action == "REDUCE"


def test_r8_flexible_vegetarian_on_real_bundle_and_fish_allergy_override():
    snapshot = load_snapshot_from_bundle()
    categories = {
        code: str(row.get("category_vi") or "")
        for code, row in snapshot.master_by_code.items()
    }
    veg_req = {"diet": "vegetarian", "scenario_types": ["an_chay"]}
    veg_passed = 0
    adaptable_veg = 0
    for recipe in snapshot.recipes:
        rows = snapshot.ingredients_by_recipe.get(str(recipe["id"]), [])
        ok, _, adapts, tier = evaluate_candidate_restrictions(recipe, rows, categories, veg_req)
        if ok:
            veg_passed += 1
            if tier == "ADAPTABLE" and any(a.restriction == "vegetarian" for a in adapts):
                adaptable_veg += 1
    assert veg_passed >= 70
    assert adaptable_veg >= 5

    # Fish allergy must still hard-block fish sauce even under flexible vegetarian
    ok_fish, decs, _, _ = evaluate_candidate_restrictions(
        {"diet_tags": "ăn chay"},
        [
            {"cleaned_name": "rau muống", "ingredient_role": "core", "master_ingredient_code": "1"},
            {"cleaned_name": "nước mắm", "ingredient_role": "seasoning", "master_ingredient_code": "2"},
        ],
        {"1": "Rau, quả, củ dùng làm rau", "2": "Gia vị"},
        {"diet": "vegetarian", "allergies": ["fish"]},
    )
    assert not ok_fish
    assert any(d.restriction == "fish" and d.status == "CONFLICT" for d in decs)
