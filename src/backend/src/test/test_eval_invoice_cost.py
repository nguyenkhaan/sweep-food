"""Offline checks for the 25-image OCR cost evaluation."""

import csv
import json
from pathlib import Path

import httpx
import pytest
from PIL import Image

import scripts.eval_invoice_cost as evaluation
from AI.llm.openai_client import OpenAIClient


def make_images(directory: Path, count: int) -> None:
    directory.mkdir()
    for i in range(count):
        Image.new("RGB", (10, 10)).save(directory / f"{i:02d}.png")


def test_rejects_incomplete_or_corrupt_dataset(tmp_path: Path) -> None:
    images = tmp_path / "images"
    make_images(images, 24)
    with pytest.raises(ValueError, match="found 24"):
        evaluation.collect_images(images)
    (images / "24.png").write_bytes(b"corrupt")
    with pytest.raises(OSError):
        evaluation.collect_images(images)


@pytest.mark.anyio
async def test_costs_include_guard_and_ocr_and_append_across_runs(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    images = tmp_path / "images"
    make_images(images, 25)
    for module in (evaluation,):
        monkeypatch.setattr(module, "OPENAI_API_KEY", "test")
    monkeypatch.setattr("AI.llm.openai_client.OPENAI_API_KEY", "test")
    monkeypatch.setattr("AI.extraction.ocr.image_guard.OPENAI_API_KEY", "test")
    monkeypatch.setattr("AI.extraction.ocr.openai_vision_ocr.OPENAI_API_KEY", "test")
    # The cost fixture has fixed rates; developer model overrides must not change it.
    monkeypatch.setattr(evaluation, "OPENAI_OCR_MODEL", "gpt-5.6-terra")
    monkeypatch.setattr("AI.extraction.ocr.openai_vision_ocr.OPENAI_OCR_MODEL", "gpt-5.6-terra")
    monkeypatch.setattr(evaluation, "OPENAI_OCR_GUARD_MODEL", "gpt-4o-mini")
    monkeypatch.setattr("AI.extraction.ocr.image_guard.OPENAI_OCR_GUARD_MODEL", "gpt-4o-mini")
    guards = calls = 0

    def respond(request: httpx.Request) -> httpx.Response:
        nonlocal guards, calls
        calls += 1
        payload = json.loads(request.content)
        if payload["max_completion_tokens"] == 256:
            guards += 1
            content = {
                "category": "other" if guards % 25 == 0 else "invoice",
                "confidence": 1,
            }
        else:
            assert payload["model"] == evaluation.OPENAI_OCR_MODEL
            content = {"items": [], "raw_text": ""}
        return httpx.Response(
            200,
            json={
                "id": str(calls),
                "model": payload["model"],
                "usage": {
                    "prompt_tokens": 100,
                    "completion_tokens": 20,
                    "prompt_tokens_details": {"cached_tokens": 40},
                },
                "choices": [{"message": {"content": json.dumps(content)}}],
            },
        )

    out = tmp_path / "out"
    async with httpx.AsyncClient(transport=httpx.MockTransport(respond)) as http:
        monkeypatch.setattr(OpenAIClient, "_get_client", lambda self: http)
        for _ in range(2):
            await evaluation.run_eval(images, out)
    with (out / "costs.csv").open() as handle:
        rows = list(csv.DictReader(handle))
    assert len(rows) == 98
    assert len({r["run_id"] for r in rows}) == 2
    assert sum(r["stage"] == "guard" for r in rows) == 50
    assert sum(r["stage"] == "ocr" for r in rows) == 48
    assert all(r["cost_vnd"] == "" for r in rows)
    assert sum(float(r["cost_usd"]) for r in rows) == pytest.approx(0.018864)
    for run_id in {r["run_id"] for r in rows}:
        records = list((out / run_id).glob("*.json"))
        assert len(records) == 25
        rejected = json.loads((out / run_id / "25.json").read_text())
        assert rejected["error"].startswith("ImageNotSupportedError")
        assert rejected["cost_complete"] is True
        assert len((out / run_id / "images.txt").read_text().splitlines()) == 25
