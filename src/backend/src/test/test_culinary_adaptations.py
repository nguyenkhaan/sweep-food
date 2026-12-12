"""Tests for 3-tier health rules (R1-R8, R11) and flexible vegetarian filtering."""

from __future__ import annotations

import pytest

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
        {"sodium_mg_per_serving": 800, "sodium_mg_coverage": 1},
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
        {"sodium_mg_per_serving": 700, "sodium_mg_coverage": 1},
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


@pytest.mark.parametrize(("scenario", "field", "coverage"), [
    ("nguoi_cao_huyet_ap", "sodium_mg_per_serving", "sodium_mg_coverage"),
    ("nguoi_soi_than", "sodium_mg_per_serving", "sodium_mg_coverage"),
    ("nguoi_tieu_duong", "sugar_g_per_serving", "sugar_g_coverage"),
    ("an_kieng_keto_lowcarb", "carbs_per_serving", None),
])
@pytest.mark.parametrize("bad_value", [None, "", "lỗi", -1, False, "NaN", "inf"])
def test_invalid_per_serving_value_is_not_zero(scenario, field, coverage, bad_value):
    recipe = {coverage: "1.0"} if coverage else {}
    rows = [{"cleaned_name": "rau"}]
    request = {"scenario_type": scenario, "allergies": ["sesame"]}
    ok, decisions, _, _ = evaluate_candidate_restrictions({**recipe, field: bad_value}, rows, {}, request)
    assert not ok
    assert [(d.restriction_type, d.status) for d in decisions] == [
        ("allergy", "UNKNOWN"), ("health_condition", "UNKNOWN"),
    ]
    assert candidate_is_safe({**recipe, field: "0"}, rows, {}, request)


@pytest.mark.parametrize("condition", ["nguoi_cao_huyet_ap", "nguoi_soi_than"])
def test_sodium_subtotal_and_guessed_salt_never_qualify_as_low_sodium(condition):
    req = {"scenario_type": condition}
    recipe = {"sodium_mg_per_serving": 100}
    veg = [{"cleaned_name": "rau"}]
    for coverage in (None, "0.91", 1.2, True):
        assert not candidate_is_safe({**recipe, "sodium_mg_coverage": coverage}, veg, {}, req)
    salt = {"raw_text": "Muối 1 ít", "ingredient_role": "seasoning", "weight_source": "vague_portion_fallback"}
    assert not candidate_is_safe({**recipe, "sodium_mg_coverage": 1}, [*veg, salt], {}, req)
    # A positive conflict remains actionable even without a valid per-serving estimate.
    ok, decisions, _, _ = evaluate_candidate_restrictions({}, [{"id": "salted", "raw_text": "cá khô"}], {}, req)
    assert not ok and (decisions[0].status, decisions[0].ingredient_id) == ("CONFLICT", "salted")


@pytest.mark.parametrize(("condition", "field", "coverage", "step", "listed"), [
    ("nguoi_soi_than", "sodium_mg_per_serving", "sodium_mg_coverage", "Nêm xì dầu.", "nước tương"),
    ("nguoi_cao_huyet_ap", "sodium_mg_per_serving", "sodium_mg_coverage", "Thêm tương ớt.", "tương ớt"),
    ("nguoi_tieu_duong", "sugar_g_per_serving", "sugar_g_coverage", "Thêm mật ong.", "mật ong"),
])
def test_reported_full_coverage_cannot_hide_unlisted_seasoning(condition, field, coverage, step, listed):
    recipe = {field: 2, coverage: 1, "instructions": {"steps": [{"text": step}]}}
    rows = [{"cleaned_name": "rau"}]
    req = {"scenario_type": condition}
    ok, decisions, _, _ = evaluate_candidate_restrictions(recipe, rows, {}, req)
    assert not ok and decisions[0].status == "UNKNOWN"
    assert candidate_is_safe(recipe, [*rows, {"cleaned_name": listed, "ingredient_role": "seasoning"}], {}, req)


def test_vegetarian_adjustment_does_not_introduce_soy_for_soy_allergy():
    recipe = {"instructions": {"steps": ["Nêm nước mắm."]}}
    rows = [{"id": "sauce", "raw_text": "nước mắm", "ingredient_role": "seasoning"}]
    ok, decisions, adaptations, tier = evaluate_candidate_restrictions(
        recipe, rows, {}, {"diet": "vegetarian", "allergies": ["soy"]},
    )
    assert ok and tier == "ADAPTABLE" and decisions[0].status == "UNKNOWN"
    assert [a.action for a in adaptations] == ["OMIT"]
    assert not candidate_is_safe(recipe, rows, {}, {"diet": "vegetarian", "allergies": ["fish"]})


def test_vegetarian_sauce_swap_cannot_hide_other_meat_or_step_only_sauce():
    recipe = {"diet_tags": "ăn chay", "instructions": {"steps": ["Thêm dầu hào."]}}
    rows = [{"cleaned_name": "rau", "master_ingredient_code": "1"}]
    req = {"diet": "vegetarian"}
    assert not candidate_is_safe(recipe, rows, {"1": "Rau"}, req)
    mixed = {"raw_text": "nước mắm và thịt gà", "ingredient_role": "seasoning"}
    assert not candidate_is_safe({}, [*rows, mixed], {"1": "Rau"}, req)


@pytest.mark.parametrize(("step", "allowed"), [
    ("Đảo rau trong chảo sâu lòng, dọn ra đĩa sâu lòng.", True),
    ("Xào lòng heo trong chảo sâu lòng.", False),
    ("Cho móng lợn vào nồi sâu lòng.", False),
])
def test_vegetarian_filter_distinguishes_cookware_from_offal(step, allowed):
    recipe = {"diet_tags": "ăn chay", "instructions": {"steps": [step]}}
    rows = [{"cleaned_name": "rau", "master_ingredient_code": "1"}]
    assert candidate_is_safe(recipe, rows, {"1": "Rau"}, {"diet": "vegetarian"}) is allowed


def test_combined_raw_text_never_misattributes_fish_sauce_or_oil():
    """Regression: split rows sharing combined raw_text must not cross-assign guidance."""
    from AI.recommendation.culinary_adaptations import evaluate_health_condition

    rows = [
        {"id": "1_1", "cleaned_name": "nước mắm", "raw_text": "Nước mắm/ đường/ dầu ăn 1 ít", "ingredient_role": "seasoning"},
        {"id": "1_2", "cleaned_name": "đường", "raw_text": "Nước mắm/ đường/ dầu ăn 1 ít", "ingredient_role": "seasoning"},
        {"id": "1_3", "cleaned_name": "dầu ăn", "raw_text": "Nước mắm/ đường/ dầu ăn 1 ít", "ingredient_role": "seasoning"},
    ]
    recipe = {"name": "Thịt xào", "sodium_mg_coverage": 1.0, "sodium_mg_per_serving": 650.0, "sugar_g_coverage": 1.0, "sugar_g_per_serving": 4.0}

    ev_diab = evaluate_health_condition("nguoi_tieu_duong", recipe, rows)
    assert ev_diab.tier == "ADAPTABLE"
    assert [a.ingredient_name for a in ev_diab.adaptations] == ["đường"]
    assert "đường" not in ev_diab.adaptations[0].suggested_display.lower() or "50–70%" in ev_diab.adaptations[0].suggested_display

    for cond in ("nguoi_cao_huyet_ap", "nguoi_soi_than"):
        ev_sod = evaluate_health_condition(cond, recipe, rows)
        assert ev_sod.tier == "ADAPTABLE"
        names = [a.ingredient_name for a in ev_sod.adaptations]
        assert names == ["nước mắm"]
        assert "dầu ăn" not in names
        assert "nước chấm/sốt" in ev_sod.adaptations[0].suggested_display


@pytest.mark.parametrize(
    ("ingredient", "action", "expected_substr", "forbidden_substr"),
    [
        ("nước mắm", "REDUCE", "nước chấm/sốt", "đường"),
        ("muối", "REDUCE", "50–70%", "đường"),
        ("đường", "REDUCE", "nêm/pha sốt", "nước chấm"),
        ("mật ong", "REDUCE", "50–70%", "gia vị"),
        ("sữa đặc", "OMIT", "ướp/pha sốt", "gia vị"),
        ("dầu ăn", "REDUCE", "chảo chống dính", "gia vị"),
        ("tương ớt", "REDUCE", "chấm ngoài", "gia vị"),
        ("tương ớt", "OMIT", "chấm ngoài", "gia vị"),
        ("khoai môn", "REDUCE", "phù hợp khẩu vị", "gia vị"),
    ],
)
def test_adaptation_microcopy_dictionary(ingredient, action, expected_substr, forbidden_substr):
    from AI.recommendation.culinary_adaptations import adaptation_microcopy

    vi_msg, en_msg = adaptation_microcopy(ingredient, action)
    assert expected_substr in vi_msg
    assert forbidden_substr not in vi_msg.lower()
    assert en_msg.strip() != ""
