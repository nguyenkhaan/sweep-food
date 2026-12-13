"""Per-restriction explanations never turn missing evidence into clearance."""
import pytest

from AI.catalog.snapshot import load_snapshot_from_bundle
from AI.recommendation.restriction_decisions import restriction_decisions
from AI.recommendation.scenario_rules import candidate_is_safe


@pytest.mark.parametrize("name", ["cá mè", "me", "xốt không rõ loại", "không có mè", "lecithin"])
def test_ambiguous_names_do_not_become_positive_allergen_claims(name):
    decisions = restriction_decisions([{"id": "line", "cleaned_name": name}], ["sesame", "soy"], [])
    assert [decision.status for decision in decisions] == ["UNKNOWN", "UNKNOWN"]
    assert all(decision.ingredient_id is None for decision in decisions)


def test_restrictions_are_independent_and_unknown_still_blocks():
    rows = [{"id": "sesame-line", "cleaned_name": "dầu mè"}]
    decisions = restriction_decisions(rows, ["sesame", "fish"], ["diabetes"])
    assert [(d.restriction, d.status) for d in decisions] == [
        ("sesame", "CONFLICT"), ("fish", "UNKNOWN"), ("diabetes", "UNKNOWN")
    ]
    assert (decisions[0].ingredient_id, decisions[0].ingredient_field, decisions[0].ingredient_text) == (
        "sesame-line", "cleaned_name", "dầu mè"
    )
    assert not candidate_is_safe({}, rows, {}, {"allergies": ["sesame", "fish"]})
    assert candidate_is_safe({}, rows, {}, {})


def test_user_absence_claim_and_missing_lines_never_support():
    rows = [{"cleaned_name": "cà chua", "allergen_free": True, "cross_contact_free": True}]
    assert restriction_decisions(rows, ["sesame"], [])[0].status == "UNKNOWN"
    assert restriction_decisions([], ["sesame"], [])[0].status == "UNKNOWN"
    assert candidate_is_safe({}, rows, {}, {"allergies": ["sesame"]})
    assert not candidate_is_safe({}, [], {}, {"allergies": ["sesame"]})
    assert candidate_is_safe(
        {"sugar_g_coverage": 1.0, "sugar_g_per_serving": 2.0},
        rows,
        {},
        {"allergies": ["sesame"], "scenario_types": ["nguoi_tieu_duong"]},
    )
    assert not candidate_is_safe(
        {"name": "Chè đậu xanh"}, rows, {}, {"allergies": ["sesame"], "scenario_types": ["nguoi_tieu_duong"]}
    )


def test_avoided_ingredient_is_explained_separately_from_allergy():
    rows = [{"id": "onion-line", "cleaned_name": "hành tây"}]
    decisions = []
    assert not candidate_is_safe({}, rows, {}, {
        "allergies": ["sesame"], "disliked_ingredients": ["hành"],
    }, decisions)
    assert [(d.restriction_type, d.restriction, d.status) for d in decisions] == [
        ("allergy", "sesame", "UNKNOWN"),
        ("avoid_ingredient", "hành", "CONFLICT"),
    ]
    assert decisions[1].ingredient_id == "onion-line"


def test_vegetarian_block_preserves_separate_health_and_ingredient_reasons():
    decisions = []
    assert not candidate_is_safe({"diet_tags": "ăn chay"}, [
        {"id": "sauce", "raw_text": "nước mắm", "master_ingredient_code": "s"},
    ], {"s": "Gia vị"}, {
        "diet": "vegetarian",
        "scenario_types": ["diabetes"],
        "allow_vegetarian_seasoning_swap": False,
    }, decisions)
    assert [(d.restriction_type, d.ingredient_id) for d in decisions] == [
        ("health_condition", None), ("diet", "sauce"),
    ]
    assert decisions[1].ingredient_text == "nước mắm"


@pytest.mark.parametrize(("recipe_id", "allergen", "line_id"), [
    ("315f6b5f-9354-4a1a-9a63-0f9795e7af89", "sesame", "a96a87ab-c171-418c-a692-e563b75f75dd"),
    ("35da8a0e-429e-43f1-916c-4533a2d639b0", "sesame", "5bde738e-6e8b-46ec-aea9-b93e05abe151"),
    ("35da8a0e-429e-43f1-916c-4533a2d639b0", "shellfish", "f38a513b-0de2-4258-b0f7-129cc673faaa"),
    ("34af91fd-7de8-4f96-b03c-6bb44ca662b9", "shellfish", "32f8bd16-fe3f-4180-a687-11b608945cd7"),  # Ốc xào khế
    ("00c59bd8-b298-403b-ab1b-53b47828fe51", "shellfish", "d1b71252-ee54-4cc6-99bc-77ea1b1aac54"),  # Hến chiên trứng
    ("961e6af5-e19b-45f9-89aa-ce10673f021f", "shellfish", "91c6aa78-9ca5-4020-9102-97a8f7ba1c6f"),
])
def test_real_bundle_positive_points_to_recipe_line(recipe_id, allergen, line_id):
    snapshot = load_snapshot_from_bundle()
    rows = snapshot.ingredients_by_recipe[recipe_id]
    decision = restriction_decisions(rows, [allergen], [])[0]
    assert decision.status == "CONFLICT"
    assert decision.ingredient_id == line_id
    assert not candidate_is_safe(snapshot.recipes_by_id[recipe_id], rows, {}, {"allergies": [allergen]})


def test_real_bundle_steps_contain_omitted_chili_sauce():
    snapshot = load_snapshot_from_bundle()
    rid = "6589b994-855b-40a5-8668-152b79d69cc0"
    recipe = snapshot.recipes_by_id[rid]
    decisions = []
    assert not candidate_is_safe(recipe, snapshot.ingredients_by_recipe[rid], {}, {
        "disliked_ingredients": ["tương ớt"],
    }, decisions)
    assert decisions[0].status in {"CONFLICT", "UNKNOWN"}
    assert "tương ớt" in (decisions[0].ingredient_text or decisions[0].reason)


def test_step_allergen_is_a_conflict():
    recipe = {"instructions": {"steps": [{"text": "Dùng nước tương nếu thích."}]}}
    decisions = []
    assert not candidate_is_safe(recipe, [{"cleaned_name": "gà"}], {}, {
        "allergies": ["soy"],
    }, decisions)
    assert decisions[0].status == "CONFLICT"
    assert decisions[0].ingredient_text == "Dùng nước tương nếu thích."


@pytest.mark.parametrize(("recipe", "rows", "field"), [
    ({"name": "Bánh gà xốt mè"}, [{"cleaned_name": "gà"}], "recipe_name"),
    ({}, [{"raw_text": "Gà 200g, rắc mè rang"}], "raw_text"),
    ({}, [{"master_ingredient_name": "dầu mè", "cleaned_name": "dầu"}], "master_ingredient_name"),
    ({"instructions": {"steps": ["Trộn mè rang vào xốt."]}}, [{"cleaned_name": "gà"}], "instructions"),
])
def test_explicit_allergen_in_recipe_is_blocked_with_evidence(recipe, rows, field):
    decisions = []
    assert not candidate_is_safe(recipe, rows, {}, {"allergies": ["sesame"]}, decisions)
    assert decisions[0].status == "CONFLICT"
    assert decisions[0].ingredient_field == field
    assert "mè" in decisions[0].ingredient_text


def test_unidentified_sauce_is_allowed_but_remains_unknown():
    decisions = []
    assert candidate_is_safe({}, [{"cleaned_name": "xốt pha sẵn"}], {}, {
        "allergies": ["sesame"],
    }, decisions)
    assert decisions[0].status == "UNKNOWN"


def test_missing_steps_do_not_clear_avoided_ingredient():
    decisions = []
    assert not candidate_is_safe({}, [{"cleaned_name": "gà"}], {}, {
        "disliked_ingredients": ["tương ớt"],
    }, decisions)
    assert decisions[0].status == "UNKNOWN"
    assert "Thiếu bước nấu" in decisions[0].reason
