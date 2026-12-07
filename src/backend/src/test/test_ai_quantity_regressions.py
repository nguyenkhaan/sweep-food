"""Quantity parsing must preserve ingredient identity and explicit units."""

import pytest

from AI.smart_parser.normalization import parse_quantity_and_clean_name


@pytest.mark.parametrize("name", ["thịt 3 chỉ", "cá 1 nắng"])
def test_number_inside_ingredient_name_is_not_a_weight(name: str) -> None:
    assert parse_quantity_and_clean_name(name, fallback_g=175) == (
        name,
        175.0,
        "estimated",
    )


@pytest.mark.parametrize(
    ("text", "name", "grams"),
    [
        ("thịt 3 chỉ 500g", "thịt 3 chỉ", 500.0),
        ("500g thịt 3 chỉ", "thịt 3 chỉ", 500.0),
        ("cá 1 nắng 0,5 kg", "cá 1 nắng", 500.0),
        ("2 lang thịt heo", "thịt heo", 200.0),
        ("2 ky thịt heo", "thịt heo", 2000.0),
    ],
)
def test_explicit_quantity_wins_over_numeric_name(
    text: str, name: str, grams: float
) -> None:
    assert parse_quantity_and_clean_name(text) == (name, grams, "extracted")


def test_small_unitless_integer_does_not_become_kilograms() -> None:
    assert parse_quantity_and_clean_name("3 cà chua", fallback_g=175) == (
        "cà chua",
        175.0,
        "estimated",
    )
    assert parse_quantity_and_clean_name("3 quả cà chua") == (
        "cà chua",
        225.0,
        "estimated",
    )


def test_decimal_receipt_quantity_keeps_existing_kilogram_convention() -> None:
    assert parse_quantity_and_clean_name("thịt heo 0,70") == (
        "thịt heo",
        700.0,
        "extracted",
    )
