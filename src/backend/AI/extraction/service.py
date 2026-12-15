"""High-level in-process AI Extraction Service facade."""

from __future__ import annotations

import asyncio
import logging
import time
from dataclasses import dataclass
from typing import Any

from AI.errors import ExtractionTimeoutError, ImageNotSupportedError
from AI.extraction.asr.groq_whisper import GroqWhisperClient
from AI.extraction.asr.speech_parser import parse_vietnamese_speech
from AI.extraction.ocr.image_guard import (
    INGREDIENTS_PHOTO_ACCEPTED,
    OCR_ACCEPTED,
    OpenAIImageGuard,
)
from AI.extraction.ocr.label_parser import FoodLabelParser
from AI.extraction.ocr.openai_vision_ocr import OpenAIVisionOCR
from AI.extraction.ocr.receipt_parser import parse_receipt_text
from AI.extraction.pantry_parser import CatalogPantryParser, PantryItemMatcher
from AI.extraction.photo.ingredient_photo_recognizer import (
    OpenAIIngredientPhotoRecognizer,
    PhotoBox,
    PhotoConfidence,
    PhotoUnit,
)
from AI.smart_parser.matching import count_master_usage
from src.core.setting import (
    INGREDIENT_PHOTO_DEADLINE_SECONDS,
    OPENAI_GUARD_TIMEOUT_SECONDS,
)

logger = logging.getLogger(__name__)

_GLOBAL_EXTRACTION_SERVICE: AIExtractionService | None = None


@dataclass(frozen=True)
class ProcessedPhotoItem:
    """A recognized ingredient enriched with catalog information."""

    name: str
    raw_name: str
    code: str | None
    quantity: float | None
    unit: PhotoUnit | None
    confidence: PhotoConfidence
    note: str | None
    bounding_box: PhotoBox | None = None


@dataclass(frozen=True)
class ProcessedPhoto:
    """Enriched ingredients and opaque container flag."""

    items: list[ProcessedPhotoItem]
    has_opaque_containers: bool


class AIExtractionService:
    """Coordinates image OCR, voice ASR, and master ingredient enrichment."""

    def __init__(
        self,
        *,
        ocr_client: OpenAIVisionOCR | None = None,
        whisper_client: GroqWhisperClient | None = None,
        label_parser: FoodLabelParser | None = None,
        pantry_parser: PantryItemMatcher | None = None,
        image_guard: OpenAIImageGuard | None = None,
        ingredient_photo_recognizer: OpenAIIngredientPhotoRecognizer | None = None,
    ) -> None:
        self.image_guard = image_guard or OpenAIImageGuard()
        self.ocr_client = ocr_client or OpenAIVisionOCR()
        self.whisper_client = whisper_client or GroqWhisperClient()
        self.label_parser = label_parser or FoodLabelParser()
        self.pantry_parser = pantry_parser or CatalogPantryParser()
        self.ingredient_photo_recognizer = (
            ingredient_photo_recognizer or OpenAIIngredientPhotoRecognizer()
        )

    async def process_ingredients_photo(
        self,
        image_bytes: bytes,
        *,
        request_id: str | None = None,
    ) -> ProcessedPhoto:
        """Guard, recognize and enrich visible ingredients within a bounded deadline."""
        deadline = time.monotonic() + float(INGREDIENT_PHOTO_DEADLINE_SECONDS)
        guard_deadline = min(
            deadline, time.monotonic() + float(OPENAI_GUARD_TIMEOUT_SECONDS)
        )
        verdict = await self.image_guard.classify(
            image_bytes, deadline=guard_deadline, strict=True
        )
        if not verdict.is_accepted_by(INGREDIENTS_PHOTO_ACCEPTED):
            raise ImageNotSupportedError(
                verdict.reason or "Image is not an ingredients photo."
            )
        remaining = deadline - time.monotonic()
        if remaining <= 0:
            raise ExtractionTimeoutError(
                "Ingredient photo deadline exceeded before recognition."
            )
        photo = await self.ingredient_photo_recognizer.recognize(
            image_bytes,
            deadline=deadline,
            min_retry_headroom=15.0,
            request_id=request_id,
        )

        def _enrich_items() -> list[ProcessedPhotoItem]:
            enriched_items: list[ProcessedPhotoItem] = []
            for item in photo.items:
                matched = self.pantry_parser.resolve_master_ingredient(item.name)
                if matched is not None:
                    name = str(matched.get("name") or item.name)
                    raw_code = matched.get("code")
                    code = (
                        str(raw_code).strip() or None if raw_code is not None else None
                    )
                else:
                    name = item.name.strip()
                    code = None
                enriched_items.append(
                    ProcessedPhotoItem(
                        name=name,
                        raw_name=item.name,
                        code=code,
                        quantity=item.quantity,
                        unit=item.unit,
                        confidence=item.confidence,
                        note=item.note,
                        bounding_box=item.bounding_box,
                    )
                )
            return enriched_items

        items = await asyncio.to_thread(_enrich_items)
        return ProcessedPhoto(items, photo.has_opaque_containers)

    async def process_receipt_input(
        self,
        image_bytes: bytes,
        filename: str = "receipt.jpg",
    ) -> dict[str, Any]:
        """Guard, then OCR a food label or receipt image and enrich items.

        Raises ImageNotSupportedError before any OCR call when the image is
        neither a food label/packaging nor an invoice.
        """
        verdict = await self.image_guard.classify(image_bytes)
        if not verdict.is_accepted_by(OCR_ACCEPTED):
            raise ImageNotSupportedError(
                verdict.reason or "Image is not a food label or an invoice."
            )
        ocr_res = await self.ocr_client.recognize_image_bytes(image_bytes)

        raw_items = ocr_res.get("items", [])
        raw_text = str(ocr_res.get("raw_text") or "")
        store_name = ocr_res.get("store_name")

        # If LLM extracted structured items, enrich them
        if raw_items:
            enriched_items = [
                self.pantry_parser.enrich_item(item) for item in raw_items
            ]
            return {
                "status": "success",
                "source": ocr_res.get("source", "openai_vision"),
                "engine": ocr_res.get("engine", "OpenAI"),
                "store_name": store_name,
                "raw_text": raw_text,
                "items_count": len(enriched_items),
                "items": enriched_items,
            }

        # Fallback parsing on raw text if no items directly structured by LLM
        if raw_text.strip():
            raw_lower = raw_text.lower()
            label_indicators = [
                "klt",
                "hsd",
                "nsx",
                "ndg",
                "nđg",
                "đơn giá",
                "don gia",
                "kl:",
                "k.l:",
                "trọng lượng",
                "trong luong",
                "khối lượng",
                "khoi luong",
                "hạn sử dụng",
                "han su dung",
                "ngày đóng gói",
                "ngay dong goi",
                "bao bì",
            ]
            if any(k in raw_lower for k in label_indicators):
                parsed_label = self.label_parser.parse_label_text(raw_text)
                fallback_items = [parsed_label]
            else:
                fallback_items = parse_receipt_text(raw_text)

            enriched_items = [
                self.pantry_parser.enrich_item(it) for it in fallback_items
            ]
            return {
                "status": "success",
                "source": "text_fallback",
                "engine": ocr_res.get("engine", "OpenAI"),
                "store_name": store_name,
                "raw_text": raw_text,
                "items_count": len(enriched_items),
                "items": enriched_items,
            }

        return {
            "status": "success",
            "source": ocr_res.get("source", "openai_vision"),
            "engine": ocr_res.get("engine", "OpenAI"),
            "store_name": store_name,
            "raw_text": raw_text,
            "items_count": 0,
            "items": [],
        }

    async def process_voice_input(
        self,
        audio_bytes: bytes | None = None,
        transcript: str | None = None,
        filename: str = "audio.wav",
    ) -> dict[str, Any]:
        """Process spoken Vietnamese audio upload or direct text transcript and enrich items."""
        effective_transcript = ""
        engine_used = "direct_transcript"

        if audio_bytes:
            asr_res = await self.whisper_client.transcribe_audio_bytes(
                audio_bytes, filename=filename
            )
            effective_transcript = str(asr_res.get("transcript") or "").strip()
            engine_used = str(asr_res.get("engine") or "groq_whisper_turbo")
        elif transcript:
            effective_transcript = transcript.strip()

        if not effective_transcript:
            return {
                "status": "success",
                "engine": engine_used,
                "transcript": "",
                "items_count": 0,
                "items": [],
            }

        parsed_items = parse_vietnamese_speech(effective_transcript)
        enriched_items = [self.pantry_parser.enrich_item(it) for it in parsed_items]

        return {
            "status": "success",
            "engine": engine_used,
            "transcript": effective_transcript,
            "items_count": len(enriched_items),
            "items": enriched_items,
        }

    async def process_text_input(self, text: str) -> dict[str, Any]:
        """Parse typed text with the local smart parser tiers and enrich items.

        The LLM tier is skipped: typed entries are short and interactive, so the
        deterministic dictionary and regex tiers keep latency and cost predictable.
        """
        items = await self.pantry_parser.aparse_input_to_pantry(text, prefer_llm=False)
        return {
            "status": "success",
            "engine": "smart_parser",
            "text": text,
            "items_count": len(items),
            "items": items,
        }


def build_ai_extraction_service(
    *,
    pantry_matcher: PantryItemMatcher | None = None,
    ocr_client: OpenAIVisionOCR | None = None,
    whisper_client: GroqWhisperClient | None = None,
    image_guard: OpenAIImageGuard | None = None,
    ingredient_photo_recognizer: OpenAIIngredientPhotoRecognizer | None = None,
) -> AIExtractionService:
    """Construct an AIExtractionService, loading catalog snapshot if matcher not supplied."""
    if pantry_matcher is None:
        try:
            from AI.catalog.snapshot import load_snapshot_from_bundle

            snapshot = load_snapshot_from_bundle()
            pantry_matcher = CatalogPantryParser(
                master_alias_index=snapshot.master_alias_index,
                master_by_code=snapshot.master_by_code,
                master_usage=count_master_usage(snapshot.ingredients),
            )
        except (OSError, ValueError, KeyError) as exc:
            logger.warning("Could not load catalog snapshot for AI extraction: %s", exc)
            pantry_matcher = CatalogPantryParser()

    return AIExtractionService(
        ocr_client=ocr_client,
        whisper_client=whisper_client,
        pantry_parser=pantry_matcher,
        image_guard=image_guard,
        ingredient_photo_recognizer=ingredient_photo_recognizer,
    )


def get_ai_extraction_service() -> AIExtractionService:
    """Return cached process-wide AIExtractionService singleton."""
    global _GLOBAL_EXTRACTION_SERVICE
    if _GLOBAL_EXTRACTION_SERVICE is None:
        _GLOBAL_EXTRACTION_SERVICE = build_ai_extraction_service()
    return _GLOBAL_EXTRACTION_SERVICE


async def close_ai_extraction_service() -> None:
    """Close the shared OpenAI connection pools of the cached service, if built."""
    global _GLOBAL_EXTRACTION_SERVICE
    service = _GLOBAL_EXTRACTION_SERVICE
    _GLOBAL_EXTRACTION_SERVICE = None
    if service is not None:
        await service.ocr_client.aclose()
        await service.image_guard.aclose()
        await service.ingredient_photo_recognizer.aclose()
