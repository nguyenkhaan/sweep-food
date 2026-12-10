"""Merge and rank recognized ingredients for photo extraction."""

import unicodedata
from collections.abc import Mapping, Sequence
from dataclasses import dataclass
from typing import Final
from uuid import UUID

from AI.extraction.photo.ingredient_photo_recognizer import (
    CONFIDENCE_RANK,
    PhotoConfidence,
)
from AI.extraction.service import ProcessedPhotoItem
from src.module.extractions.extraction_dto import (
    ExtractionStatus,
    IngredientPhotoLineItem,
)

MAX_PHOTO_LINE_ITEMS: Final = 30


@dataclass(frozen=True)
class PhotoLineItemsResult:
    """Processed lines with extraction warnings and status."""

    line_items: list[IngredientPhotoLineItem]
    warnings: list[str]
    status: ExtractionStatus


def build_photo_line_items(
    items: Sequence[ProcessedPhotoItem],
    master_info: Mapping[str, tuple[UUID, str | None]],
    has_opaque_containers: bool,
) -> PhotoLineItemsResult:
    """Match, merge, rank and cap recognized ingredients."""
    merged: dict[UUID | str, IngredientPhotoLineItem] = {}
    for item in items:
        master_id, category = (
            master_info.get(item.code, (None, None))
            if item.code is not None
            else (None, None)
        )
        key = (
            master_id
            if master_id is not None
            else unicodedata.normalize("NFC", item.name).casefold().strip()
        )
        previous = merged.get(key)
        if previous is None:
            merged[key] = IngredientPhotoLineItem(
                name=item.name,
                raw_name=item.raw_name,
                master_ingredient_id=master_id,
                category=category,
                quantity=item.quantity,
                unit=item.unit,
                confidence=item.confidence,
                note=item.note,
            )
            continue
        quantity = previous.quantity
        if (
            quantity is not None
            and item.quantity is not None
            and previous.unit == item.unit
        ):
            quantity += item.quantity
        confidence = max(
            (previous.confidence, item.confidence), key=CONFIDENCE_RANK.__getitem__
        )
        merged[key] = previous.model_copy(
            update={
                "quantity": quantity,
                "confidence": confidence,
                "note": previous.note if previous.note is not None else item.note,
            }
        )
    ordered = sorted(merged.values(), key=lambda item: CONFIDENCE_RANK[item.confidence])
    truncated = len(ordered) > MAX_PHOTO_LINE_ITEMS
    lines = ordered[:MAX_PHOTO_LINE_ITEMS]
    warnings: list[str] = []
    if not lines:
        warnings.append("NO_ITEMS_EXTRACTED")
    if has_opaque_containers:
        warnings.append("ITEMS_IN_OPAQUE_CONTAINERS")
    if any(item.confidence is PhotoConfidence.LOW for item in lines):
        warnings.append("LOW_CONFIDENCE_ITEMS")
    if any(item.master_ingredient_id is None for item in lines):
        warnings.append("UNMATCHED_ITEMS")
    if truncated:
        warnings.append("ITEMS_TRUNCATED")
    status = (
        ExtractionStatus.FAILED
        if not lines
        else ExtractionStatus.PARTIAL
        if warnings
        else ExtractionStatus.SUCCEEDED
    )
    return PhotoLineItemsResult(lines, warnings, status)
