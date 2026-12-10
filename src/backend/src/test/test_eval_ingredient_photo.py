"""Unit tests for the ingredient photo evaluation CLI and grading logic."""

from __future__ import annotations

import json
from pathlib import Path
from unittest.mock import AsyncMock, Mock

import pytest
import yaml

from AI.extraction.photo.ingredient_photo_recognizer import (
    PhotoConfidence,
    PhotoUnit,
    RecognitionMetadata,
    RecognizedItem,
    RecognizedPhoto,
)
from scripts.eval_ingredient_photo import (
    AnswerItem,
    ImageAnswer,
    PredictedItem,
    PricingConfig,
    dedup_predictions,
    grade_eval,
    load_answers,
    match_image_predictions,
    prefill_answers,
    render_markdown_report,
    run_eval,
)


def _pred(
    name: str,
    *,
    raw_name: str | None = None,
    code: str | None = None,
    quantity: float | None = None,
    unit: str | None = None,
    confidence: str = "HIGH",
    note: str | None = None,
) -> PredictedItem:
    return PredictedItem(
        name=name,
        raw_name=raw_name if raw_name is not None else name,
        code=code,
        quantity=quantity,
        unit=unit,
        confidence=confidence,
        note=note,
    )


def test_three_pass_matching_prevents_alias_stealing_code_match() -> None:
    answer = ImageAnswer(
        file="tidy_01.jpeg",
        scene="tidy",
        split="dev",
        visible=(AnswerItem(name="đậu phụ", code="1001", aliases=("đậu hũ",)),),
        hidden=(),
    )
    preds = [
        _pred("đậu hũ", code="9999"),
        _pred("đậu non", code="1001"),
    ]
    result = match_image_predictions(preds, answer)
    assert len(result.true_positives) == 1
    matched_pred, matched_ans = result.true_positives[0]
    assert matched_pred.code == "1001"
    assert matched_ans.name == "đậu phụ"
    assert len(result.false_positives) == 1
    assert result.false_positives[0].name == "đậu hũ"


def test_match_prefers_visible_over_hidden_and_no_double_match() -> None:
    answer = ImageAnswer(
        file="crowded_01.jpg",
        scene="crowded",
        split="dev",
        visible=(AnswerItem(name="trứng gà", code="2001", aliases=()),),
        hidden=(
            AnswerItem(name="trứng gà", code="2001", aliases=()),
            AnswerItem(name="cà rốt", code="3001", aliases=()),
        ),
    )
    preds = [
        _pred("trứng gà", code="2001"),
        _pred("cà rốt", code="3001"),
        _pred("trứng gà", code="2001"),
    ]
    result = match_image_predictions(preds, answer)
    assert len(result.true_positives) == 1
    assert len(result.hidden_matches) == 2
    assert result.false_positives == ()
    assert result.missed_visible == ()


def test_dedup_before_grading_prevents_false_hallucination() -> None:
    raw_preds = [
        _pred("trứng gà", code="2001", quantity=4, unit="PIECE", confidence="HIGH"),
        _pred("Trứng gà", code="2001.0", quantity=2, unit="PIECE", confidence="LOW"),
    ]
    deduped = dedup_predictions(raw_preds)
    assert len(deduped) == 1
    assert deduped[0].quantity == 6
    assert deduped[0].confidence == "LOW"

    answer = ImageAnswer(
        file="tidy_02.jpg",
        scene="tidy",
        split="dev",
        visible=(AnswerItem(name="trứng gà", code="2001", aliases=()),),
        hidden=(),
    )
    result = match_image_predictions(deduped, answer)
    assert len(result.true_positives) == 1
    assert result.false_positives == ()


def test_grade_metrics_handles_repeats_errors_cached_cost_and_zero_division(
    tmp_path: Path,
) -> None:
    answers_path = tmp_path / "answers.yaml"
    answers_path.write_text(
        yaml.safe_dump(
            {
                "version": 1,
                "images": [
                    {
                        "file": "tidy_01.jpg",
                        "scene": "tidy",
                        "split": "test",
                        "visible": [
                            {"name": "trứng gà", "code": "2001"},
                            {"name": "rau lạ", "code": ""},
                        ],
                        "hidden": [],
                    },
                    {
                        "file": "crowded_01.jpg",
                        "scene": "crowded",
                        "split": "test",
                        "visible": [{"name": "cà chua", "code": "3001"}],
                        "hidden": [],
                    },
                ],
            },
            allow_unicode=True,
        ),
        encoding="utf-8",
    )

    out_dir = tmp_path / "out"
    out_dir.mkdir()

    def write_run(
        max_dim: int,
        repeat: int,
        file: str,
        scene: str,
        items: list[dict[str, object]],
        *,
        error: str | None = None,
        prompt_tokens: int = 1000,
        cached_tokens: int = 200,
        completion_tokens: int = 500,
        reasoning_tokens: int = 100,
        latency_ms: float = 4000.0,
    ) -> None:
        payload = {
            "file": file,
            "scene": scene,
            "split": "test",
            "max_dim": max_dim,
            "repeat": repeat,
            "items": items,
            "raw_item_count": len(items),
            "has_opaque_containers": False,
            "metadata": None
            if error is not None
            else {
                "model": "gpt-test",
                "max_dim": max_dim,
                "processed_width": max_dim,
                "processed_height": max_dim,
                "encoded_bytes": 1000,
                "mime_type": "image/webp",
                "finish_reason": "stop",
                "prompt_tokens": prompt_tokens,
                "completion_tokens": completion_tokens,
                "reasoning_tokens": reasoning_tokens,
                "cached_tokens": cached_tokens,
                "raw_usage": {},
                "latency_ms": latency_ms,
            },
            "error": error,
        }
        (out_dir / f"dim{max_dim}_r{repeat}_{file}.json").write_text(
            json.dumps(payload, ensure_ascii=False), encoding="utf-8"
        )

    # 720px: repeat 1 tidy hits 1/2 (expected_code "" excluded from catalog denom), repeat 2 tidy errors
    write_run(
        720,
        1,
        "tidy_01.jpg",
        "tidy",
        [
            {
                "name": "rau lạ",
                "raw_name": "rau lạ",
                "code": None,
                "quantity": None,
                "unit": None,
                "confidence": "HIGH",
                "note": None,
            }
        ],
    )
    write_run(720, 2, "tidy_01.jpg", "tidy", [], error="timeout")
    write_run(720, 1, "crowded_01.jpg", "crowded", [])

    # 1280px: hits all visible items across both scenes
    write_run(
        1280,
        1,
        "tidy_01.jpg",
        "tidy",
        [
            {
                "name": "trứng gà",
                "raw_name": "trứng gà",
                "code": "2001",
                "quantity": None,
                "unit": None,
                "confidence": "HIGH",
                "note": None,
            },
            {
                "name": "rau lạ",
                "raw_name": "rau lạ",
                "code": None,
                "quantity": None,
                "unit": None,
                "confidence": "HIGH",
                "note": None,
            },
        ],
    )
    write_run(
        1280,
        1,
        "crowded_01.jpg",
        "crowded",
        [
            {
                "name": "cà chua",
                "raw_name": "cà chua",
                "code": "3001",
                "quantity": None,
                "unit": None,
                "confidence": "HIGH",
                "note": None,
            }
        ],
    )

    pricing = PricingConfig(
        input_price_per_1m=2.0,
        output_price_per_1m=8.0,
        cached_input_price_per_1m=0.5,
        usd_vnd=25_000.0,
    )
    report = grade_eval(answers_path, out_dir, pricing)
    m720 = report.by_dim[720]
    m1280 = report.by_dim[1280]

    # 720px: 2 successful runs (tidy_01 visible=2, crowded_01 visible=1 => denom=3), TP=1
    assert m720.total_runs == 3
    assert m720.error_runs == 1
    assert m720.recall == pytest.approx(1 / 3)
    # Catalog match denominator is 0 on 720px because only "rau lạ" (code="") matched
    assert m720.catalog_match is None

    # 1280px: 2 successful runs, TP=3/3, catalog_match=2/2
    assert m1280.recall == pytest.approx(1.0)
    assert m1280.catalog_match == pytest.approx(1.0)
    # Cost per image: ((800 * 2.0 + 200 * 0.5 + 500 * 8.0) / 1_000_000) * 25_000 = 142.5 VND
    assert m1280.avg_cost_vnd == pytest.approx(142.5)

    markdown = render_markdown_report(report)
    assert "Token trung bình (input / output)" in markdown
    assert "Chênh lệch 1280 − 720" in markdown
    assert "| Khớp catalog |" in markdown
    assert "—" in markdown


def test_load_answers_rejects_invalid_schema(tmp_path: Path) -> None:
    missing_file = tmp_path / "missing_file.yaml"
    missing_file.write_text(
        yaml.safe_dump(
            {
                "version": 1,
                "images": [
                    {"scene": "tidy", "split": "dev", "visible": [], "hidden": []}
                ],
            }
        ),
        encoding="utf-8",
    )
    with pytest.raises(ValueError, match="file"):
        load_answers(missing_file)

    bad_scene = tmp_path / "bad_scene.yaml"
    bad_scene.write_text(
        yaml.safe_dump(
            {
                "version": 1,
                "images": [
                    {
                        "file": "a.jpg",
                        "scene": "kitchen",
                        "split": "dev",
                        "visible": [],
                        "hidden": [],
                    }
                ],
            }
        ),
        encoding="utf-8",
    )
    with pytest.raises(ValueError, match="scene"):
        load_answers(bad_scene)


def test_prefill_preserves_comments_existing_codes_and_inserts_missing_code_key(
    tmp_path: Path,
) -> None:
    answers_path = tmp_path / "answers.yaml"
    original = (
        "# Header comment\n"
        "version: 1\n"
        "images:\n"
        "  # Group: tidy\n"
        "  - file: tidy_01.jpg\n"
        "    scene: tidy\n"
        "    split: dev\n"
        "    visible:\n"
        '      - name: "trứng gà"\n'
        '        code: "9999"\n'
        '      - name: "rau muống"\n'
        '        code: ""\n'
        '      - name: "cà chua"\n'
        "    hidden: []\n"
    )
    answers_path.write_text(original, encoding="utf-8")

    parser = Mock()
    parser.resolve_master_ingredient.side_effect = lambda name: {
        "trứng gà": {"name": "Trứng gà", "code": "1111.0"},
        "rau muống": {"name": "Rau muống", "code": "2222.0"},
        "cà chua": {"name": "Cà chua", "code": "3333.0"},
    }.get(name)

    updated_count = prefill_answers(answers_path, parser)
    assert updated_count == 2

    backup_path = tmp_path / "answers.yaml.bak"
    assert backup_path.exists()
    assert backup_path.read_text(encoding="utf-8") == original

    updated_text = answers_path.read_text(encoding="utf-8")
    assert "# Header comment" in updated_text
    assert "# Group: tidy" in updated_text

    parsed = yaml.safe_load(updated_text)
    visible = parsed["images"][0]["visible"]
    assert visible[0]["code"] == "9999"
    assert visible[1]["code"] == "2222"
    assert visible[2]["code"] == "3333"


@pytest.mark.anyio
async def test_run_resume_skips_completed_and_fails_fast_on_missing_image(
    tmp_path: Path,
) -> None:
    images_dir = tmp_path / "images"
    images_dir.mkdir()
    (images_dir / "tidy_01.jpg").write_bytes(b"fake-bytes")

    answers_path = tmp_path / "answers.yaml"
    answers_path.write_text(
        yaml.safe_dump(
            {
                "version": 1,
                "images": [
                    {
                        "file": "tidy_01.jpg",
                        "scene": "tidy",
                        "split": "dev",
                        "visible": [{"name": "trứng gà", "code": "2001"}],
                        "hidden": [],
                    },
                    {
                        "file": "missing.jpg",
                        "scene": "single",
                        "split": "dev",
                        "visible": [],
                        "hidden": [],
                    },
                ],
            },
            allow_unicode=True,
        ),
        encoding="utf-8",
    )

    out_dir = tmp_path / "out"
    out_dir.mkdir()

    recognizer = Mock()
    recognizer.recognize_with_metadata = AsyncMock(
        return_value=(
            RecognizedPhoto(
                [
                    RecognizedItem(
                        "trứng gà", 6, PhotoUnit.PIECE, PhotoConfidence.HIGH, None
                    )
                ],
                False,
            ),
            RecognitionMetadata(
                model="gpt-test",
                max_dim=1280,
                processed_width=1280,
                processed_height=960,
                encoded_bytes=1234,
                mime_type="image/webp",
                finish_reason="stop",
                prompt_tokens=100,
                completion_tokens=50,
                reasoning_tokens=10,
                cached_tokens=0,
                raw_usage={},
                latency_ms=500.0,
            ),
        )
    )
    recognizer.aclose = AsyncMock()
    parser = Mock()
    parser.resolve_master_ingredient.return_value = {
        "name": "Trứng gà",
        "code": "2001.0",
    }

    # Fail-fast when missing.jpg does not exist
    with pytest.raises(FileNotFoundError, match="missing.jpg"):
        await run_eval(
            images_dir=images_dir,
            answers_path=answers_path,
            out_dir=out_dir,
            max_dims=[1280],
            split="dev",
            repeats=1,
            resume=True,
            recognizer_factory=lambda dim: recognizer,
            parser=parser,
        )
    recognizer.recognize_with_metadata.assert_not_awaited()

    # Now add missing.jpg and pre-populate tidy_01.jpg as completed
    (images_dir / "missing.jpg").write_bytes(b"fake-bytes-2")
    completed_file = out_dir / "dim1280_r1_tidy_01.jpg.json"
    completed_file.write_text(
        json.dumps({"file": "tidy_01.jpg", "error": None, "items": []}),
        encoding="utf-8",
    )

    await run_eval(
        images_dir=images_dir,
        answers_path=answers_path,
        out_dir=out_dir,
        max_dims=[1280],
        split="dev",
        repeats=1,
        resume=True,
        recognizer_factory=lambda dim: recognizer,
        parser=parser,
    )
    # Only missing.jpg should have been called because tidy_01.jpg was skipped by --resume
    assert recognizer.recognize_with_metadata.await_count == 1
    assert (out_dir / "dim1280_r1_missing.jpg.json").exists()
