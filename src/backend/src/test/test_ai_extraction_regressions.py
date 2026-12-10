"""Offline regressions for OCR units and audio conversion/upload contracts."""

from __future__ import annotations

import json
import socket
import subprocess
from io import BytesIO
from pathlib import Path
from typing import Any, NoReturn

import httpx
import pytest
from PIL import Image

from AI.errors import AudioPreprocessingError
from AI.extraction.asr import audio_preprocessor
from AI.extraction.asr.groq_whisper import GroqWhisperClient
from AI.extraction.ocr.openai_vision_ocr import OpenAIVisionOCR


@pytest.fixture(autouse=True)
def block_network(monkeypatch: pytest.MonkeyPatch) -> None:
    """Block real HTTP and external sockets, allowing Windows asyncio self-pipes."""
    original_connect = socket.socket.connect
    original_connect_ex = socket.socket.connect_ex

    def reject_connection(*args: Any, **kwargs: Any) -> NoReturn:
        raise AssertionError("Extraction regression tests must remain offline")

    def connect(sock: socket.socket, address: Any) -> None:
        if isinstance(address, tuple) and address[0] in ("127.0.0.1", "::1"):
            return original_connect(sock, address)
        reject_connection()

    def connect_ex(sock: socket.socket, address: Any) -> int:
        if isinstance(address, tuple) and address[0] in ("127.0.0.1", "::1"):
            return original_connect_ex(sock, address)
        reject_connection()

    monkeypatch.setattr(socket.socket, "connect", connect)
    monkeypatch.setattr(socket.socket, "connect_ex", connect_ex)
    monkeypatch.setattr(socket, "getaddrinfo", reject_connection)
    monkeypatch.setattr(httpx.HTTPTransport, "handle_request", reject_connection)
    monkeypatch.setattr(
        httpx.AsyncHTTPTransport, "handle_async_request", reject_connection
    )


@pytest.fixture
def image_bytes() -> bytes:
    buffer = BytesIO()
    Image.new("RGB", (8, 8), "white").save(buffer, "PNG")
    return buffer.getvalue()


class FakeCompletionClient:
    def __init__(self, quantity: Any, hours: Any = None) -> None:
        self.response = json.dumps(
            {
                "raw_text": "Food label",
                "items": [
                    {
                        "name": "Thịt bò",
                        "quantity_g": quantity,
                        "hours_to_expire": hours,
                    }
                ],
            }
        )

    async def create_chat_completion(self, **kwargs: Any) -> str:
        return self.response


@pytest.mark.anyio
@pytest.mark.parametrize(
    ("quantity", "expected"),
    [
        ("0.5kg", 500.0),
        ("0.5 kg", 500.0),
        (" 0,5 KG ", 500.0),
        ("5 kg", 5000.0),
        ("5Kg", 5000.0),
        (2, 2.0),
        (2.0, 2.0),
        ("2", 2.0),
        ("2g", 2.0),
        (" 2 G ", 2.0),
        ("0,5g", 0.5),
        (0.01, 0.01),
    ],
)
async def test_ocr_quantity_uses_only_explicit_units(
    image_bytes: bytes,
    quantity: Any,
    expected: float,
) -> None:
    completion = FakeCompletionClient(quantity)
    ocr = OpenAIVisionOCR(
        api_key="offline-test-key",
        openai_client=completion,  # type: ignore[arg-type]
    )

    result = await ocr.recognize_image_bytes(image_bytes)

    assert result["items_count"] == 1
    assert result["items"][0]["quantity_g"] == expected
    assert result["items"][0]["quantity_source"] == "extracted"


@pytest.mark.anyio
@pytest.mark.parametrize(
    "quantity",
    [
        None,
        "",
        "unknown",
        "kg",
        "two grams",
        "0g",
        "-2kg",
        0,
        -2,
        True,
        [],
        {},
        "NaN",
        "inf",
        "-inf",
        "1e309kg",
        float("nan"),
        float("inf"),
    ],
)
async def test_ocr_invalid_quantity_uses_estimated_fallback(
    image_bytes: bytes,
    quantity: Any,
) -> None:
    completion = FakeCompletionClient(quantity)
    ocr = OpenAIVisionOCR(
        api_key="offline-test-key",
        openai_client=completion,  # type: ignore[arg-type]
    )

    result = await ocr.recognize_image_bytes(image_bytes)

    assert result["items"][0]["quantity_g"] == 500.0
    assert result["items"][0]["quantity_source"] == "estimated"


@pytest.mark.anyio
@pytest.mark.parametrize(("hours", "expected"), [(0, 0.0), ("0", 0.0), (None, 72.0)])
async def test_ocr_preserves_zero_hours_to_expire(
    image_bytes: bytes,
    hours: Any,
    expected: float,
) -> None:
    completion = FakeCompletionClient(2, hours)
    ocr = OpenAIVisionOCR(
        api_key="offline-test-key",
        openai_client=completion,  # type: ignore[arg-type]
    )

    result = await ocr.recognize_image_bytes(image_bytes)

    assert result["items"][0]["hours_to_expire"] == expected


@pytest.fixture
def fake_ffmpeg(monkeypatch: pytest.MonkeyPatch, tmp_path: Path) -> Any:
    """Simulate conversion only; no real ffmpeg binary is ever invoked."""
    monkeypatch.setattr(audio_preprocessor, "get_ffmpeg_binary", lambda: "fake-ffmpeg")
    monkeypatch.setattr(audio_preprocessor.tempfile, "tempdir", str(tmp_path))

    def install(outcome: str) -> None:
        def run(cmd: list[str], **kwargs: Any) -> subprocess.CompletedProcess[bytes]:
            assert cmd[0] == "fake-ffmpeg"
            assert Path(cmd[cmd.index("-i") + 1]).read_bytes() == b"original-audio"
            Path(cmd[-1]).write_bytes(b"fLaC-converted-audio")
            if outcome == "timeout":
                raise subprocess.TimeoutExpired(cmd, 15.0)
            if outcome == "oserror":
                raise OSError("cannot launch ffmpeg")
            if outcome == "failure":
                return subprocess.CompletedProcess(cmd, 1, b"", b"invalid audio stream")
            assert outcome == "success"
            return subprocess.CompletedProcess(cmd, 0, b"", b"")

        monkeypatch.setattr(audio_preprocessor.subprocess, "run", run)

    return install


@pytest.mark.parametrize("outcome", ["success", "failure", "timeout", "oserror"])
def test_audio_preprocessing_cleans_all_temporary_files(
    tmp_path: Path,
    fake_ffmpeg: Any,
    outcome: str,
) -> None:
    fake_ffmpeg(outcome)

    processed, stats = audio_preprocessor.preprocess_audio_bytes(
        b"original-audio",
        input_format=".mp3",
    )

    assert processed == (
        b"fLaC-converted-audio" if outcome == "success" else b"original-audio"
    )
    assert stats["ffmpeg_available"] is True
    assert bool(stats.get("conversion_failed")) is (outcome != "success")
    assert stats["original_size"] == len(b"original-audio")
    assert stats["processed_size"] == len(processed)
    assert list(tmp_path.iterdir()) == []


@pytest.mark.parametrize("outcome", ["failure", "timeout", "oserror"])
def test_failed_conversion_cleans_output_without_removing_input(
    tmp_path: Path,
    fake_ffmpeg: Any,
    outcome: str,
) -> None:
    fake_ffmpeg(outcome)
    input_path = tmp_path / "original.mp3"
    input_path.write_bytes(b"original-audio")

    with pytest.raises(AudioPreprocessingError):
        audio_preprocessor.convert_to_16k_mono_flac(input_path)

    assert input_path.read_bytes() == b"original-audio"
    assert list(tmp_path.iterdir()) == [input_path]


def test_missing_ffmpeg_preserves_optional_fallback(
    monkeypatch: pytest.MonkeyPatch,
    tmp_path: Path,
) -> None:
    monkeypatch.setattr(audio_preprocessor, "get_ffmpeg_binary", lambda: None)
    monkeypatch.setattr(audio_preprocessor.tempfile, "tempdir", str(tmp_path))

    def unexpected_subprocess(*args: Any, **kwargs: Any) -> None:
        raise AssertionError("Missing ffmpeg must not launch a subprocess")

    monkeypatch.setattr(audio_preprocessor.subprocess, "run", unexpected_subprocess)

    processed, stats = audio_preprocessor.preprocess_audio_bytes(b"original-audio")

    assert processed == b"original-audio"
    assert stats["ffmpeg_available"] is False
    assert list(tmp_path.iterdir()) == []


@pytest.mark.anyio
@pytest.mark.parametrize(
    "outcome", ["success", "failure", "timeout", "oserror", "unavailable"]
)
@pytest.mark.parametrize(
    ("filename", "original_mime"),
    [
        ("voice.MP3", "audio/mpeg"),
        ("recording.wav", "audio/wav"),
        ("voice.webm", "audio/webm"),
    ],
)
async def test_whisper_upload_format_matches_actual_conversion(
    monkeypatch: pytest.MonkeyPatch,
    tmp_path: Path,
    fake_ffmpeg: Any,
    outcome: str,
    filename: str,
    original_mime: str,
) -> None:
    if outcome == "unavailable":
        monkeypatch.setattr(audio_preprocessor, "get_ffmpeg_binary", lambda: None)
    else:
        fake_ffmpeg(outcome)
    uploads: list[bytes] = []

    async def handler(request: httpx.Request) -> httpx.Response:
        uploads.append(await request.aread())
        return httpx.Response(200, json={"text": "Thịt bò"})

    async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as http_client:
        whisper = GroqWhisperClient(api_key="offline-test-key", http_client=http_client)
        await whisper.transcribe_audio_bytes(b"original-audio", filename=filename)

    assert len(uploads) == 1
    expected_filename = "audio.flac" if outcome == "success" else filename
    expected_mime = "audio/flac" if outcome == "success" else original_mime
    expected_audio = (
        b"fLaC-converted-audio" if outcome == "success" else b"original-audio"
    )
    assert f'filename="{expected_filename}"'.encode() in uploads[0]
    assert f"Content-Type: {expected_mime}\r\n".encode() in uploads[0]
    assert expected_audio in uploads[0]
    if outcome != "success":
        assert b'filename="audio.flac"' not in uploads[0]
        assert b"Content-Type: audio/flac\r\n" not in uploads[0]
    assert list(tmp_path.iterdir()) == []
