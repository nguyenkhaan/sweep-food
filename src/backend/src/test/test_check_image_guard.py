"""Tests for the manual image guard evaluation script."""

from pathlib import Path

import pytest

from AI.extraction.ocr.image_guard import GuardVerdict, ImageCategory
from scripts.check_image_guard import collect_image_paths, format_verdict_table, main


def test_collect_image_paths_filters_and_sorts(tmp_path: Path) -> None:
    (tmp_path / "b.JPG").touch()
    (tmp_path / "a.png").touch()
    (tmp_path / "note.txt").touch()
    sub = tmp_path / "sub"
    sub.mkdir()
    (sub / "c.webp").touch()
    assert collect_image_paths([tmp_path]) == [
        tmp_path / "a.png",
        tmp_path / "b.JPG",
        sub / "c.webp",
    ]


def test_format_verdict_table() -> None:
    verdict = GuardVerdict(ImageCategory.INGREDIENTS_PHOTO, 0.9, "Tủ lạnh")
    assert (
        "| fridge.jpg | ingredients_photo | 0.90 | Tủ lạnh |"
        in format_verdict_table([("fridge.jpg", verdict)])
    )


def test_main_without_key_reports_error(
    monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    monkeypatch.setattr("scripts.check_image_guard.OPENAI_API_KEY", "")
    assert main(["photo.jpg"]) == 2
    assert "OPENAI_API_KEY" in capsys.readouterr().err


def test_main_classifies_images_and_closes_guard(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    first, second = tmp_path / "a.jpg", tmp_path / "b.png"
    first.write_bytes(b"first")
    second.write_bytes(b"second")
    calls: list[bytes] = []
    closed: list[bool] = []

    class FakeGuard:
        async def classify(self, image_bytes: bytes) -> GuardVerdict:
            calls.append(image_bytes)
            return GuardVerdict(ImageCategory.INGREDIENTS_PHOTO, 0.9, "Tủ lạnh")

        async def aclose(self) -> None:
            closed.append(True)

    monkeypatch.setattr("scripts.check_image_guard.OPENAI_API_KEY", "test")
    monkeypatch.setattr("scripts.check_image_guard.OpenAIImageGuard", FakeGuard)
    assert main([str(tmp_path)]) == 0
    assert calls == [b"first", b"second"]
    assert closed == [True]
    assert "ingredients_photo" in capsys.readouterr().out
