"""Allergen clues are not evidence of absence or cross-contact control."""

import pytest

from AI.recommendation.allergy import allergies_allow, known_allergens
from AI.recommendation.scenario_rules import candidate_is_safe


@pytest.mark.parametrize("name", ["whey", "casein", "sodium caseinate", "luyện nhũ"])
def test_hidden_milk_ingredients_are_positive(name: str) -> None:
    assert "dairy" in known_allergens({"raw_text": name})
    assert not allergies_allow(["milk"], [{"raw_text": name}])


def test_source_specific_soy_lecithin_and_unspecified_lecithin() -> None:
    assert "soy" in known_allergens({"name": "lecithin (soy)"})
    assert "soy" not in known_allergens({"name": "lecithin"})


@pytest.mark.parametrize(("name", "allergen"), [
    ("đậu phụ", "soy"), ("lạc rang", "peanut"),
    ("vừng rang", "sesame"), ("barley", "gluten"),
])
def test_positive_clues(name: str, allergen: str) -> None:
    assert allergen in known_allergens({"cleaned_name": name})
    assert not allergies_allow([allergen], [{"cleaned_name": name}])


def test_missing_and_user_asserted_evidence_stay_unknown() -> None:
    ingredient = {"name": "cà chua", "allergen_free": True,
                  "verified_absence": ["peanut"], "cross_contact_free": True}
    assert "peanut" not in known_allergens(ingredient)
    assert allergies_allow(["peanut"], [ingredient])
    assert allergies_allow(["peanut"], [])
    assert not allergies_allow(["__invalid_stored_profile__"], [ingredient])
    assert allergies_allow([], [ingredient])


def test_positive_text_wins_over_user_absence_claim() -> None:
    ingredient = {"cleaned_name": "cà chua", "raw_text": "cà chua và whey",
                  "verified_absence": ["dairy"], "cross_contact_free": True}
    assert "dairy" in known_allergens(ingredient)
    assert not allergies_allow(["dairy"], [ingredient])


@pytest.mark.parametrize(("allergen", "source", "lookalike"), [
    ("shellfish", "thịt hến", "nấm sò"),
    ("shellfish", "ốc nhồi", "quả óc chó"),
    ("shellfish", "nghêu hấp", "nấm bào ngư"),
    ("shellfish", "tép đồng", "2 tép tỏi"),
    ("shellfish", "tỏi, tép khô", "tỏi tép"),
    ("shellfish", "bào ngư", "rau càng cua"),
    ("shellfish", "mussels", "oyster mushrooms"),
    ("fish", "lươn", "rau diếp cá"),
    ("fish", "anchovies", "đậu phộng da cá"),
    ("egg", "hột vịt lộn", "trứng cá hồi"),
    ("soy", "tàu hủ ky", "củ đậu"),
    ("soy", "tào phớ", "lạc chao dầu"),
    ("peanut", "đậu phụng", "lạc tiên"),
    ("sesame", "gomasio", "cá mè"),
    ("dairy", "kem tươi", "sữa bột đậu nành"),
    ("dairy", "butter", "peanut butter"),
    ("gluten", "mì căn", "khoai mì"),
    ("gluten", "bánh mỳ", "bánh mì không chứa gluten"),
])
def test_recipe_gate_distinguishes_source_from_lookalike(allergen, source, lookalike):
    profile = {"allergies": [allergen]}
    decisions = []
    assert candidate_is_safe({}, [{"raw_text": lookalike}], {}, profile, decisions)
    assert decisions[0].status == "UNKNOWN"
    for text in (source, f"{lookalike} và {source}"):
        decisions = []
        assert not candidate_is_safe({}, [{"raw_text": text}], {}, profile, decisions)
        assert (decisions[0].status, decisions[0].ingredient_text) == ("CONFLICT", text)


def test_plain_butter_and_avocado_use_catalog_identity_not_the_shared_name():
    for code, allowed in [("6001", False), ("20135", True), ("6005", True)]:
        row = {"cleaned_name": "bơ", "master_ingredient_code": code}
        assert candidate_is_safe({}, [row], {}, {"allergies": ["dairy"]}) is allowed


def test_each_source_on_a_mixed_ingredient_line_counts_independently():
    assert known_allergens({"raw_text": "trứng cá kho dầu mè"}) == {"fish", "sesame"}
    assert known_allergens({"raw_text": "sữa đậu nành và bơ đậu phộng"}) == {"soy", "peanut"}
    assert known_allergens({"raw_text": "mì trứng xào hến"}) == {"gluten", "egg", "shellfish"}
