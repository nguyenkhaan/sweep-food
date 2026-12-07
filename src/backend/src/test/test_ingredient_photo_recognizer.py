"""Tests for ingredient photo recognition."""

import json
from io import BytesIO

import httpx
import pytest
from PIL import Image

from AI.errors import ExtractionBadResponseError, ExtractionUnavailableError
from AI.extraction.photo.ingredient_photo_recognizer import (
    OpenAIIngredientPhotoRecognizer,
    PhotoConfidence,
    PhotoUnit,
    parse_recognized_photo,
)


def test_parse_full_payload() -> None:
    photo = parse_recognized_photo(
        {
            "items": [
                {
                    "name": " Rau muống ",
                    "quantity": None,
                    "unit": None,
                    "confidence": "high",
                    "note": "ngăn dưới",
                },
                {
                    "name": "trứng gà",
                    "quantity": 6,
                    "unit": "PIECE",
                    "confidence": "HIGH",
                    "note": "",
                },
            ],
            "has_opaque_containers": True,
        }
    )
    assert photo.items[0].name == "Rau muống"
    assert photo.items[0].confidence is PhotoConfidence.HIGH
    assert photo.items[1].quantity == 6
    assert photo.items[1].unit is PhotoUnit.PIECE
    assert photo.items[1].note is None
    assert photo.has_opaque_containers is True


def test_parse_drops_invalid_items() -> None:
    assert (
        parse_recognized_photo({"items": ["x", {"name": "a"}, {"name": "  "}]}).items
        == []
    )


def test_parse_unknown_confidence_is_low() -> None:
    photo = parse_recognized_photo({"items": [{"name": "trứng", "confidence": "sure"}]})
    assert photo.items[0].confidence is PhotoConfidence.LOW


@pytest.mark.parametrize(
    ("quantity", "unit", "expected"),
    [
        (3, "GRAM", None),
        (0, "PIECE", None),
        (2.7, "PIECE", 2),
        (float("inf"), "PACK", None),
        (0.5, "PIECE", None),
        (True, "PACK", None),
    ],
)
def test_parse_quantity_requires_valid_unit(
    quantity: object, unit: str, expected: float | None
) -> None:
    item = parse_recognized_photo(
        {"items": [{"name": "trứng", "quantity": quantity, "unit": unit}]}
    ).items[0]
    assert item.quantity == expected
    assert (item.unit is None) == (expected is None)


def test_parse_note_truncated_to_120() -> None:
    item = parse_recognized_photo(
        {"items": [{"name": "trứng", "note": "x" * 200}]}
    ).items[0]
    assert item.note == "x" * 120


@pytest.mark.parametrize("payload", [[], {"items": "x"}])
def test_parse_non_object_raises(payload: object) -> None:
    with pytest.raises(ExtractionBadResponseError):
        parse_recognized_photo(payload)


def test_parse_non_bool_opaque_is_false() -> None:
    assert not parse_recognized_photo(
        {"items": [], "has_opaque_containers": "yes"}
    ).has_opaque_containers


@pytest.mark.anyio
async def test_recognize_uses_dynamic_mime_type_from_encoder(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    from AI.extraction.photo import ingredient_photo_recognizer as module

    monkeypatch.setattr(
        module,
        "encode_image_to_base64",
        lambda *args, **kwargs: ("encoded", {"mime_type": "image/jpeg"}),
    )
    bodies: list[dict[str, object]] = []

    def handler(request: httpx.Request) -> httpx.Response:
        bodies.append(json.loads(request.content))
        return httpx.Response(
            200, json={"choices": [{"message": {"content": '{"items": []}'}}]}
        )

    async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as client:
        recognizer = module.OpenAIIngredientPhotoRecognizer(
            api_key="key", http_client=client
        )
        await recognizer.recognize(b"image")
    messages = bodies[0]["messages"]
    assert isinstance(messages, list)
    assert (
        messages[0]["content"][1]["image_url"]["url"]
        == "data:image/jpeg;base64,encoded"
    )


@pytest.mark.anyio
async def test_recognize_sends_high_detail_and_json_format() -> None:
    bodies: list[dict[str, object]] = []

    def handler(request: httpx.Request) -> httpx.Response:
        bodies.append(json.loads(request.content))
        return httpx.Response(
            200,
            json={
                "choices": [
                    {
                        "message": {
                            "content": '{"items":[{"name":"trứng"}],"has_opaque_containers":false}'
                        }
                    }
                ],
                "usage": {"prompt_tokens": 1, "completion_tokens": 2},
            },
        )

    buffer = BytesIO()
    Image.new("RGB", (10, 10)).save(buffer, "PNG")
    async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as client:
        recognizer = OpenAIIngredientPhotoRecognizer(
            api_key="key", http_client=client, prompt="P"
        )
        photo = await recognizer.recognize(buffer.getvalue())
        await recognizer.aclose()
    assert photo.items[0].name == "trứng"
    body = bodies[0]
    assert body["response_format"] == {"type": "json_object"}
    messages = body["messages"]
    assert isinstance(messages, list)
    content = messages[0]["content"]
    assert content[0]["text"] == "P"
    assert content[1]["image_url"]["detail"] == "high"
    assert body["max_completion_tokens"] == 2048


@pytest.mark.anyio
@pytest.mark.parametrize("max_dim", [720, None])
async def test_recognize_uses_configured_max_dim(
    monkeypatch: pytest.MonkeyPatch, max_dim: int | None
) -> None:
    from AI.extraction.photo import ingredient_photo_recognizer as module

    seen: list[int] = []

    def encode(image: bytes, *, max_dim: int) -> tuple[str, dict[str, object]]:
        seen.append(max_dim)
        return "encoded", {}

    monkeypatch.setattr(module, "encode_image_to_base64", encode)
    async with httpx.AsyncClient(
        transport=httpx.MockTransport(
            lambda request: httpx.Response(
                200, json={"choices": [{"message": {"content": '{"items": []}'}}]}
            )
        )
    ) as client:
        recognizer = module.OpenAIIngredientPhotoRecognizer(
            api_key="key", max_dim=max_dim, http_client=client
        )
        await recognizer.recognize(b"image")
    assert seen == [max_dim if max_dim is not None else module.INGREDIENT_PHOTO_MAX_DIM]


@pytest.mark.anyio
async def test_recognize_without_key_raises_unavailable() -> None:
    recognizer = OpenAIIngredientPhotoRecognizer(api_key="")
    with pytest.raises(ExtractionUnavailableError):
        await recognizer.recognize(b"image")
    await recognizer.aclose()
