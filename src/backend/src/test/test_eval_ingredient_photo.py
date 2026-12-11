"""Unit tests for the ingredient photo evaluation CLI and grading logic."""

from __future__ import annotations

import csv
import json
from pathlib import Path
from unittest.mock import AsyncMock, Mock

import httpx
import pytest
import yaml

from AI.extraction.ocr.image_guard import GuardVerdict, ImageCategory
from AI.extraction.photo.ingredient_photo_recognizer import (
    PhotoConfidence,
    PhotoUnit,
    RecognitionMetadata,
    RecognizedItem,
    RecognizedPhoto,
)
from scripts.eval_ingredient_photo import (
    COST_FIELDS,
    AnswerItem,
    EvalCostClient,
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
    assert "Token TB nhận diện (input / output)" in markdown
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
    guard = Mock()
    guard.classify = AsyncMock(
        return_value=GuardVerdict(ImageCategory.INGREDIENTS_PHOTO, 1.0, "OK")
    )
    guard.aclose = AsyncMock()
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
            guard_factory=lambda: guard,
            recognizer_factory=lambda dim: recognizer,
            parser=parser,
        )
    recognizer.recognize_with_metadata.assert_not_awaited()

    # Now add missing.jpg and pre-populate tidy_01.jpg as completed
    (images_dir / "missing.jpg").write_bytes(b"fake-bytes-2")
    completed_file = out_dir / "dim1280_r1_tidy_01.jpg.json"
    completed_file.write_text(
        json.dumps(
            {
                "file": "tidy_01.jpg",
                "error": None,
                "items": [],
                "api_calls": [{"stage": "guard"}],
            }
        ),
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
        guard_factory=lambda: guard,
        recognizer_factory=lambda dim: recognizer,
        parser=parser,
    )
    # Only missing.jpg should have been called because tidy_01.jpg was skipped by --resume
    assert recognizer.recognize_with_metadata.await_count == 1
    assert (out_dir / "dim1280_r1_missing.jpg.json").exists()


@pytest.mark.anyio
async def test_cost_client_records_usage_before_invalid_answer_and_appends(
    tmp_path: Path,
) -> None:
    path = tmp_path / "costs.csv"
    with path.open("w", newline="") as handle:
        csv.DictWriter(handle, fieldnames=COST_FIELDS).writeheader()
    responses = [
        httpx.Response(
            200,
            json={
                "id": "call-1",
                "model": "guard-snapshot",
                "usage": {
                    "prompt_tokens": 100,
                    "completion_tokens": 20,
                    "prompt_tokens_details": {"cached_tokens": 40},
                },
                "choices": [{"message": {"content": "invalid json"}}],
            },
        ),
        httpx.Response(200, json={"choices": []}),
    ]
    async with httpx.AsyncClient(
        transport=httpx.MockTransport(lambda request: responses.pop(0))
    ) as http:
        client = EvalCostClient(
            stage="guard",
            pricing=PricingConfig(2, 12, 25000, 0.2),
            csv_path=path,
            run_id="run-1",
            model="guard",
        )
        client.api_key = "test"
        client._external_client = http
        from AI.errors import ExtractionBadResponseError

        with pytest.raises(ExtractionBadResponseError):
            await client.create_chat_completion_json([])
        await client.create_raw_chat_completion({"model": "guard"})
    with path.open() as handle:
        rows = list(csv.DictReader(handle))
    assert len(rows) == 2
    assert float(rows[0]["cost_usd"]) == pytest.approx(0.000368)
    assert float(rows[0]["cost_vnd"]) == pytest.approx(9.2)
    assert rows[0]["response_id"] == "call-1"
    assert rows[1]["usage_status"] == "unknown"
    assert rows[1]["cost_vnd"] == ""


@pytest.mark.parametrize("rates", [(float("nan"), 1, 25000), (-1, 1, 25000), (1, 1, 0)])
def test_pricing_rejects_invalid_rates(rates: tuple[float, float, float]) -> None:
    with pytest.raises(ValueError):
        PricingConfig(*rates)


@pytest.mark.anyio
@pytest.mark.parametrize("exchange_rate", [None, 25000])
async def test_run_records_both_stages_rejections_and_failed_recognition(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch, exchange_rate: float | None
) -> None:
    from io import BytesIO

    from PIL import Image

    import scripts.eval_ingredient_photo as evaluation
    from AI.llm.openai_client import OpenAIClient

    monkeypatch.setattr(evaluation, "OPENAI_API_KEY", "test")
    monkeypatch.setattr("AI.llm.openai_client.OPENAI_API_KEY", "test")
    monkeypatch.setattr("AI.extraction.ocr.image_guard.OPENAI_API_KEY", "test")
    monkeypatch.setattr(
        "AI.extraction.photo.ingredient_photo_recognizer.OPENAI_API_KEY", "test"
    )
    image = BytesIO()
    Image.new("RGB", (10, 10)).save(image, format="PNG")
    names = ["accepted.png", "rejected.png", "invalid.png"]
    for name in names:
        (tmp_path / name).write_bytes(image.getvalue())
    answers = tmp_path / "answers.yaml"
    answers.write_text(
        yaml.safe_dump(
            {
                "version": 1,
                "images": [
                    {
                        "file": name,
                        "scene": "single",
                        "split": "test",
                        "visible": [],
                        "hidden": [],
                    }
                    for name in names
                ],
            }
        )
    )
    contents = [
        '{"category":"ingredients_photo","confidence":1}',
        '{"items":[]}',
        '{"category":"other","confidence":1}',
        '{"category":"ingredients_photo","confidence":1}',
        "invalid json",
    ]
    calls: list[str] = []

    def respond(request: httpx.Request) -> httpx.Response:
        calls.append(json.loads(request.content)["model"])
        return httpx.Response(
            200,
            json={
                "id": f"response-{len(calls)}",
                "model": calls[-1],
                "usage": {"prompt_tokens": 100, "completion_tokens": 20},
                "choices": [
                    {
                        "finish_reason": "stop",
                        "message": {"content": contents[(len(calls) - 1) % 5]},
                    }
                ],
            },
        )

    out = tmp_path / "out"
    pricing = PricingConfig(2, 12, exchange_rate)
    guard_pricing = PricingConfig(0.15, 0.6, exchange_rate)
    async with httpx.AsyncClient(transport=httpx.MockTransport(respond)) as http:
        monkeypatch.setattr(OpenAIClient, "_get_client", lambda self: http)
        for _ in range(2):
            await run_eval(
                images_dir=tmp_path,
                answers_path=answers,
                out_dir=out,
                max_dims=[720],
                split="test",
                parser=Mock(),
                pricing=pricing,
                guard_pricing=guard_pricing,
            )
    with (out / "costs.csv").open() as handle:
        rows = list(csv.DictReader(handle))
    assert len(rows) == 10
    assert len({row["run_id"] for row in rows}) == 2
    assert [row["stage"] for row in rows[:5]] == [
        "guard",
        "recognition",
        "guard",
        "guard",
        "recognition",
    ]
    assert sum(float(row["cost_usd"]) for row in rows) == pytest.approx(0.001922)
    if exchange_rate is None:
        assert all(row["cost_vnd"] == "" and row["usd_vnd"] == "" for row in rows)
    else:
        assert sum(float(row["cost_vnd"]) for row in rows) == pytest.approx(48.05)
    rejected = json.loads((out / "dim720_r1_rejected.png.json").read_text())
    assert rejected["error"].startswith("ImageNotSupportedError")
    assert rejected["cost_complete"] is True
    invalid = json.loads((out / "dim720_r1_invalid.png.json").read_text())
    assert invalid["metadata"] is None
    assert len(invalid["api_calls"]) == 2
    metrics = grade_eval(answers, out, pricing).by_dim[720]
    assert metrics.avg_cost_usd == pytest.approx(0.000961 / 3)
    if exchange_rate is None:
        assert metrics.avg_cost_vnd is None
    else:
        assert metrics.avg_cost_vnd == pytest.approx(24.025 / 3)
    assert metrics.error_runs == 2
    assert metrics.incomplete_cost_runs == 0


@pytest.mark.anyio
async def test_cost_client_marks_retry_cost_as_partial(tmp_path: Path) -> None:
    path = tmp_path / "costs.csv"
    with path.open("w", newline="") as handle:
        csv.DictWriter(handle, fieldnames=COST_FIELDS).writeheader()
    responses = [
        httpx.Response(429),
        httpx.Response(
            200, json={"usage": {"prompt_tokens": 100, "completion_tokens": 20}}
        ),
    ]
    async with httpx.AsyncClient(
        transport=httpx.MockTransport(lambda request: responses.pop(0))
    ) as http:
        client = EvalCostClient(
            stage="guard",
            pricing=PricingConfig(2, 12, 25000),
            csv_path=path,
            run_id="retry",
            model="guard",
        )
        client.api_key = "test"
        client._external_client = http
        await client.create_raw_chat_completion({"model": "guard"})
    assert client.records[0]["http_attempts"] == 2
    assert client.records[0]["usage_status"] == "partial_retry"
    assert client.records[0]["cost_vnd"] == pytest.approx(11)


@pytest.mark.parametrize(
    "model,rates",
    [
        ("gpt-5.6-terra", (2, 12, 0.2)),
        ("gpt-4o-mini", (0.15, 0.6, 0.075)),
        ("gpt-4o-mini-2024-07-18", (0.15, 0.6, 0.075)),
    ],
)
def test_verified_pricing_selected_by_model(
    model: str, rates: tuple[float, float, float]
) -> None:
    from scripts.eval_ingredient_photo import pricing_for_model

    pricing = pricing_for_model(model, 25000)
    assert (
        pricing.input_price_per_1m,
        pricing.output_price_per_1m,
        pricing.cached_input_price_per_1m,
    ) == rates


def test_run_cli_selects_prices_without_price_arguments(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    import scripts.eval_ingredient_photo as evaluation

    run = AsyncMock()
    monkeypatch.setattr(evaluation, "run_eval", run)
    monkeypatch.setattr(evaluation, "OPENAI_API_KEY", "test")
    monkeypatch.setattr(evaluation, "OPENAI_INGREDIENT_PHOTO_MODEL", "gpt-5.6-terra")
    monkeypatch.setattr(evaluation, "OPENAI_OCR_GUARD_MODEL", "gpt-4o-mini")
    assert (
        evaluation.main(
            [
                "run",
                "--images",
                "images",
                "--answers",
                "answers.yaml",
                "--out",
                "out",
                "--max-dim",
                "720",
                "--usd-vnd",
                "25000",
            ]
        )
        == 0
    )
    kwargs = run.await_args.kwargs
    assert kwargs["pricing"] == PricingConfig(2, 12, 25000, 0.2)
    assert kwargs["guard_pricing"] == PricingConfig(0.15, 0.6, 25000, 0.075)


def test_unknown_guard_model_stops_before_run(monkeypatch: pytest.MonkeyPatch) -> None:
    import scripts.eval_ingredient_photo as evaluation

    run = AsyncMock()
    monkeypatch.setattr(evaluation, "run_eval", run)
    monkeypatch.setattr(evaluation, "OPENAI_API_KEY", "test")
    monkeypatch.setattr(evaluation, "OPENAI_INGREDIENT_PHOTO_MODEL", "gpt-5.6-terra")
    monkeypatch.setattr(evaluation, "OPENAI_OCR_GUARD_MODEL", "unknown-model")
    assert (
        evaluation.main(
            [
                "run",
                "--images",
                "images",
                "--answers",
                "answers.yaml",
                "--out",
                "out",
                "--max-dim",
                "720",
                "--usd-vnd",
                "25000",
            ]
        )
        == 2
    )
    run.assert_not_awaited()


def test_run_cli_defaults_to_usd_without_exchange_rate(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    import scripts.eval_ingredient_photo as evaluation

    run = AsyncMock()
    monkeypatch.setattr(evaluation, "run_eval", run)
    monkeypatch.setattr(evaluation, "OPENAI_API_KEY", "test")
    monkeypatch.setattr(evaluation, "OPENAI_INGREDIENT_PHOTO_MODEL", "gpt-5.6-terra")
    monkeypatch.setattr(evaluation, "OPENAI_OCR_GUARD_MODEL", "gpt-4o-mini")
    assert (
        evaluation.main(
            [
                "run",
                "--images",
                "images",
                "--answers",
                "answers.yaml",
                "--out",
                "out",
                "--max-dim",
                "720",
            ]
        )
        == 0
    )
    pricing = run.await_args.kwargs["pricing"]
    assert pricing.usd_vnd is None
    assert pricing.cost_usd(100, 20) == pytest.approx(0.00044)
    assert pricing.cost_vnd(100, 20) is None
