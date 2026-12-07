"""Allergen clues are not evidence of absence or cross-contact control."""

import pytest

from AI.recommendation.allergy import allergies_allow, known_allergens


@pytest.mark.parametrize("name", ["whey", "casein", "sodium caseinate", "luyện nhũ"])
def test_hidden_milk_ingredients_are_positive(name: str) -> None:
    assert "dairy" in known_allergens({"raw_text": name})
    assert not allergies_allow(["milk"], [{"raw_text": name}])


def test_source_specific_soy_lecithin_and_unspecified_lecithin() -> None:
    assert "soy" in known_allergens({"name": "lecithin (soy)"})
    assert "soy" not in known_allergens({"name": "lecithin"})


@pytest.mark.parametrize(
    ("name", "allergen"),
    [
        ("đậu phụ", "soy"),
        ("lạc rang", "peanut"),
        ("vừng rang", "sesame"),
        ("barley", "gluten"),
    ],
)
def test_positive_clues(name: str, allergen: str) -> None:
    assert allergen in known_allergens({"cleaned_name": name})
    assert not allergies_allow([allergen], [{"cleaned_name": name}])


def test_missing_and_user_asserted_evidence_stay_unknown() -> None:
    ingredient = {
        "name": "cà chua",
        "allergen_free": True,
        "verified_absence": ["peanut"],
        "cross_contact_free": True,
    }
    assert "peanut" not in known_allergens(ingredient)
    assert not allergies_allow(["peanut"], [ingredient])
    assert not allergies_allow(["peanut"], [])
    assert allergies_allow([], [ingredient])


def test_positive_text_wins_over_user_absence_claim() -> None:
    ingredient = {
        "cleaned_name": "cà chua",
        "raw_text": "cà chua và whey",
        "verified_absence": ["dairy"],
        "cross_contact_free": True,
    }
    assert "dairy" in known_allergens(ingredient)
    assert not allergies_allow(["dairy"], [ingredient])
