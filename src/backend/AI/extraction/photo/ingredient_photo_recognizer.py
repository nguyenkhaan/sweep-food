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
from AI.llm.openai_client import OpenAIClient
from src.core.setting import (
    INGREDIENT_PHOTO_MAX_DIM,
    OPENAI_API_KEY,
    OPENAI_BASE_URL,
    OPENAI_INGREDIENT_PHOTO_MODEL,
    OPENAI_OCR_REASONING_EFFORT,
    OPENAI_TIMEOUT_SECONDS,
)

logger = logging.getLogger(__name__)

INGREDIENT_PHOTO_PROMPT: Final[str] = (
    "List each distinct visible raw ingredient or unprepared food once. "
    "Do not guess contents of closed or opaque containers or unreadable bottles and jars; "
    "set has_opaque_containers to true if present. Ignore cooked dishes and non-food objects. "
    "Use common lowercase Vietnamese names without quantities. Supply quantity only when "
    "clearly countable with unit PIECE or PACK; otherwise both are null. Never estimate weight. "
    "Set confidence to HIGH, MEDIUM, or LOW. Note is a short Vietnamese description of "
    "location or packaging, about 60 characters, or null. Return only JSON: "
    '{"items": [{"name": "string", "quantity": null, "unit": null, '
    '"confidence": "HIGH|MEDIUM|LOW", "note": null}], "has_opaque_containers": false}.'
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
    """Countable units recognized from a photo."""

    PIECE = "PIECE"
    PACK = "PACK"


@dataclass(frozen=True)
class RecognizedItem:
    """One visible ingredient."""

    name: str
    quantity: float | None
    unit: PhotoUnit | None
    confidence: PhotoConfidence
    note: str | None


@dataclass(frozen=True)
class RecognizedPhoto:
    """Recognized ingredients and visibility information."""

    items: list[RecognizedItem]
    has_opaque_containers: bool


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
            quantity = floor(value) if unit is PhotoUnit.PIECE else float(value)
        if quantity is None or quantity <= 0:
            quantity, unit = None, None
        raw_note = raw.get("note")
        note = raw_note.strip()[:120] or None if isinstance(raw_note, str) else None
        items.append(RecognizedItem(name, quantity, unit, confidence, note))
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
        http_client: httpx.AsyncClient | None = None,
        openai_client: OpenAIClient | None = None,
    ) -> None:
        self.api_key = api_key if api_key is not None else OPENAI_API_KEY
        self.model = model or OPENAI_INGREDIENT_PHOTO_MODEL
        self.timeout = timeout if timeout is not None else float(OPENAI_TIMEOUT_SECONDS)
        self.max_dim = max_dim if max_dim is not None else INGREDIENT_PHOTO_MAX_DIM
        self.prompt = prompt if prompt is not None else INGREDIENT_PHOTO_PROMPT
        self.openai_client = openai_client or OpenAIClient(
            api_key=self.api_key,
            base_url=base_url or OPENAI_BASE_URL,
            model=self.model,
            timeout=self.timeout,
            http_client=http_client,
        )

    async def recognize(self, image_bytes: bytes) -> RecognizedPhoto:
        """Recognize an image and validate the model output."""
        if not self.api_key.strip():
            raise ExtractionUnavailableError(
                "OpenAI API key is missing or not configured."
            )
        start = time.monotonic()
        encoded, stats = await asyncio.to_thread(
            encode_image_to_base64, image_bytes, max_dim=self.max_dim
        )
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
                                "url": f"data:{stats.get('mime_type', 'image/webp')};base64,{encoded}",
                                "detail": "high",
                            },
                        },
                    ],
                }
            ],
            "response_format": {"type": "json_object"},
            "max_completion_tokens": 2048,
        }
        if OPENAI_OCR_REASONING_EFFORT:
            payload["reasoning_effort"] = OPENAI_OCR_REASONING_EFFORT
        response = await self.openai_client.create_raw_chat_completion(
            payload, timeout=self.timeout
        )
        choices = response.get("choices")
        if (
            not isinstance(choices, list)
            or not choices
            or not isinstance(choices[0], dict)
        ):
            raise ExtractionBadResponseError("OpenAI response missing choices.")
        message = choices[0].get("message")
        if (
            not isinstance(message, dict)
            or message.get("refusal")
            or not isinstance(message.get("content"), str)
        ):
            raise ExtractionBadResponseError("OpenAI response missing usable content.")
        try:
            decoded: object = json.loads(message["content"])
        except (json.JSONDecodeError, TypeError) as error:
            raise ExtractionBadResponseError(
                "OpenAI response was not valid JSON."
            ) from error
        photo = parse_recognized_photo(decoded)
        usage = response.get("usage")
        if not isinstance(usage, dict):
            usage = {}
        logger.info(
            "ingredient photo model=%s max_dim=%s prompt_tokens=%s completion_tokens=%s latency_ms=%.0f item_count=%s",
            self.model,
            self.max_dim,
            usage.get("prompt_tokens"),
            usage.get("completion_tokens"),
            (time.monotonic() - start) * 1000,
            len(photo.items),
        )
        return photo

    async def aclose(self) -> None:
        """Close the owned connection pool."""
        await self.openai_client.aclose()
