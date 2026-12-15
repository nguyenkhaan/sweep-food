"""API contract tests for experimental extraction routes."""

from __future__ import annotations

import json
from collections.abc import Generator
from io import BytesIO
from typing import Any
from unittest.mock import AsyncMock, Mock
from uuid import UUID

import httpx
import pytest
from PIL import Image

from AI.extraction.asr.groq_whisper import GroqWhisperClient
from AI.extraction.ocr.image_guard import (
    GUARD_PROMPT,
    INGREDIENTS_PHOTO_ACCEPTED,
    OCR_ACCEPTED,
    GuardVerdict,
    ImageCategory,
    OpenAIImageGuard,
)
from AI.extraction.ocr.openai_vision_ocr import OpenAIVisionOCR
from AI.extraction.photo.ingredient_photo_recognizer import (
    PhotoConfidence,
    PhotoUnit,
    RecognizedItem,
    RecognizedPhoto,
)
from AI.extraction.service import AIExtractionService
from src.app import app
from src.core.setting import OPENAI_OCR_REASONING_EFFORT
from src.db import get_db_session
from src.middleware.auth_middleware import AuthenticatedUser, require_authentication
from src.model.enum_model import UserRole
from src.module.extractions.extraction_dependency import get_extraction_service
from src.module.extractions.extraction_service import ExtractionService

USER_ID = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5a051")
MILK_ID = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5a0a1")


class _MasterRows:
    """Rows returned by the fake master-ingredient lookup."""

    def __init__(self, rows: list[tuple[Any, ...]]) -> None:
        self._rows = rows

    def all(self) -> list[tuple[Any, ...]]:
        return self._rows


class FakeMasterSession:
    """Resolve only the Milk catalog code, as the master_ingredients table would."""

    async def execute(self, _statement: object) -> _MasterRows:
        return _MasterRows([("10001", MILK_ID, "Sữa & sản phẩm từ sữa")])


def make_extraction_service(ai_service: Any) -> ExtractionService:
    """Build the service with a fake master lookup and a stubbed AI service."""
    return ExtractionService(FakeMasterSession(), ai_service=ai_service)  # type: ignore[arg-type]


class AcceptingGuard:
    """Image guard stub that accepts every image."""

    async def classify(
        self,
        image_bytes: bytes,
        *,
        timeout: float | None = None,
        deadline: float | None = None,
        strict: bool = False,
    ) -> GuardVerdict:
        del image_bytes, timeout, deadline, strict
        return GuardVerdict(ImageCategory.FOOD_LABEL, 0.99, "")


class IngredientsPhotoGuard:
    """Return an ingredients photo verdict."""

    async def classify(
        self,
        image_bytes: bytes,
        *,
        timeout: float | None = None,
        deadline: float | None = None,
        strict: bool = False,
    ) -> GuardVerdict:
        del image_bytes, timeout, deadline, strict
        return GuardVerdict(ImageCategory.INGREDIENTS_PHOTO, 0.95, "")


class RejectingGuard:
    """Image guard stub that rejects every image."""

    async def classify(
        self,
        image_bytes: bytes,
        *,
        timeout: float | None = None,
        deadline: float | None = None,
        strict: bool = False,
    ) -> GuardVerdict:
        del image_bytes, timeout, deadline, strict
        return GuardVerdict(ImageCategory.OTHER, 0.97, "Ảnh chụp phong cảnh.")


class FakeAIExtractionService:
    """Return deterministic extraction results without network access."""

    async def process_receipt_input(
        self,
        image_bytes: bytes,
        filename: str = "receipt.jpg",
    ) -> dict[str, Any]:
        del image_bytes
        if "invoice" in filename:
            return {
                "status": "success",
                "source": "receipt",
                "store_name": "Test Grocery",
                "raw_text": "Milk 500g\nBread",
                "items": [
                    {
                        "name": "Whole Milk",
                        "raw_name": "MILK",
                        "code": "10001",
                        "category": "Dairy",
                        "quantity_g": 500.0,
                        "quantity_source": "extracted",
                        "nutrition": {"energy_kcal": 74.0},
                        "freshness_guide": {"storage_tips": ["Keep cold"]},
                        "is_staple": False,
                    },
                    {
                        "name": "Bread",
                        "raw_name": "BREAD",
                        "code": "20001",
                        "category": "Grains",
                        "quantity_g": 250.0,
                        "quantity_source": "estimated",
                        "is_staple": False,
                    },
                ],
            }
        if "suspicious" in filename:
            return {
                "status": "success",
                "source": "label",
                "raw_text": "KLT: 0.296 kg\nNSX: 01/10/2026\nHSD: 04/10/2026",
                "items": [
                    {
                        "name": "Ground Pork",
                        "raw_name": "THIT HEO XAY",
                        "code": "20002",
                        "category": "Meat",
                        "quantity_g": 296.0,
                        "quantity_source": "extracted",
                        "production_date": "01/10/2026",
                        "expiry_date": "04/10/2026",
                        "expiry_check": "suspicious",
                        "confidence": 0.95,
                        "is_staple": False,
                    }
                ],
            }
        return {
            "status": "success",
            "source": "label",
            "raw_text": "Milk 500g",
            "items": [
                {
                    "name": "Whole Milk",
                    "raw_name": "MILK",
                    "code": "10001",
                    "category": "Dairy",
                    "quantity_g": 500.0,
                    "quantity_source": "extracted",
                    "production_date": "28/08/2026",
                    "expiry_date": "05/09/2026",
                    "confidence": 0.95,
                    "nutrition": {"energy_kcal": 74.0},
                    "freshness_guide": {"storage_tips": ["Keep cold"]},
                    "is_staple": False,
                }
            ],
        }

    async def process_voice_input(
        self,
        audio_bytes: bytes | None = None,
        transcript: str | None = None,
        filename: str = "audio.wav",
    ) -> dict[str, Any]:
        del audio_bytes, transcript, filename
        return {
            "status": "success",
            "engine": "groq_whisper_turbo",
            "transcript": "năm trăm gram sữa tươi",
            "items": [
                {
                    "name": "Milk",
                    "raw_name": "sữa",
                    "code": "10001",
                    "category": "Dairy",
                    "quantity_g": 500.0,
                    "quantity_source": "extracted",
                    "confidence": 0.92,
                    "nutrition": {"energy_kcal": 74.0},
                    "freshness_guide": {"storage_tips": ["Keep cold"]},
                    "is_staple": False,
                }
            ],
        }

    async def process_text_input(self, text: str) -> dict[str, Any]:
        """Resolve typed text to one catalog item plus a second omitted item."""
        return {
            "status": "success",
            "engine": "smart_parser",
            "text": text,
            "items": [
                {
                    "name": "Milk",
                    "raw_name": "sua tuoi",
                    "code": "10001",
                    "quantity_g": 200.0,
                    "quantity_source": "estimated",
                    "confidence": 0.95,
                },
                {"name": "Bread", "raw_name": "banh mi", "code": None},
            ],
        }


@pytest.fixture()
def _override_extraction_deps() -> Generator[None]:
    """Override authentication and extraction service dependency for contract tests."""

    async def get_user() -> AuthenticatedUser:
        return AuthenticatedUser(USER_ID, (UserRole.USER,))

    def get_fake_service() -> ExtractionService:
        return make_extraction_service(FakeAIExtractionService())

    app.dependency_overrides[require_authentication] = get_user
    app.dependency_overrides[get_extraction_service] = get_fake_service
    yield
    app.dependency_overrides.pop(require_authentication, None)
    app.dependency_overrides.pop(get_extraction_service, None)


@pytest.mark.anyio
async def test_ocr_label_route_returns_200_with_mock_data(
    api_client: httpx.AsyncClient,
    _override_extraction_deps: None,
) -> None:
    """POST /extractions/ocr/label maps a typed AI response."""
    fake_image = BytesIO(b"\x89PNG fake image content")
    response = await api_client.post(
        "/api/extractions/ocr/label",
        files={"file": ("label.png", fake_image, "image/png")},
    )
    assert response.status_code == 200
    body = response.json()
    assert body["status"] == "SUCCEEDED"
    assert body["provider"] == "SWEEP_FOOD_AI"
    assert body["persisted"] is False
    assert body["fields"]["ingredient_name"] == "Whole Milk"
    assert body["fields"]["raw_name"] == "MILK"
    assert body["fields"]["master_ingredient_id"] == str(MILK_ID)
    assert body["fields"]["category"] == "Sữa & sản phẩm từ sữa"
    assert set(body["fields"]) == {
        "ingredient_name",
        "raw_name",
        "master_ingredient_id",
        "category",
        "quantity",
        "unit",
        "packaged_at",
        "expires_at",
    }
    assert body["fields"]["quantity"] == 500.0
    assert body["fields"]["unit"] == "GRAM"
    assert body["fields"]["packaged_at"] == "2026-08-28"
    assert body["fields"]["expires_at"] == "2026-09-05"
    assert body["confidence"]["ingredient_name"] == 0.95
    assert body["warnings"] == []


@pytest.mark.anyio
async def test_ocr_label_warns_when_ai_flags_suspicious_expiry(
    api_client: httpx.AsyncClient,
    _override_extraction_deps: None,
) -> None:
    """A flagged HSD is kept as read but surfaced as a warning."""
    fake_image = BytesIO(b"\x89PNG fake image content")
    response = await api_client.post(
        "/api/extractions/ocr/label",
        files={"file": ("suspicious.png", fake_image, "image/png")},
    )
    assert response.status_code == 200
    body = response.json()
    assert body["status"] == "PARTIAL"
    assert body["fields"]["expires_at"] == "2026-10-04"
    assert body["warnings"] == ["EXPIRY_DATE_SUSPICIOUS"]


@pytest.mark.anyio
async def test_ocr_label_rejects_invalid_image_type(
    api_client: httpx.AsyncClient,
    _override_extraction_deps: None,
) -> None:
    """POST /extractions/ocr/label rejects non-image MIME types."""
    fake_file = BytesIO(b"not an image")
    response = await api_client.post(
        "/api/extractions/ocr/label",
        files={"file": ("test.exe", fake_file, "application/x-executable")},
    )
    assert response.status_code == 422
    assert "not allowed" in response.json()["detail"]


@pytest.mark.anyio
async def test_ocr_label_rejects_oversized_image(
    api_client: httpx.AsyncClient,
    _override_extraction_deps: None,
) -> None:
    """POST /extractions/ocr/label rejects images exceeding size limit."""
    large_content = b"\x89PNG" + b"\x00" * 6_000_000
    fake_image = BytesIO(large_content)
    response = await api_client.post(
        "/api/extractions/ocr/label",
        files={"file": ("large.png", fake_image, "image/png")},
    )
    assert response.status_code == 422
    assert "exceeds" in response.json()["detail"]


@pytest.mark.anyio
async def test_ocr_invoice_route_returns_200_with_mock_data(
    api_client: httpx.AsyncClient,
    _override_extraction_deps: None,
) -> None:
    """POST /extractions/ocr/invoice returns an honest partial result."""
    fake_image = BytesIO(b"\x89PNG fake invoice image")
    response = await api_client.post(
        "/api/extractions/ocr/invoice",
        files={"file": ("invoice.png", fake_image, "image/png")},
    )
    assert response.status_code == 200
    body = response.json()
    assert body["status"] == "PARTIAL"
    assert body["provider"] == "SWEEP_FOOD_AI"
    assert body["persisted"] is False
    assert isinstance(body["fields"]["line_items"], list)
    assert len(body["fields"]["line_items"]) == 2
    assert body["fields"]["line_items"][0]["master_ingredient_id"] == str(MILK_ID)
    assert body["fields"]["line_items"][0]["category"] == "Sữa & sản phẩm từ sữa"
    assert body["fields"]["line_items"][1]["master_ingredient_id"] is None
    assert body["fields"]["line_items"][1]["category"] is None
    assert set(body["fields"]["line_items"][0]) == {
        "name",
        "raw_name",
        "master_ingredient_id",
        "category",
        "quantity",
        "unit",
        "unit_price",
        "total_price",
    }
    assert body["fields"]["line_items"][0]["name"] == "Whole Milk"
    assert body["fields"]["line_items"][0]["raw_name"] == "MILK"
    assert body["fields"]["line_items"][0]["quantity"] == 500.0
    assert body["fields"]["line_items"][1]["quantity"] is None
    assert body["fields"]["total_amount"] is None
    assert body["fields"]["currency"] is None
    assert body["fields"]["vendor_name"] == "Test Grocery"
    assert "INVOICE_FINANCIAL_FIELDS_NOT_AVAILABLE" in body["warnings"]


@pytest.mark.anyio
async def test_ocr_invoice_rejects_invalid_image_type(
    api_client: httpx.AsyncClient,
    _override_extraction_deps: None,
) -> None:
    """POST /extractions/ocr/invoice rejects non-image MIME types."""
    fake_file = BytesIO(b"not an image")
    response = await api_client.post(
        "/api/extractions/ocr/invoice",
        files={"file": ("test.pdf", fake_file, "application/pdf")},
    )
    assert response.status_code == 422
    assert "not allowed" in response.json()["detail"]


@pytest.mark.anyio
async def test_asr_route_returns_200_with_mock_data(
    api_client: httpx.AsyncClient,
    _override_extraction_deps: None,
) -> None:
    """POST /extractions/asr maps the first typed AI item."""
    fake_audio = BytesIO(b"\xff\xfb\x90\x00 fake audio content")
    response = await api_client.post(
        "/api/extractions/asr",
        files={"file": ("voice.mp3", fake_audio, "audio/mpeg")},
    )
    assert response.status_code == 200
    body = response.json()
    assert body["status"] == "SUCCEEDED"
    assert body["provider"] == "SWEEP_FOOD_AI"
    assert body["persisted"] is False
    assert "sữa" in body["raw_text"].lower()
    assert body["fields"]["ingredient_name"] == "Milk"
    assert body["fields"]["raw_name"] == "sữa"
    assert body["fields"]["master_ingredient_id"] == str(MILK_ID)
    assert body["fields"]["category"] == "Sữa & sản phẩm từ sữa"
    assert set(body["fields"]) == {
        "ingredient_name",
        "raw_name",
        "master_ingredient_id",
        "category",
        "quantity",
        "unit",
        "packaged_at",
        "expires_at",
    }
    assert body["fields"]["quantity"] == 500.0
    assert body["fields"]["unit"] == "GRAM"
    assert body["confidence"]["ingredient_name"] == 0.92


@pytest.mark.anyio
async def test_text_route_returns_matched_ingredient_without_estimated_quantity(
    api_client: httpx.AsyncClient,
    _override_extraction_deps: None,
) -> None:
    """POST /extractions/text keeps the catalog match but never reports a guessed quantity."""
    response = await api_client.post(
        "/api/extractions/text", json={"text": "  sua tuoi  "}
    )

    assert response.status_code == 200
    body = response.json()
    assert body["status"] == "PARTIAL"
    assert body["raw_text"] == "sua tuoi"
    assert body["fields"]["ingredient_name"] == "Milk"
    assert body["fields"]["master_ingredient_id"] == str(MILK_ID)
    assert body["fields"]["category"] == "Sữa & sản phẩm từ sữa"
    assert body["fields"]["quantity"] is None
    assert body["fields"]["unit"] is None
    assert body["warnings"] == ["ADDITIONAL_ITEMS_OMITTED", "QUANTITY_NOT_EXTRACTED"]


@pytest.mark.anyio
@pytest.mark.parametrize("payload", [{"text": "   "}, {"text": "x" * 501}, {}])
async def test_text_route_rejects_blank_oversized_or_missing_text(
    api_client: httpx.AsyncClient,
    _override_extraction_deps: None,
    payload: dict[str, str],
) -> None:
    """The text endpoint bounds its input before reaching the smart parser."""
    response = await api_client.post("/api/extractions/text", json=payload)

    assert response.status_code == 422


@pytest.mark.anyio
@pytest.mark.parametrize(("text", "name", "quantity", "unit"), [
    ("thịt ba rọi 500g", "ba chỉ", 500, "GRAM"),
    ("2 muỗng canh đường", "đường", 25.2, "GRAM"),
    ("nước mắm 1/2 thìa cà phê", "nước mắm", 3, "GRAM"),
    ("1,5 muỗng canh bột năng", "bột năng", 12, "GRAM"),
    ("2 quả cà chua", "cà chua", 220, "GRAM"),
    ("nửa củ hành tây", "hành tây", 75, "GRAM"),
    ("1 muỗng cà phê cà chua", "cà chua", 5, "ML"),
])
async def test_text_route_runs_the_real_smart_parser(
    api_client: httpx.AsyncClient,
    text: str, name: str, quantity: float, unit: str,
) -> None:
    """Typed text with a quantity resolves through the bundled catalog parser."""
    from AI.catalog.snapshot import load_snapshot_from_bundle
    from AI.extraction.pantry_parser import CatalogPantryParser

    async def get_user() -> AuthenticatedUser:
        return AuthenticatedUser(USER_ID, (UserRole.USER,))

    snapshot = load_snapshot_from_bundle()
    ai_service = AIExtractionService(
        pantry_parser=CatalogPantryParser(
            master_alias_index=snapshot.master_alias_index,
            master_by_code=snapshot.master_by_code,
        )
    )
    app.dependency_overrides[require_authentication] = get_user
    app.dependency_overrides[get_extraction_service] = lambda: make_extraction_service(
        ai_service
    )
    try:
        response = await api_client.post(
            "/api/extractions/text", json={"text": text}
        )
    finally:
        app.dependency_overrides.pop(require_authentication, None)
        app.dependency_overrides.pop(get_extraction_service, None)

    assert response.status_code == 200
    fields = response.json()["fields"]
    assert name in fields["ingredient_name"].lower()
    assert fields["raw_name"]
    assert fields["quantity"] == pytest.approx(quantity)
    assert fields["unit"] == unit


@pytest.mark.anyio
async def test_text_route_returns_null_category_when_unmatched(
    api_client: httpx.AsyncClient,
) -> None:
    """When typed text does not match any catalog item, category is null."""
    from AI.catalog.snapshot import load_snapshot_from_bundle
    from AI.extraction.pantry_parser import CatalogPantryParser

    snapshot = load_snapshot_from_bundle()
    ai_service = AIExtractionService(
        pantry_parser=CatalogPantryParser(
            master_alias_index=snapshot.master_alias_index,
            master_by_code=snapshot.master_by_code,
        )
    )

    async def get_user() -> AuthenticatedUser:
        return AuthenticatedUser(USER_ID, (UserRole.USER,))

    app.dependency_overrides[require_authentication] = get_user
    app.dependency_overrides[get_extraction_service] = lambda: make_extraction_service(
        ai_service
    )
    try:
        response = await api_client.post(
            "/api/extractions/text",
            json={"text": "mon an la khong co trong catalog 123"},
        )
    finally:
        app.dependency_overrides.pop(require_authentication, None)
        app.dependency_overrides.pop(get_extraction_service, None)

    assert response.status_code == 200
    fields = response.json()["fields"]
    assert fields["master_ingredient_id"] is None
    assert fields["category"] is None


@pytest.mark.anyio
async def test_asr_rejects_invalid_audio_type(
    api_client: httpx.AsyncClient,
    _override_extraction_deps: None,
) -> None:
    """POST /extractions/asr rejects non-audio MIME types."""
    fake_file = BytesIO(b"not audio")
    response = await api_client.post(
        "/api/extractions/asr",
        files={"file": ("test.txt", fake_file, "text/plain")},
    )
    assert response.status_code == 422
    assert "not allowed" in response.json()["detail"]


@pytest.mark.anyio
async def test_asr_rejects_oversized_audio(
    api_client: httpx.AsyncClient,
    _override_extraction_deps: None,
) -> None:
    """POST /extractions/asr rejects audio exceeding size limit."""
    large_content = b"\xff\xfb" + b"\x00" * 11_000_000
    fake_audio = BytesIO(large_content)
    response = await api_client.post(
        "/api/extractions/asr",
        files={"file": ("large.mp3", fake_audio, "audio/mpeg")},
    )
    assert response.status_code == 422
    assert "exceeds" in response.json()["detail"]


@pytest.mark.anyio
async def test_barcode_route_returns_200_with_mock_data(
    api_client: httpx.AsyncClient,
    _override_extraction_deps: None,
) -> None:
    """POST /extractions/barcode returns mock product lookup fields."""
    response = await api_client.post(
        "/api/extractions/barcode",
        params={"barcode": "8934608001004"},
    )
    assert response.status_code == 200
    body = response.json()
    assert body["status"] == "SUCCEEDED"
    assert body["provider"] == "MOCK_BARCODE"
    assert body["persisted"] is False
    assert body["fields"]["barcode"] == "8934608001004"
    assert body["fields"]["product_name"] == "Whole Milk"
    assert body["fields"]["brand"] == "Dairy Farm"
    assert body["fields"]["ingredient_name"] == "Whole Milk"
    assert body["fields"]["price"] == 35000.0


@pytest.mark.anyio
async def test_barcode_openapi_uses_bearer_security() -> None:
    """Swagger exposes the protected barcode endpoint with bearer auth."""
    schema = app.openapi()
    paths = schema["paths"]
    assert isinstance(paths, dict)
    barcode_path = "/api/extractions/barcode"
    assert barcode_path in paths
    route = paths[barcode_path]
    assert isinstance(route, dict)
    post_op = route["post"]
    assert isinstance(post_op, dict)
    assert post_op["security"] == [{"BearerAuth": []}]


def test_all_extraction_openapi_paths_exist() -> None:
    """All four extraction endpoints are registered in OpenAPI."""
    schema = app.openapi()
    paths = schema["paths"]
    assert isinstance(paths, dict)
    expected_paths = [
        "/api/extractions/ocr/label",
        "/api/extractions/ocr/invoice",
        "/api/extractions/asr",
        "/api/extractions/barcode",
    ]
    for expected_path in expected_paths:
        assert expected_path in paths, f"{expected_path} missing from OpenAPI"


# =========================================================================
# MockTransport-backed Route Tests (OpenAI OCR & Groq Whisper Error Mapping)
# =========================================================================


@pytest.mark.anyio
async def test_ocr_label_route_openai_success(
    api_client: httpx.AsyncClient,
) -> None:
    """POST /extractions/ocr/label returns 200 with MockTransport OpenAI response."""

    async def get_user() -> AuthenticatedUser:
        return AuthenticatedUser(USER_ID, (UserRole.USER,))

    mock_resp = {
        "choices": [
            {
                "message": {
                    "content": (
                        '{"store_name": "Bách Hóa Xanh", "raw_text": "Cải thìa 500g", '
                        '"items": [{"name": "Cải thìa", "quantity_g": 500.0, "expiry_date": "20/12/2026"}]}'
                    )
                }
            }
        ]
    }

    mock_transport = httpx.MockTransport(
        lambda req: httpx.Response(200, json=mock_resp)
    )
    mock_client = httpx.AsyncClient(transport=mock_transport)
    ocr_client = OpenAIVisionOCR(api_key="test-key", http_client=mock_client)
    ai_service = AIExtractionService(
        ocr_client=ocr_client, image_guard=AcceptingGuard()
    )  # type: ignore[arg-type]
    app.dependency_overrides[require_authentication] = get_user
    app.dependency_overrides[get_extraction_service] = lambda: make_extraction_service(
        ai_service
    )

    try:
        fake_img = BytesIO(b"\x89PNG test image")
        resp = await api_client.post(
            "/api/extractions/ocr/label",
            files={"file": ("label.png", fake_img, "image/png")},
        )
        assert resp.status_code == 200
        data = resp.json()
        assert data["status"] in ("SUCCEEDED", "PARTIAL")
        assert data["fields"]["ingredient_name"] == "Cải thìa"
        assert data["fields"]["quantity"] == 500.0
    finally:
        app.dependency_overrides.pop(require_authentication, None)
        app.dependency_overrides.pop(get_extraction_service, None)
        await mock_client.aclose()


def _png_bytes() -> bytes:
    """Return a tiny valid PNG so image preprocessing succeeds."""
    buffer = BytesIO()
    Image.new("RGB", (32, 32), "white").save(buffer, "PNG")
    return buffer.getvalue()


@pytest.mark.anyio
@pytest.mark.parametrize(
    ("effort", "expected"),
    [(None, OPENAI_OCR_REASONING_EFFORT), ("high", "high"), ("", None)],
)
async def test_ocr_sends_reasoning_effort_only_when_configured(
    effort: str | None,
    expected: str | None,
) -> None:
    """OCR uses configured reasoning; an empty value omits the request field."""
    bodies: list[dict[str, Any]] = []

    def handler(request: httpx.Request) -> httpx.Response:
        bodies.append(json.loads(request.content))
        return httpx.Response(
            200,
            json={
                "choices": [{"message": {"content": '{"raw_text": "x", "items": []}'}}]
            },
        )

    http_client = httpx.AsyncClient(transport=httpx.MockTransport(handler))
    ocr = OpenAIVisionOCR(
        api_key="test-key",
        model="gpt-5.6-terra",
        reasoning_effort=effort,
        http_client=http_client,
    )
    try:
        await ocr.recognize_image_bytes(_png_bytes())
    finally:
        await http_client.aclose()

    assert bodies[0]["model"] == "gpt-5.6-terra"
    assert bodies[0].get("reasoning_effort") == expected
    assert "max_tokens" not in bodies[0]
    assert "temperature" not in bodies[0]


@pytest.mark.anyio
async def test_ocr_label_route_openai_timeout_maps_to_504(
    api_client: httpx.AsyncClient,
) -> None:
    """POST /extractions/ocr/label maps OpenAI timeout to HTTP 504."""

    async def get_user() -> AuthenticatedUser:
        return AuthenticatedUser(USER_ID, (UserRole.USER,))

    def timeout_handler(req: httpx.Request) -> httpx.Response:
        raise httpx.ReadTimeout("Request timed out", request=req)

    mock_transport = httpx.MockTransport(timeout_handler)
    mock_client = httpx.AsyncClient(transport=mock_transport)
    ocr_client = OpenAIVisionOCR(api_key="test-key", http_client=mock_client)
    ai_service = AIExtractionService(
        ocr_client=ocr_client, image_guard=AcceptingGuard()
    )  # type: ignore[arg-type]

    app.dependency_overrides[require_authentication] = get_user
    app.dependency_overrides[get_extraction_service] = lambda: make_extraction_service(
        ai_service
    )

    try:
        fake_img = BytesIO(b"\x89PNG test image")
        resp = await api_client.post(
            "/api/extractions/ocr/label",
            files={"file": ("label.png", fake_img, "image/png")},
        )
        assert resp.status_code == 504
        assert "timed out" in resp.json()["detail"].lower()
    finally:
        app.dependency_overrides.pop(require_authentication, None)
        app.dependency_overrides.pop(get_extraction_service, None)
        await mock_client.aclose()


@pytest.mark.anyio
async def test_ocr_label_route_openai_service_unavailable_maps_to_503(
    api_client: httpx.AsyncClient,
) -> None:
    """POST /extractions/ocr/label maps 503 or connect error to HTTP 503."""

    async def get_user() -> AuthenticatedUser:
        return AuthenticatedUser(USER_ID, (UserRole.USER,))

    def error_handler(req: httpx.Request) -> httpx.Response:
        return httpx.Response(503, text="Service Unavailable", request=req)

    mock_transport = httpx.MockTransport(error_handler)
    mock_client = httpx.AsyncClient(transport=mock_transport)
    ocr_client = OpenAIVisionOCR(api_key="test-key", http_client=mock_client)
    ai_service = AIExtractionService(
        ocr_client=ocr_client, image_guard=AcceptingGuard()
    )  # type: ignore[arg-type]

    app.dependency_overrides[require_authentication] = get_user
    app.dependency_overrides[get_extraction_service] = lambda: make_extraction_service(
        ai_service
    )

    try:
        fake_img = BytesIO(b"\x89PNG test image")
        resp = await api_client.post(
            "/api/extractions/ocr/label",
            files={"file": ("label.png", fake_img, "image/png")},
        )
        assert resp.status_code == 503
        assert "unavailable" in resp.json()["detail"].lower()
    finally:
        app.dependency_overrides.pop(require_authentication, None)
        app.dependency_overrides.pop(get_extraction_service, None)
        await mock_client.aclose()


@pytest.mark.anyio
async def test_ocr_label_route_openai_bad_response_maps_to_502(
    api_client: httpx.AsyncClient,
) -> None:
    """POST /extractions/ocr/label maps malformed response to HTTP 502."""

    async def get_user() -> AuthenticatedUser:
        return AuthenticatedUser(USER_ID, (UserRole.USER,))

    def bad_response_handler(req: httpx.Request) -> httpx.Response:
        return httpx.Response(500, text="Internal Server Error", request=req)

    mock_transport = httpx.MockTransport(bad_response_handler)
    mock_client = httpx.AsyncClient(transport=mock_transport)
    ocr_client = OpenAIVisionOCR(api_key="test-key", http_client=mock_client)
    ai_service = AIExtractionService(
        ocr_client=ocr_client, image_guard=AcceptingGuard()
    )  # type: ignore[arg-type]

    app.dependency_overrides[require_authentication] = get_user
    app.dependency_overrides[get_extraction_service] = lambda: make_extraction_service(
        ai_service
    )

    try:
        fake_img = BytesIO(b"\x89PNG test image")
        resp = await api_client.post(
            "/api/extractions/ocr/label",
            files={"file": ("label.png", fake_img, "image/png")},
        )
        assert resp.status_code == 502
        assert "invalid" in resp.json()["detail"].lower()
    finally:
        app.dependency_overrides.pop(require_authentication, None)
        app.dependency_overrides.pop(get_extraction_service, None)
        await mock_client.aclose()


@pytest.mark.anyio
async def test_asr_route_whisper_success(
    api_client: httpx.AsyncClient,
) -> None:
    """POST /extractions/asr returns 200 with MockTransport Whisper response."""

    async def get_user() -> AuthenticatedUser:
        return AuthenticatedUser(USER_ID, (UserRole.USER,))

    mock_transport = httpx.MockTransport(
        lambda req: httpx.Response(
            200, json={"text": "Tôi vừa mua nửa cân thịt bò tươi"}
        )
    )
    mock_client = httpx.AsyncClient(transport=mock_transport)
    whisper_client = GroqWhisperClient(api_key="test-key", http_client=mock_client)
    ai_service = AIExtractionService(whisper_client=whisper_client)

    app.dependency_overrides[require_authentication] = get_user
    app.dependency_overrides[get_extraction_service] = lambda: make_extraction_service(
        ai_service
    )

    try:
        fake_audio = BytesIO(b"\xff\xfb\x90 audio bytes")
        resp = await api_client.post(
            "/api/extractions/asr",
            files={"file": ("voice.mp3", fake_audio, "audio/mpeg")},
        )
        assert resp.status_code == 200
        body = resp.json()
        assert body["status"] in ("SUCCEEDED", "PARTIAL")
        assert body["fields"]["ingredient_name"] == "Thịt bò"
        assert body["fields"]["quantity"] == 500.0
    finally:
        app.dependency_overrides.pop(require_authentication, None)
        app.dependency_overrides.pop(get_extraction_service, None)
        await mock_client.aclose()


@pytest.mark.anyio
async def test_asr_route_whisper_timeout_maps_to_504(
    api_client: httpx.AsyncClient,
) -> None:
    """POST /extractions/asr maps Groq Whisper timeout to HTTP 504."""

    async def get_user() -> AuthenticatedUser:
        return AuthenticatedUser(USER_ID, (UserRole.USER,))

    def timeout_handler(req: httpx.Request) -> httpx.Response:
        raise httpx.ReadTimeout("Whisper timed out", request=req)

    mock_transport = httpx.MockTransport(timeout_handler)
    mock_client = httpx.AsyncClient(transport=mock_transport)
    whisper_client = GroqWhisperClient(api_key="test-key", http_client=mock_client)
    ai_service = AIExtractionService(whisper_client=whisper_client)

    app.dependency_overrides[require_authentication] = get_user
    app.dependency_overrides[get_extraction_service] = lambda: make_extraction_service(
        ai_service
    )

    try:
        fake_audio = BytesIO(b"\xff\xfb\x90 audio bytes")
        resp = await api_client.post(
            "/api/extractions/asr",
            files={"file": ("voice.mp3", fake_audio, "audio/mpeg")},
        )
        assert resp.status_code == 504
        assert "timed out" in resp.json()["detail"].lower()
    finally:
        app.dependency_overrides.pop(require_authentication, None)
        app.dependency_overrides.pop(get_extraction_service, None)
        await mock_client.aclose()


@pytest.mark.anyio
async def test_asr_route_whisper_unavailable_maps_to_503(
    api_client: httpx.AsyncClient,
) -> None:
    """POST /extractions/asr maps Groq 503 or connect failure to HTTP 503."""

    async def get_user() -> AuthenticatedUser:
        return AuthenticatedUser(USER_ID, (UserRole.USER,))

    mock_transport = httpx.MockTransport(
        lambda req: httpx.Response(503, text="Groq Unavailable", request=req)
    )
    mock_client = httpx.AsyncClient(transport=mock_transport)
    whisper_client = GroqWhisperClient(api_key="test-key", http_client=mock_client)
    ai_service = AIExtractionService(whisper_client=whisper_client)

    app.dependency_overrides[require_authentication] = get_user
    app.dependency_overrides[get_extraction_service] = lambda: make_extraction_service(
        ai_service
    )

    try:
        fake_audio = BytesIO(b"\xff\xfb\x90 audio bytes")
        resp = await api_client.post(
            "/api/extractions/asr",
            files={"file": ("voice.mp3", fake_audio, "audio/mpeg")},
        )
        assert resp.status_code == 503
        assert "unavailable" in resp.json()["detail"].lower()
    finally:
        app.dependency_overrides.pop(require_authentication, None)
        app.dependency_overrides.pop(get_extraction_service, None)
        await mock_client.aclose()


@pytest.mark.anyio
async def test_asr_route_whisper_bad_response_maps_to_502(
    api_client: httpx.AsyncClient,
) -> None:
    """POST /extractions/asr maps malformed Whisper JSON to HTTP 502."""

    async def get_user() -> AuthenticatedUser:
        return AuthenticatedUser(USER_ID, (UserRole.USER,))

    mock_transport = httpx.MockTransport(
        lambda req: httpx.Response(200, text="not valid json", request=req)
    )
    mock_client = httpx.AsyncClient(transport=mock_transport)
    whisper_client = GroqWhisperClient(api_key="test-key", http_client=mock_client)
    ai_service = AIExtractionService(whisper_client=whisper_client)

    app.dependency_overrides[require_authentication] = get_user
    app.dependency_overrides[get_extraction_service] = lambda: make_extraction_service(
        ai_service
    )

    try:
        fake_audio = BytesIO(b"\xff\xfb\x90 audio bytes")
        resp = await api_client.post(
            "/api/extractions/asr",
            files={"file": ("voice.mp3", fake_audio, "audio/mpeg")},
        )
        assert resp.status_code == 502
        assert "invalid" in resp.json()["detail"].lower()
    finally:
        app.dependency_overrides.pop(require_authentication, None)
        app.dependency_overrides.pop(get_extraction_service, None)
        await mock_client.aclose()


# =========================================================================
# Parser Tests on Reference Sample Strings (Receipt, Label, Speech, Pantry)
# =========================================================================


def test_receipt_parser_on_sample_receipt() -> None:
    """Receipt parser extracts items, weights, and filters out non-food lines."""
    from AI.extraction.ocr.receipt_parser import parse_receipt_text

    sample_receipt = (
        "WINMART+ 124 NGUYEN THI THAP\n"
        "1. THIT BO UC NHAP   0.45 kg 280,000 126,000\n"
        "2. CA DIEU HONG LAM SACH 0.70 kg 85,000 59,500\n"
        "3. RAU MUONG NUOC 500G 1.00 go 15,000  15,000\n"
        "4. CA CHUA DA LAT    0.35 kg  32,000  11,200\n"
        "5. TOI CO DON VIET   0.15 kg  90,000  13,500\n"
        "6. NUOC RUA CHEN SUNLIGHT 1.00 chai 35,000 35,000\n"
    )
    items = parse_receipt_text(sample_receipt)
    assert len(items) == 5
    names = [it["name"] for it in items]
    assert "Thịt bò" in names
    assert "Cá điêu hồng" in names
    assert "Rau muống" in names
    assert "Cà chua" in names
    assert "Tỏi" in names
    # Check weight extraction
    beef = next(it for it in items if it["name"] == "Thịt bò")
    assert beef["quantity_g"] == 450.0
    assert beef["quantity_source"] == "extracted"


def test_label_parser_on_sample_label() -> None:
    """Label parser extracts product name, weight, and expiry date."""
    from AI.extraction.ocr.label_parser import FoodLabelParser

    sample_label = (
        "SIEU THI BACH HOA XANH\n"
        "CAI THIA SACH DA LAT VIETGAP\n"
        "KLT: 500g\n"
        "NSX: 05/09/2026\n"
        "HSD: 09/09/2026\n"
        "DON GIA: 26,000 D/KG\n"
    )
    parser = FoodLabelParser()
    res = parser.parse_label_text(sample_label)
    assert "CAI THIA SACH" in res["name"]
    assert res["quantity_g"] == 500.0
    assert res["quantity_source"] == "extracted"
    assert res["expiry_date"] == "09/09/2026"
    assert res["production_date"] == "05/09/2026"


def test_speech_parser_on_sample_voice() -> None:
    """Speech parser extracts culinary items with quantities from spoken Vietnamese."""
    from AI.extraction.asr.speech_parser import parse_vietnamese_speech

    transcript = (
        "Hôm nay tôi vừa đi chợ mua nửa cân thịt bò và hai lạng tỏi với một bó hành lá."
    )
    items = parse_vietnamese_speech(transcript)
    assert len(items) == 3
    names = [it["name"] for it in items]
    assert "Thịt bò" in names
    assert "Tỏi" in names
    assert "Hành lá" in names
    beef = next(it for it in items if it["name"] == "Thịt bò")
    assert beef["quantity_g"] == 500.0
    assert beef["quantity_source"] == "extracted"
    garlic = next(it for it in items if it["name"] == "Tỏi")
    assert garlic["quantity_g"] == 200.0
    assert garlic["quantity_source"] == "extracted"


def test_pantry_parser_master_code_matching_and_enrichment() -> None:
    """CatalogPantryParser matches items against bundle catalog and enriches nutrition."""
    from AI.catalog.snapshot import load_snapshot_from_bundle
    from AI.extraction.pantry_parser import CatalogPantryParser

    snapshot = load_snapshot_from_bundle()
    parser = CatalogPantryParser(
        master_alias_index=snapshot.master_alias_index,
        master_by_code=snapshot.master_by_code,
    )
    matched = parser.resolve_master_ingredient("Thịt bò")
    assert matched is not None
    assert matched["code"] == "20362"
    assert matched["category"] == "Thịt và sản phẩm chế biến"
    assert matched["nutrition"] is not None
    assert matched["nutrition"]["energy_kcal"] > 0

    enriched = parser.enrich_item(
        {
            "name": "0.5kg thịt bò tươi",
            "quantity_g": 500.0,
            "quantity_source": "extracted",
        }
    )
    assert enriched["code"] == "20362"
    assert enriched["quantity_g"] == 500.0
    assert enriched["quantity_source"] == "extracted"
    assert enriched["nutrition"] is not None


# =========================================================================
# Pre-OCR image guard
# =========================================================================


def _guard_with_reply(content: str) -> tuple[OpenAIImageGuard, httpx.AsyncClient]:
    transport = httpx.MockTransport(
        lambda req: httpx.Response(
            200, json={"choices": [{"message": {"content": content}}]}
        )
    )
    client = httpx.AsyncClient(transport=transport)
    return OpenAIImageGuard(api_key="test-key", http_client=client), client


def _png_bytes() -> bytes:
    buffer = BytesIO()
    Image.new("RGB", (32, 32), "white").save(buffer, "PNG")
    return buffer.getvalue()


@pytest.mark.anyio
@pytest.mark.parametrize(
    ("category", "ocr", "photo"),
    [
        ("food_label", True, True),
        ("invoice", True, False),
        ("ingredients_photo", False, True),
        ("other", False, False),
    ],
)
async def test_image_guard_acceptance_per_endpoint(
    category: str, ocr: bool, photo: bool
) -> None:
    """Each endpoint accepts its own image categories."""
    guard, client = _guard_with_reply(
        json.dumps({"category": category, "confidence": 0.9, "reason": "r"})
    )
    try:
        verdict = await guard.classify(_png_bytes())
    finally:
        await client.aclose()
    assert verdict.is_accepted_by(OCR_ACCEPTED) is ocr
    assert verdict.is_accepted_by(INGREDIENTS_PHOTO_ACCEPTED) is photo


def test_guard_prompt_lists_ingredients_photo() -> None:
    assert '"ingredients_photo"' in GUARD_PROMPT


@pytest.mark.anyio
async def test_parse_verdict_normalizes_category() -> None:
    guard, client = _guard_with_reply('{"category": " INGREDIENTS_PHOTO "}')
    try:
        verdict = await guard.classify(_png_bytes())
    finally:
        await client.aclose()
    assert verdict.category is ImageCategory.INGREDIENTS_PHOTO


@pytest.mark.anyio
async def test_image_guard_unknown_category_is_a_provider_error() -> None:
    """An unparseable verdict never silently lets an image through."""
    from AI.errors import ExtractionBadResponseError

    guard, client = _guard_with_reply('{"category": "maybe"}')
    try:
        with pytest.raises(ExtractionBadResponseError):
            await guard.classify(_png_bytes())
    finally:
        await client.aclose()


@pytest.mark.anyio
@pytest.mark.parametrize("path", ["label", "invoice"])
async def test_rejected_image_returns_422_and_never_calls_ocr(
    api_client: httpx.AsyncClient, path: str
) -> None:
    """A non-food, non-invoice image gets 422 and the OCR model is not called."""
    ocr_calls: list[httpx.Request] = []

    def ocr_handler(request: httpx.Request) -> httpx.Response:
        ocr_calls.append(request)
        return httpx.Response(200, json={"choices": [{"message": {"content": "{}"}}]})

    async def get_user() -> AuthenticatedUser:
        return AuthenticatedUser(USER_ID, (UserRole.USER,))

    ocr_http = httpx.AsyncClient(transport=httpx.MockTransport(ocr_handler))
    ai_service = AIExtractionService(
        ocr_client=OpenAIVisionOCR(api_key="test-key", http_client=ocr_http),
        image_guard=RejectingGuard(),  # type: ignore[arg-type]
    )
    app.dependency_overrides[require_authentication] = get_user
    app.dependency_overrides[get_extraction_service] = lambda: make_extraction_service(
        ai_service
    )
    try:
        resp = await api_client.post(
            f"/api/extractions/ocr/{path}",
            files={"file": ("photo.png", BytesIO(_png_bytes()), "image/png")},
        )
    finally:
        app.dependency_overrides.pop(require_authentication, None)
        app.dependency_overrides.pop(get_extraction_service, None)
        await ocr_http.aclose()
    assert resp.status_code == 422
    assert "phong cảnh" in resp.json()["detail"]
    assert ocr_calls == []


@pytest.mark.anyio
@pytest.mark.parametrize("path", ["label", "invoice"])
async def test_ocr_routes_reject_ingredients_photo(
    api_client: httpx.AsyncClient, path: str
) -> None:
    ocr_calls: list[httpx.Request] = []

    def ocr_handler(request: httpx.Request) -> httpx.Response:
        ocr_calls.append(request)
        return httpx.Response(200, json={})

    async def get_user() -> AuthenticatedUser:
        return AuthenticatedUser(USER_ID, (UserRole.USER,))

    ocr_http = httpx.AsyncClient(transport=httpx.MockTransport(ocr_handler))
    ai_service = AIExtractionService(
        ocr_client=OpenAIVisionOCR(api_key="test-key", http_client=ocr_http),
        image_guard=IngredientsPhotoGuard(),  # type: ignore[arg-type]
    )
    app.dependency_overrides[require_authentication] = get_user
    app.dependency_overrides[get_extraction_service] = lambda: make_extraction_service(
        ai_service
    )
    try:
        resp = await api_client.post(
            f"/api/extractions/ocr/{path}",
            files={"file": ("photo.png", BytesIO(_png_bytes()), "image/png")},
        )
    finally:
        app.dependency_overrides.pop(require_authentication, None)
        app.dependency_overrides.pop(get_extraction_service, None)
        await ocr_http.aclose()
    assert resp.status_code == 422
    assert ocr_calls == []


@pytest.mark.anyio
@pytest.mark.parametrize("category", [ImageCategory.OTHER, ImageCategory.INVOICE])
async def test_process_photo_rejected_never_calls_recognizer(
    category: ImageCategory,
) -> None:
    from AI.errors import ImageNotSupportedError

    guard = Mock()
    guard.classify = AsyncMock(return_value=GuardVerdict(category, 0.9, ""))
    recognizer = Mock()
    recognizer.recognize = AsyncMock()
    service = AIExtractionService(
        image_guard=guard, ingredient_photo_recognizer=recognizer
    )
    with pytest.raises(ImageNotSupportedError):
        await service.process_ingredients_photo(b"image")
    recognizer.recognize.assert_not_awaited()


@pytest.mark.anyio
@pytest.mark.parametrize(
    "category", [ImageCategory.FOOD_LABEL, ImageCategory.INGREDIENTS_PHOTO]
)
async def test_process_photo_enriches_names(category: ImageCategory) -> None:
    guard = Mock()
    guard.classify = AsyncMock(return_value=GuardVerdict(category, 0.9, ""))
    recognizer = Mock()
    recognizer.recognize = AsyncMock(
        return_value=RecognizedPhoto(
            [
                RecognizedItem(
                    "sữa tươi",
                    2,
                    PhotoUnit.PACK,
                    PhotoConfidence.HIGH,
                    "ngăn dưới",
                    bounding_box=(0.1, 0.2, 0.3, 0.4),
                )
            ],
            True,
        )
    )
    parser = Mock()
    parser.resolve_master_ingredient.return_value = {"name": "Sữa tươi", "code": 10001}
    service = AIExtractionService(
        image_guard=guard, ingredient_photo_recognizer=recognizer, pantry_parser=parser
    )
    photo = await service.process_ingredients_photo(b"image")
    item = photo.items[0]
    assert item.bounding_box == (0.1, 0.2, 0.3, 0.4)
    assert (item.name, item.raw_name, item.code) == ("Sữa tươi", "sữa tươi", "10001")
    assert (item.quantity, item.unit, item.confidence, item.note) == (
        2,
        PhotoUnit.PACK,
        PhotoConfidence.HIGH,
        "ngăn dưới",
    )
    assert photo.has_opaque_containers is True
    parser.resolve_master_ingredient.assert_called_once_with("sữa tươi")


@pytest.mark.anyio
async def test_process_photo_preserves_unmatched_name() -> None:
    recognizer = Mock()
    recognizer.recognize = AsyncMock(
        return_value=RecognizedPhoto(
            [RecognizedItem("rau lạ", None, None, PhotoConfidence.LOW, None)], False
        )
    )
    parser = Mock()
    parser.resolve_master_ingredient.return_value = None
    service = AIExtractionService(
        image_guard=AcceptingGuard(),  # type: ignore[arg-type]
        ingredient_photo_recognizer=recognizer,
        pantry_parser=parser,
    )
    photo = await service.process_ingredients_photo(b"image")
    assert photo.items[0].name == "rau lạ"
    assert photo.items[0].code is None


@pytest.mark.anyio
async def test_photo_recognizer_injected_and_closed(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    from AI.extraction import service as module

    recognizer = Mock()
    recognizer.aclose = AsyncMock()
    guard = Mock()
    guard.aclose = AsyncMock()
    ocr = Mock()
    ocr.aclose = AsyncMock()
    service = module.build_ai_extraction_service(
        pantry_matcher=Mock(),
        ocr_client=ocr,
        image_guard=guard,
        ingredient_photo_recognizer=recognizer,
    )
    monkeypatch.setattr(module, "_GLOBAL_EXTRACTION_SERVICE", service)
    await module.close_ai_extraction_service()
    recognizer.aclose.assert_awaited_once()
    guard.aclose.assert_awaited_once()
    ocr.aclose.assert_awaited_once()


@pytest.fixture
def photo_ingredients_setup(monkeypatch: pytest.MonkeyPatch) -> tuple[Mock, Mock]:
    """Provide authenticated route with a stubbed recognizer and catalog parser."""

    async def get_user() -> AuthenticatedUser:
        return AuthenticatedUser(USER_ID, (UserRole.USER,))

    guard = Mock()
    guard.classify = AsyncMock(
        return_value=GuardVerdict(ImageCategory.INGREDIENTS_PHOTO, 0.95, "")
    )
    recognizer = Mock()
    recognizer.recognize = AsyncMock(
        return_value=RecognizedPhoto(
            [RecognizedItem("sữa tươi", 2, PhotoUnit.PACK, PhotoConfidence.HIGH, None)],
            False,
        )
    )
    parser = Mock()
    parser.resolve_master_ingredient.return_value = {
        "name": "Sữa tươi",
        "code": "10001.0",
    }
    service = AIExtractionService(
        image_guard=guard, ingredient_photo_recognizer=recognizer, pantry_parser=parser
    )
    monkeypatch.setitem(app.dependency_overrides, require_authentication, get_user)
    monkeypatch.setitem(
        app.dependency_overrides,
        get_extraction_service,
        lambda: make_extraction_service(service),
    )
    return guard, recognizer


@pytest.mark.anyio
async def test_photo_ingredients_success_matches_contract(
    api_client: httpx.AsyncClient, photo_ingredients_setup: tuple[Mock, Mock]
) -> None:
    response = await api_client.post(
        "/api/extractions/photo/ingredients",
        files={"file": ("fridge.png", _png_bytes(), "image/png")},
    )
    assert response.status_code == 200
    body = response.json()
    assert body["provider"] == "SWEEP_FOOD_AI"
    assert (
        body["raw_text"] == ""
        and body["confidence"] == {}
        and body["persisted"] is False
    )
    assert body["status"] == "SUCCEEDED" and body["warnings"] == []
    line = body["fields"]["line_items"][0]
    assert line["master_ingredient_id"] == str(MILK_ID)
    assert set(line) == {
        "name",
        "raw_name",
        "master_ingredient_id",
        "category",
        "quantity",
        "unit",
        "bounding_box",
        "confidence",
        "note",
    }


@pytest.mark.anyio
async def test_photo_ingredients_rejected_image_returns_422(
    api_client: httpx.AsyncClient, photo_ingredients_setup: tuple[Mock, Mock]
) -> None:
    guard, recognizer = photo_ingredients_setup
    guard.classify.return_value = GuardVerdict(ImageCategory.OTHER, 0.9, "phong cảnh")
    response = await api_client.post(
        "/api/extractions/photo/ingredients",
        files={"file": ("photo.png", _png_bytes(), "image/png")},
    )
    assert response.status_code == 422
    assert response.json()["detail"].startswith("Image is not an ingredients photo: ")
    recognizer.recognize.assert_not_awaited()


@pytest.mark.anyio
async def test_photo_ingredients_empty_returns_failed_200(
    api_client: httpx.AsyncClient, photo_ingredients_setup: tuple[Mock, Mock]
) -> None:
    photo_ingredients_setup[1].recognize.return_value = RecognizedPhoto([], True)
    response = await api_client.post(
        "/api/extractions/photo/ingredients",
        files={"file": ("photo.png", _png_bytes(), "image/png")},
    )
    assert response.status_code == 200
    assert response.json()["status"] == "FAILED"
    assert response.json()["warnings"] == [
        "NO_ITEMS_EXTRACTED",
        "ITEMS_IN_OPAQUE_CONTAINERS",
    ]


@pytest.mark.anyio
@pytest.mark.parametrize("content_type", ["image/heic", "text/plain"])
async def test_photo_ingredients_rejects_wrong_type(
    api_client: httpx.AsyncClient,
    photo_ingredients_setup: tuple[Mock, Mock],
    content_type: str,
) -> None:
    response = await api_client.post(
        "/api/extractions/photo/ingredients",
        files={"file": ("photo", b"data", content_type)},
    )
    assert response.status_code == 422
    photo_ingredients_setup[0].classify.assert_not_awaited()


@pytest.mark.anyio
async def test_photo_ingredients_requires_auth(
    api_client: httpx.AsyncClient, monkeypatch: pytest.MonkeyPatch
) -> None:
    monkeypatch.setitem(app.dependency_overrides, get_db_session, lambda: Mock())
    response = await api_client.post(
        "/api/extractions/photo/ingredients",
        files={"file": ("photo.png", _png_bytes(), "image/png")},
    )
    assert response.status_code == 401


@pytest.mark.anyio
async def test_openai_client_respects_deadline_and_min_retry_headroom(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    import asyncio
    import time

    from AI.errors import ExtractionTimeoutError
    from AI.llm.openai_client import OpenAIClient

    calls = 0
    slept: list[float] = []

    async def fake_sleep(delay: float) -> None:
        slept.append(delay)

    def handler(request: httpx.Request) -> httpx.Response:
        nonlocal calls
        calls += 1
        raise httpx.ReadTimeout("timed out", request=request)

    monkeypatch.setattr(asyncio, "sleep", fake_sleep)
    async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as http_client:
        client = OpenAIClient(
            api_key="test-key",
            max_retries=2,
            backoff_factor=0.05,
            http_client=http_client,
        )
        deadline = time.monotonic() + 10.0
        with pytest.raises(ExtractionTimeoutError):
            await client.create_raw_chat_completion(
                {"model": "gpt-4o-mini", "messages": []},
                deadline=deadline,
                min_retry_headroom=15.0,
            )

    assert calls == 1
    assert slept == []


@pytest.mark.anyio
async def test_openai_client_stops_429_retry_when_retry_after_exceeds_deadline(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    import asyncio
    import time

    from AI.errors import ExtractionUnavailableError
    from AI.llm.openai_client import OpenAIClient

    calls = 0
    slept: list[float] = []

    async def fake_sleep(delay: float) -> None:
        slept.append(delay)

    def handler(request: httpx.Request) -> httpx.Response:
        nonlocal calls
        calls += 1
        return httpx.Response(429, headers={"Retry-After": "30"})

    monkeypatch.setattr(asyncio, "sleep", fake_sleep)
    async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as http_client:
        client = OpenAIClient(
            api_key="test-key",
            max_retries=2,
            http_client=http_client,
        )
        deadline = time.monotonic() + 10.0
        with pytest.raises(ExtractionUnavailableError):
            await client.create_raw_chat_completion(
                {"model": "gpt-4o-mini", "messages": []},
                deadline=deadline,
            )

    assert calls == 1
    assert slept == []


@pytest.mark.parametrize(
    ("raw", "expected"),
    [
        ('```json\n{"a": 1}\n```', '{"a": 1}'),
        ('```\n[{"a": 1}]\n```', '[{"a": 1}]'),
        ('  {"a": 1}  ', '{"a": 1}'),
    ],
)
def test_strip_markdown_json_fence(raw: str, expected: str) -> None:
    from AI.llm.openai_client import strip_markdown_json_fence

    assert strip_markdown_json_fence(raw) == expected


@pytest.mark.anyio
async def test_image_guard_respects_strict_and_deadline() -> None:
    import time

    from AI.errors import ExtractionTimeoutError, ImagePreprocessingError

    calls = 0

    def handler(request: httpx.Request) -> httpx.Response:
        nonlocal calls
        calls += 1
        return httpx.Response(
            200,
            json={
                "choices": [
                    {
                        "message": {
                            "content": '{"category": "ingredients_photo", "confidence": 0.9, "reason": "ok"}'
                        }
                    }
                ]
            },
        )

    async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as http_client:
        guard = OpenAIImageGuard(api_key="test-key", http_client=http_client)
        with pytest.raises(ImagePreprocessingError):
            await guard.classify(b"bad", strict=True)
        with pytest.raises(ExtractionTimeoutError):
            await guard.classify(_png_bytes(), deadline=time.monotonic() - 1.0)

    assert calls == 0


@pytest.mark.anyio
async def test_process_photo_enforces_deadline_budget_before_recognizer(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    from types import SimpleNamespace

    from AI.errors import ExtractionTimeoutError
    from AI.extraction import service as module

    ticks = [100.0, 100.0, 200.0]
    index = 0

    def fake_monotonic() -> float:
        nonlocal index
        val = ticks[min(index, len(ticks) - 1)]
        index += 1
        return val

    monkeypatch.setattr(module, "time", SimpleNamespace(monotonic=fake_monotonic))

    guard = Mock()
    guard.classify = AsyncMock(
        return_value=GuardVerdict(ImageCategory.INGREDIENTS_PHOTO, 0.9, "")
    )
    recognizer = Mock()
    recognizer.recognize = AsyncMock()
    service = AIExtractionService(
        image_guard=guard, ingredient_photo_recognizer=recognizer
    )

    with pytest.raises(ExtractionTimeoutError):
        await service.process_ingredients_photo(b"image")
    recognizer.recognize.assert_not_awaited()


@pytest.mark.anyio
async def test_process_photo_forwards_deadline_and_request_id_to_recognizer() -> None:
    import time

    guard = Mock()
    guard.classify = AsyncMock(
        return_value=GuardVerdict(ImageCategory.INGREDIENTS_PHOTO, 0.9, "")
    )
    recognizer = Mock()
    recognizer.recognize = AsyncMock(return_value=RecognizedPhoto([], False))
    service = AIExtractionService(
        image_guard=guard, ingredient_photo_recognizer=recognizer
    )

    before = time.monotonic()
    await service.process_ingredients_photo(b"image", request_id="req-photo-42")
    after = time.monotonic()

    guard_kwargs = guard.classify.await_args.kwargs
    assert guard_kwargs["strict"] is True
    assert guard_kwargs["deadline"] >= before

    rec_kwargs = recognizer.recognize.await_args.kwargs
    assert rec_kwargs["request_id"] == "req-photo-42"
    assert rec_kwargs["min_retry_headroom"] == 15.0
    assert rec_kwargs["deadline"] >= after


@pytest.mark.anyio
async def test_extract_ingredients_photo_uses_bounded_read(
    api_client: httpx.AsyncClient,
    photo_ingredients_setup: tuple[Mock, Mock],
) -> None:
    from src.core.setting import EXTRACTION_MAX_IMAGE_SIZE

    seen_sizes: list[int] = []
    png = _png_bytes()

    class SpyUploadFile:
        content_type = "image/png"
        filename = "fridge.png"

        async def read(self, size: int = -1) -> bytes:
            seen_sizes.append(size)
            return png

    from AI.extraction.service import ProcessedPhoto

    ai_service = Mock()
    ai_service.process_ingredients_photo = AsyncMock(
        return_value=ProcessedPhoto([], False)
    )
    extraction_service = make_extraction_service(ai_service)
    await extraction_service.extract_ingredients_photo(SpyUploadFile())  # type: ignore[arg-type]
    assert seen_sizes == [EXTRACTION_MAX_IMAGE_SIZE + 1]

    oversized = b"\x89PNG" + b"0" * (EXTRACTION_MAX_IMAGE_SIZE + 10)
    resp = await api_client.post(
        "/api/extractions/photo/ingredients",
        files={"file": ("big.png", oversized, "image/png")},
    )
    assert resp.status_code == 422


@pytest.mark.anyio
async def test_photo_ingredients_rejects_corrupt_image_bytes_before_guard(
    api_client: httpx.AsyncClient, photo_ingredients_setup: tuple[Mock, Mock]
) -> None:
    guard, _ = photo_ingredients_setup
    response = await api_client.post(
        "/api/extractions/photo/ingredients",
        files={"file": ("bad.png", b"not-a-real-png", "image/png")},
    )
    assert response.status_code == 422
    guard.classify.assert_not_awaited()


@pytest.mark.anyio
async def test_photo_ingredients_logs_request_id_and_forwards_to_ai(
    api_client: httpx.AsyncClient,
    photo_ingredients_setup: tuple[Mock, Mock],
    caplog: pytest.LogCaptureFixture,
) -> None:
    import logging

    from src.module.extractions import extraction_service as service_module

    _, recognizer = photo_ingredients_setup
    with caplog.at_level(logging.INFO, logger=service_module.LOGGER.name):
        response = await api_client.post(
            "/api/extractions/photo/ingredients",
            files={"file": ("fridge.png", _png_bytes(), "image/png")},
        )

    assert response.status_code == 200
    request_id = response.json()["request_id"]
    assert recognizer.recognize.await_args.kwargs["request_id"] == request_id
    assert any(request_id in record.message for record in caplog.records)
