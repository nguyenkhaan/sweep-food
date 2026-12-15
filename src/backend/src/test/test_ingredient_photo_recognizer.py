"""Tests for ingredient photo recognition."""

import json
import logging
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
from src.core.setting import INGREDIENT_PHOTO_MAX_DIM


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
        (3, "TON", None),
        (300, "GRAM", 300.0),
        (0.5, "KG", 0.5),
        (500, "ML", 500.0),
        (1.5, "LITER", 1.5),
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
    assert body["max_completion_tokens"] == 4096


@pytest.mark.anyio
@pytest.mark.parametrize("max_dim", [720, None])
async def test_recognize_uses_configured_max_dim(
    monkeypatch: pytest.MonkeyPatch, max_dim: int | None
) -> None:
    from AI.extraction.photo import ingredient_photo_recognizer as module

    seen: list[tuple[int, bool, bool]] = []

    def encode(
        image: bytes,
        *,
        max_dim: int,
        enhance_contrast: bool = True,
        strict: bool = False,
    ) -> tuple[str, dict[str, object]]:
        seen.append((max_dim, enhance_contrast, strict))
        return "encoded", {
            "mime_type": "image/webp",
            "processed_width": 10,
            "processed_height": 10,
            "encoded_bytes": 7,
        }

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
    expected_dim = max_dim if max_dim is not None else INGREDIENT_PHOTO_MAX_DIM
    assert seen == [(expected_dim, False, True)]


@pytest.mark.anyio
async def test_recognize_without_key_raises_unavailable() -> None:
    recognizer = OpenAIIngredientPhotoRecognizer(api_key="")
    with pytest.raises(ExtractionUnavailableError):
        await recognizer.recognize(b"image")
    await recognizer.aclose()


@pytest.mark.anyio
async def test_recognize_with_metadata_returns_usage_details_and_dimensions(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    from AI.extraction.photo import ingredient_photo_recognizer as module

    monkeypatch.setattr(
        module,
        "encode_image_to_base64",
        lambda *args, **kwargs: (
            "encoded",
            {
                "mime_type": "image/webp",
                "processed_width": 800,
                "processed_height": 600,
                "encoded_bytes": 4321,
            },
        ),
    )
    usage_payload = {
        "prompt_tokens": 100,
        "completion_tokens": 50,
        "prompt_tokens_details": {"cached_tokens": 20},
        "completion_tokens_details": {"reasoning_tokens": 15},
    }

    def handler(request: httpx.Request) -> httpx.Response:
        return httpx.Response(
            200,
            json={
                "choices": [
                    {
                        "finish_reason": "stop",
                        "message": {
                            "content": '{"items":[{"name":"trứng gà"}],"has_opaque_containers":false}'
                        },
                    }
                ],
                "usage": usage_payload,
            },
        )

    async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as client:
        recognizer = module.OpenAIIngredientPhotoRecognizer(
            api_key="key", model="gpt-test", max_dim=1280, http_client=client
        )
        photo, metadata = await recognizer.recognize_with_metadata(b"image")

    assert len(photo.items) == 1
    assert metadata.model == "gpt-test"
    assert metadata.max_dim == 1280
    assert metadata.processed_width == 800
    assert metadata.processed_height == 600
    assert metadata.encoded_bytes == 4321
    assert metadata.mime_type == "image/webp"
    assert metadata.finish_reason == "stop"
    assert metadata.prompt_tokens == 100
    assert metadata.completion_tokens == 50
    assert metadata.reasoning_tokens == 15
    assert metadata.cached_tokens == 20
    assert metadata.raw_usage == usage_payload
    assert metadata.latency_ms >= 0.0


@pytest.mark.anyio
async def test_recognize_strips_markdown_json_fence(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    from AI.extraction.photo import ingredient_photo_recognizer as module

    monkeypatch.setattr(
        module,
        "encode_image_to_base64",
        lambda *args, **kwargs: (
            "encoded",
            {
                "mime_type": "image/webp",
                "processed_width": 10,
                "processed_height": 10,
                "encoded_bytes": 7,
            },
        ),
    )
    fenced = (
        '```json\n{"items":[{"name":"cà chua"}],"has_opaque_containers":false}\n```'
    )

    def handler(request: httpx.Request) -> httpx.Response:
        return httpx.Response(
            200,
            json={
                "choices": [{"finish_reason": "stop", "message": {"content": fenced}}]
            },
        )

    async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as client:
        recognizer = module.OpenAIIngredientPhotoRecognizer(
            api_key="key", http_client=client
        )
        photo = await recognizer.recognize(b"image")

    assert len(photo.items) == 1
    assert photo.items[0].name == "cà chua"


@pytest.mark.anyio
async def test_recognize_respects_constructor_reasoning_effort_override(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    from AI.extraction.photo import ingredient_photo_recognizer as module

    monkeypatch.setattr(
        module,
        "encode_image_to_base64",
        lambda *args, **kwargs: (
            "encoded",
            {
                "mime_type": "image/webp",
                "processed_width": 10,
                "processed_height": 10,
                "encoded_bytes": 7,
            },
        ),
    )
    bodies: list[dict[str, object]] = []

    def handler(request: httpx.Request) -> httpx.Response:
        bodies.append(json.loads(request.content))
        return httpx.Response(
            200, json={"choices": [{"message": {"content": '{"items": []}'}}]}
        )

    async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as client:
        low_rec = module.OpenAIIngredientPhotoRecognizer(
            api_key="key", reasoning_effort="low", http_client=client
        )
        await low_rec.recognize(b"image")

        none_rec = module.OpenAIIngredientPhotoRecognizer(
            api_key="key", reasoning_effort="", http_client=client
        )
        await none_rec.recognize(b"image")

    assert bodies[0]["reasoning_effort"] == "low"
    assert "reasoning_effort" not in bodies[1]


@pytest.mark.anyio
async def test_recognize_logs_warning_on_length_finish_reason(
    monkeypatch: pytest.MonkeyPatch, caplog: pytest.LogCaptureFixture
) -> None:
    from AI.extraction.photo import ingredient_photo_recognizer as module

    monkeypatch.setattr(
        module,
        "encode_image_to_base64",
        lambda *args, **kwargs: (
            "encoded",
            {
                "mime_type": "image/webp",
                "processed_width": 10,
                "processed_height": 10,
                "encoded_bytes": 7,
            },
        ),
    )

    def handler(request: httpx.Request) -> httpx.Response:
        return httpx.Response(
            200,
            json={
                "choices": [
                    {
                        "finish_reason": "length",
                        "message": {"content": '{"items":[{"name":"cà chu'},
                    }
                ]
            },
        )

    with caplog.at_level(logging.WARNING, logger=module.logger.name):
        async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as client:
            recognizer = module.OpenAIIngredientPhotoRecognizer(
                api_key="key", http_client=client
            )
            with pytest.raises(ExtractionBadResponseError):
                await recognizer.recognize_with_metadata(
                    b"image", request_id="req-trunc-1"
                )

    warnings = [r.message for r in caplog.records if r.levelno == logging.WARNING]
    assert any(
        "finish_reason=length" in msg and "req-trunc-1" in msg for msg in warnings
    )


@pytest.mark.parametrize(
    "box", [None, [], [0, 0, 0, 1], [0.9, 0, 0.2, 1], [True, 0, 1, 1], ["0", 1, 2, 3]]
)
def test_bad_box_does_not_drop_ingredient(box: object) -> None:
    result = parse_recognized_photo(
        {
            "items": [
                {"name": "sữa", "bounding_box": box},
                {"name": "táo", "bounding_box": [0, 0.2, 0.3, 0.8]},
            ]
        }
    )
    assert result.items[0].bounding_box is None
    assert result.items[1].bounding_box == (0, 0.2, 0.3, 0.8)
