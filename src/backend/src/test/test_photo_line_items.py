"""Tests for ingredient photo line item processing."""

import unicodedata
from uuid import UUID

import pytest
from pydantic import ValidationError

from AI.extraction.photo.ingredient_photo_recognizer import PhotoConfidence, PhotoUnit
from AI.extraction.service import ProcessedPhotoItem
from src.module.extractions.extraction_dto import (
    ExtractionStatus,
    IngredientPhotoLineItem,
)
from src.module.extractions.photo_line_items import build_photo_line_items

MILK_ID = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5a0a1")


def _item(
    name: str,
    code: str | None = None,
    qty: float | None = None,
    unit: PhotoUnit | None = None,
    conf: PhotoConfidence = PhotoConfidence.HIGH,
    note: str | None = None,
) -> ProcessedPhotoItem:
    return ProcessedPhotoItem(name, name, code, qty, unit, conf, note)


def test_matched_item_gets_id_and_category() -> None:
    result = build_photo_line_items(
        [_item("sữa", "10001")], {"10001": (MILK_ID, "Sữa")}, False
    )
    assert (
        result.line_items[0].master_ingredient_id,
        result.line_items[0].category,
    ) == (MILK_ID, "Sữa")
    assert result.warnings == [] and result.status is ExtractionStatus.SUCCEEDED


def test_unmatched_item_warns() -> None:
    result = build_photo_line_items([_item("sữa")], {}, False)
    assert result.line_items[0].master_ingredient_id is None
    assert (
        result.warnings == ["UNMATCHED_ITEMS"]
        and result.status is ExtractionStatus.PARTIAL
    )


def test_merge_same_master_sums_quantity_and_keeps_lowest_confidence() -> None:
    result = build_photo_line_items(
        [
            _item("trứng gà", "1", 6, PhotoUnit.PIECE),
            _item("trứng", "1", 4, PhotoUnit.PIECE, PhotoConfidence.LOW),
        ],
        {"1": (MILK_ID, None)},
        False,
    )
    item = result.line_items[0]
    assert len(result.line_items) == 1
    assert (item.name, item.quantity, item.confidence) == (
        "trứng gà",
        10,
        PhotoConfidence.LOW,
    )


def test_merge_keeps_first_quantity_when_units_differ() -> None:
    result = build_photo_line_items(
        [
            _item("trứng", qty=6, unit=PhotoUnit.PIECE),
            _item("trứng", qty=1, unit=PhotoUnit.PACK),
        ],
        {},
        False,
    )
    assert (result.line_items[0].quantity, result.line_items[0].unit) == (
        6,
        PhotoUnit.PIECE,
    )


def test_merge_normalizes_unicode_and_case() -> None:
    result = build_photo_line_items(
        [_item("Trứng gà"), _item(unicodedata.normalize("NFD", "trứng gà"))], {}, False
    )
    assert len(result.line_items) == 1


def test_merge_keeps_first_non_null_note() -> None:
    result = build_photo_line_items(
        [_item("sữa"), _item("sữa", note="đầu"), _item("sữa", note="sau")], {}, False
    )
    assert result.line_items[0].note == "đầu"


def test_sorted_high_medium_low_stable() -> None:
    result = build_photo_line_items(
        [
            _item("aa", conf=PhotoConfidence.LOW),
            _item("bb"),
            _item("cc", conf=PhotoConfidence.MEDIUM),
            _item("dd"),
        ],
        {},
        False,
    )
    assert [item.name for item in result.line_items] == ["bb", "dd", "cc", "aa"]


def test_truncates_to_30_keeps_high() -> None:
    items = [
        _item(f"item {i}", conf=PhotoConfidence.LOW if i < 5 else PhotoConfidence.HIGH)
        for i in range(35)
    ]
    result = build_photo_line_items(items, {}, False)
    assert len(result.line_items) == 30
    assert all(item.confidence is PhotoConfidence.HIGH for item in result.line_items)
    assert "ITEMS_TRUNCATED" in result.warnings


def test_empty_with_opaque_containers() -> None:
    result = build_photo_line_items([], {}, True)
    assert result.status is ExtractionStatus.FAILED
    assert result.warnings == ["NO_ITEMS_EXTRACTED", "ITEMS_IN_OPAQUE_CONTAINERS"]


def test_warning_order_is_fixed() -> None:
    items = [
        _item("low", conf=PhotoConfidence.LOW),
        _item("low2", conf=PhotoConfidence.LOW),
    ] + [_item(f"item {i}") for i in range(29)]
    result = build_photo_line_items(items, {}, True)
    assert result.warnings == [
        "ITEMS_IN_OPAQUE_CONTAINERS",
        "LOW_CONFIDENCE_ITEMS",
        "UNMATCHED_ITEMS",
        "ITEMS_TRUNCATED",
    ]


def test_line_item_rejects_quantity_without_unit() -> None:
    with pytest.raises(ValidationError):
        IngredientPhotoLineItem(
            name="sữa", raw_name="sữa", confidence=PhotoConfidence.HIGH, quantity=1
        )


def test_line_item_has_no_price_fields() -> None:
    assert "unit_price" not in IngredientPhotoLineItem.model_fields
