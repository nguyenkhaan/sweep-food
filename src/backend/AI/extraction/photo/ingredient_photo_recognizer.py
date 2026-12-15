"""Recognize visible ingredients in a photo."""

import asyncio
import json
import logging
import time
from dataclasses import dataclass
from enum import Enum
from math import floor, isfinite
from typing import Final

import httpx

from AI.errors import ExtractionBadResponseError, ExtractionUnavailableError
from AI.extraction.ocr.image_preprocessor import encode_image_to_base64
from AI.llm.openai_client import OpenAIClient, strip_markdown_json_fence
from src.core.setting import (
    INGREDIENT_PHOTO_MAX_COMPLETION_TOKENS,
    INGREDIENT_PHOTO_MAX_DIM,
    OPENAI_API_KEY,
    OPENAI_BASE_URL,
    OPENAI_INGREDIENT_PHOTO_MODEL,
    OPENAI_INGREDIENT_PHOTO_REASONING_EFFORT,
    OPENAI_TIMEOUT_SECONDS,
)

logger = logging.getLogger(__name__)

INGREDIENT_PHOTO_PROMPT: Final[str] = (
    "You are identifying visible cooking ingredients in a photo of a fridge, counter, or grocery haul for a Vietnamese pantry app.\n"
    "Scan the entire image carefully (all open shelves, clear-front drawers, open boxes, bowls, transparent plastic bags, mesh bags, and clearly visible milk cartons, condensed milk, or yogurt cups).\n"
    "List each distinct visible raw ingredient, fresh produce, or clearly visible dairy/pantry staple ONCE.\n"
    "Strict anti-hallucination rules:\n"
    "- ONLY include an item when you can clearly see and recognize it in focus.\n"
    "- Every item must match a specific object you can point to in this image; never add an item just because it is commonly kept in fridges or was mentioned above.\n"
    '- OMIT anything out of focus, blurred in the background, hidden inside opaque/cloudy plastic bags, or ambiguous — do NOT guess generic labels like "rau xanh" or "nấm" when unsure.\n'
    '- Do NOT split one ingredient into two entries (e.g. pork with skin is one "thịt heo"; multiple cucumbers are one "dưa chuột").\n'
    "- Do NOT guess contents of closed opaque containers, pots with lids, or unreadable bottles/jars; set has_opaque_containers to true if any are present.\n"
    "- Ignore cooked dishes, prepared salads/meals (including any vegetables, mushrooms, or herbs garnishing a cooked dish), water/soda/beer/juice bottles, cosmetics, toys, and all non-food objects.\n"
    "Use common lowercase Vietnamese names without quantities. For every visible item, provide a practical quantity and unit from PIECE, PACK, GRAM, KG, ML, LITER:\n"
    "- Count clearly countable items (eggs, fruits, corn cobs, cartons, yogurt cups, packs, bottles) as integer PIECE or PACK (e.g., 6 PIECE for 6 eggs, 4 PACK for 4 yogurt cups).\n"
    "- For loose/bulk produce, meat, fish, or leafy vegetables where piece count is unclear, give a conservative rough estimate in GRAM or KG (e.g., 300 GRAM for a bunch of greens or small tray of meat, 500 GRAM for a bag of tomatoes) or ML/LITER for visible liquids.\n"
    "- Only leave quantity and unit null if the amount is genuinely impossible to judge because almost all of the item is hidden.\n"
    "Set confidence to HIGH, MEDIUM, or LOW. Note is a short Vietnamese description of location or packaging (max 60 chars) or null.\n"
    "For each ingredient include bounding_box: [left, top, width, height] as fractions "
    "of the full upright image (0 to 1, origin top left, x right, y down). "
    "Tightly enclose the visible object, not the shelf. For scattered duplicates "
    "choose the clearest example. Use null if its position is uncertain.\n"
    'Return only JSON: {"items": [{"name": "string", "quantity": null, "unit": null, "confidence": "HIGH|MEDIUM|LOW", "note": null, "bounding_box": [0.1, 0.2, 0.3, 0.25]}], "has_opaque_containers": false}.'
)


class PhotoConfidence(str, Enum):
    """Confidence in an ingredient identification."""

    HIGH = "HIGH"
    MEDIUM = "MEDIUM"
    LOW = "LOW"


CONFIDENCE_RANK: Final[dict[PhotoConfidence, int]] = {
    PhotoConfidence.HIGH: 0,
    PhotoConfidence.MEDIUM: 1,
    PhotoConfidence.LOW: 2,
}


class PhotoUnit(str, Enum):
    """Countable or estimated units recognized from a photo."""

    PIECE = "PIECE"
    PACK = "PACK"
    GRAM = "GRAM"
    KG = "KG"
    ML = "ML"
    LITER = "LITER"


PhotoBox = tuple[float, float, float, float]


def _photo_box(value: object) -> PhotoBox | None:
    """Invalid localization should never discard a recognized ingredient."""
    if not isinstance(value, list) or len(value) != 4:
        return None
    if any(type(n) not in (int, float) or not 0 <= n <= 1 for n in value):
        return None
    x, y, width, height = map(float, value)
    if width <= 0 or height <= 0 or x + width > 1 or y + height > 1:
        return None
    return x, y, width, height


@dataclass(frozen=True)
class RecognizedItem:
    """One visible ingredient."""

    name: str
    quantity: float | None
    unit: PhotoUnit | None
    confidence: PhotoConfidence
    note: str | None
    bounding_box: PhotoBox | None = None


@dataclass(frozen=True)
class RecognizedPhoto:
    """Recognized ingredients and visibility information."""

    items: list[RecognizedItem]
    has_opaque_containers: bool


@dataclass(frozen=True)
class RecognitionMetadata:
    """Operational and token metadata for one ingredient photo recognition call."""

    model: str
    max_dim: int
    processed_width: int
    processed_height: int
    encoded_bytes: int
    mime_type: str
    finish_reason: str | None
    prompt_tokens: int | None
    completion_tokens: int | None
    reasoning_tokens: int | None
    cached_tokens: int | None
    raw_usage: dict[str, object]
    latency_ms: float


def _as_optional_int(value: object) -> int | None:
    if isinstance(value, int) and not isinstance(value, bool):
        return value
    return None


def _as_int(value: object, default: int = 0) -> int:
    if isinstance(value, int) and not isinstance(value, bool):
        return value
    return default


def parse_recognized_photo(payload: object) -> RecognizedPhoto:
    """Validate and normalize a model response."""
    if not isinstance(payload, dict) or not isinstance(payload.get("items"), list):
        raise ExtractionBadResponseError(
            "Ingredient photo response must contain an items list."
        )
    items: list[RecognizedItem] = []
    for raw in payload["items"]:
        if not isinstance(raw, dict) or not isinstance(raw.get("name"), str):
            continue
        name = raw["name"].strip()
        if len(name) < 2:
            continue
        try:
            confidence = PhotoConfidence(str(raw.get("confidence", "")).strip().upper())
        except ValueError:
            confidence = PhotoConfidence.LOW
        try:
            unit: PhotoUnit | None = PhotoUnit(str(raw.get("unit", "")).strip().upper())
        except ValueError:
            unit = None
        value = raw.get("quantity")
        quantity: float | None = None
        if (
            unit is not None
            and isinstance(value, (int, float))
            and not isinstance(value, bool)
            and isfinite(value)
            and value > 0
        ):
            if unit is PhotoUnit.PIECE:
                quantity = floor(value)
            elif unit in (PhotoUnit.GRAM, PhotoUnit.ML):
                quantity = float(round(value))
            else:
                quantity = round(float(value), 2)
        if quantity is None or quantity <= 0:
            quantity, unit = None, None
        raw_note = raw.get("note")
        note = raw_note.strip()[:120] or None if isinstance(raw_note, str) else None
        items.append(
            RecognizedItem(
                name,
                quantity,
                unit,
                confidence,
                note,
                _photo_box(raw.get("bounding_box")),
            )
        )
    opaque = payload.get("has_opaque_containers")
    return RecognizedPhoto(items, opaque if isinstance(opaque, bool) else False)


class OpenAIIngredientPhotoRecognizer:
    """Call a vision model to identify visible ingredients."""

    def __init__(
        self,
        *,
        api_key: str | None = None,
        base_url: str | None = None,
        model: str | None = None,
        timeout: float | None = None,
        max_dim: int | None = None,
        prompt: str | None = None,
        reasoning_effort: str | None = None,
        enhance_contrast: bool = False,
        max_completion_tokens: int | None = None,
        max_retries: int = 1,
        http_client: httpx.AsyncClient | None = None,
        openai_client: OpenAIClient | None = None,
    ) -> None:
        self.api_key = api_key if api_key is not None else OPENAI_API_KEY
        self.model = model or OPENAI_INGREDIENT_PHOTO_MODEL
        self.timeout = timeout if timeout is not None else float(OPENAI_TIMEOUT_SECONDS)
        self.max_dim = max_dim if max_dim is not None else INGREDIENT_PHOTO_MAX_DIM
        self.prompt = prompt if prompt is not None else INGREDIENT_PHOTO_PROMPT
        self.reasoning_effort = (
            reasoning_effort
            if reasoning_effort is not None
            else OPENAI_INGREDIENT_PHOTO_REASONING_EFFORT
        )
        self.enhance_contrast = enhance_contrast
        self.max_completion_tokens = (
            max_completion_tokens
            if max_completion_tokens is not None
            else INGREDIENT_PHOTO_MAX_COMPLETION_TOKENS
        )
        self.max_retries = max(0, max_retries)
        self.openai_client = openai_client or OpenAIClient(
            api_key=self.api_key,
            base_url=base_url or OPENAI_BASE_URL,
            model=self.model,
            timeout=self.timeout,
            max_retries=self.max_retries,
            http_client=http_client,
        )

    async def recognize_with_metadata(
        self,
        image_bytes: bytes,
        *,
        timeout: float | None = None,
        deadline: float | None = None,
        min_retry_headroom: float = 15.0,
        request_id: str | None = None,
    ) -> tuple[RecognizedPhoto, RecognitionMetadata]:
        """Recognize an image and return both parsed items and operational metadata."""
        if not self.api_key.strip():
            raise ExtractionUnavailableError(
                "OpenAI API key is missing or not configured."
            )
        start = time.monotonic()
        encoded, stats = await asyncio.to_thread(
            encode_image_to_base64,
            image_bytes,
            max_dim=self.max_dim,
            enhance_contrast=self.enhance_contrast,
            strict=True,
        )
        mime_type = str(stats.get("mime_type", "image/webp"))
        payload: dict[str, object] = {
            "model": self.model,
            "messages": [
                {
                    "role": "user",
                    "content": [
                        {"type": "text", "text": self.prompt},
                        {
                            "type": "image_url",
                            "image_url": {
                                "url": f"data:{mime_type};base64,{encoded}",
                                "detail": "high",
                            },
                        },
                    ],
                }
            ],
            "response_format": {"type": "json_object"},
            "max_completion_tokens": self.max_completion_tokens,
        }
        if self.reasoning_effort:
            payload["reasoning_effort"] = self.reasoning_effort
        response = await self.openai_client.create_raw_chat_completion(
            payload,
            timeout=timeout if timeout is not None else self.timeout,
            max_retries=self.max_retries,
            deadline=deadline,
            min_retry_headroom=min_retry_headroom,
        )
        choices = response.get("choices")
        if (
            not isinstance(choices, list)
            or not choices
            or not isinstance(choices[0], dict)
        ):
            raise ExtractionBadResponseError("OpenAI response missing choices.")
        first_choice = choices[0]
        raw_finish_reason = first_choice.get("finish_reason")
        finish_reason = (
            raw_finish_reason if isinstance(raw_finish_reason, str) else None
        )
        if finish_reason == "length":
            logger.warning(
                "ingredient photo truncated finish_reason=length request_id=%s model=%s max_dim=%s",
                request_id,
                self.model,
                self.max_dim,
            )
        message = first_choice.get("message")
        if (
            not isinstance(message, dict)
            or message.get("refusal")
            or not isinstance(message.get("content"), str)
        ):
            raise ExtractionBadResponseError("OpenAI response missing usable content.")
        cleaned_content = strip_markdown_json_fence(message["content"])
        try:
            decoded: object = json.loads(cleaned_content)
        except (json.JSONDecodeError, TypeError) as error:
            raise ExtractionBadResponseError(
                "OpenAI response was not valid JSON."
            ) from error
        photo = parse_recognized_photo(decoded)
        raw_usage_obj = response.get("usage")
        raw_usage: dict[str, object] = (
            dict(raw_usage_obj) if isinstance(raw_usage_obj, dict) else {}
        )
        prompt_details = raw_usage.get("prompt_tokens_details")
        completion_details = raw_usage.get("completion_tokens_details")
        cached_tokens = (
            _as_optional_int(prompt_details.get("cached_tokens"))
            if isinstance(prompt_details, dict)
            else None
        )
        reasoning_tokens = (
            _as_optional_int(completion_details.get("reasoning_tokens"))
            if isinstance(completion_details, dict)
            else None
        )
        prompt_tokens = _as_optional_int(raw_usage.get("prompt_tokens"))
        completion_tokens = _as_optional_int(raw_usage.get("completion_tokens"))
        latency_ms = (time.monotonic() - start) * 1000.0
        metadata = RecognitionMetadata(
            model=self.model,
            max_dim=self.max_dim,
            processed_width=_as_int(stats.get("processed_width")),
            processed_height=_as_int(stats.get("processed_height")),
            encoded_bytes=_as_int(stats.get("encoded_bytes")),
            mime_type=mime_type,
            finish_reason=finish_reason,
            prompt_tokens=prompt_tokens,
            completion_tokens=completion_tokens,
            reasoning_tokens=reasoning_tokens,
            cached_tokens=cached_tokens,
            raw_usage=raw_usage,
            latency_ms=latency_ms,
        )
        logger.info(
            "ingredient photo request_id=%s model=%s max_dim=%s prompt_tokens=%s "
            "completion_tokens=%s reasoning_tokens=%s cached_tokens=%s "
            "finish_reason=%s latency_ms=%.0f item_count=%s",
            request_id,
            self.model,
            self.max_dim,
            prompt_tokens,
            completion_tokens,
            reasoning_tokens,
            cached_tokens,
            finish_reason,
            latency_ms,
            len(photo.items),
        )
        return photo, metadata

    async def recognize(
        self,
        image_bytes: bytes,
        *,
        timeout: float | None = None,
        deadline: float | None = None,
        min_retry_headroom: float = 15.0,
        request_id: str | None = None,
    ) -> RecognizedPhoto:
        """Recognize an image and validate the model output."""
        photo, _ = await self.recognize_with_metadata(
            image_bytes,
            timeout=timeout,
            deadline=deadline,
            min_retry_headroom=min_retry_headroom,
            request_id=request_id,
        )
        return photo

    async def aclose(self) -> None:
        """Close the owned connection pool."""
        await self.openai_client.aclose()
