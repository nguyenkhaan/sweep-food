"""Measure production guard + label/invoice OCR costs on exactly 25 images."""

from __future__ import annotations

import argparse
import asyncio
import csv
import json
from pathlib import Path
from uuid import uuid4

from PIL import Image

from AI.errors import ExtractionError, ImageNotSupportedError
from AI.extraction.ocr.image_guard import OCR_ACCEPTED, OpenAIImageGuard
from AI.extraction.ocr.openai_vision_ocr import OCR_MAX_DIM, OpenAIVisionOCR
from scripts.eval_ingredient_photo import COST_FIELDS, EvalCostClient, pricing_for_model
from src.core.setting import OPENAI_API_KEY, OPENAI_OCR_GUARD_MODEL, OPENAI_OCR_MODEL


def collect_images(images_dir: Path) -> list[Path]:
    """Reject missing, incomplete or corrupt datasets before billing."""
    if not images_dir.is_dir():
        raise ValueError(f"Image directory does not exist: {images_dir}")
    images = sorted(
        p
        for p in images_dir.rglob("*")
        if p.is_file()
        and p.suffix.lower()
        in {".jpg", ".jpeg", ".png", ".webp", ".bmp", ".tif", ".tiff"}
    )
    if len(images) != 25:
        raise ValueError(
            f"Expected exactly 25 images, found {len(images)} in {images_dir}"
        )
    for path in images:
        with Image.open(path) as image:
            image.verify()
    return images


async def run_eval(images_dir: Path, out_dir: Path) -> None:
    """Append provider usage using production guard and OCR components."""
    images = collect_images(images_dir)
    if not OPENAI_API_KEY.strip():
        raise ValueError("OPENAI_API_KEY is required")
    guard_pricing = pricing_for_model(OPENAI_OCR_GUARD_MODEL)
    ocr_pricing = pricing_for_model(OPENAI_OCR_MODEL)
    out_dir.mkdir(parents=True, exist_ok=True)
    csv_path = out_dir / "costs.csv"
    if csv_path.exists():
        with csv_path.open(encoding="utf-8", newline="") as handle:
            if next(csv.reader(handle), []) != list(COST_FIELDS):
                raise ValueError(
                    f"CSV schema mismatch: {csv_path}; use a new output directory"
                )
    else:
        with csv_path.open("w", encoding="utf-8", newline="") as handle:
            csv.DictWriter(handle, fieldnames=COST_FIELDS).writeheader()
    run_id = uuid4().hex
    artifact_dir = out_dir / run_id
    artifact_dir.mkdir()
    (artifact_dir / "images.txt").write_text(
        "\n".join(path.relative_to(images_dir).as_posix() for path in images) + "\n",
        encoding="utf-8",
    )
    guard_client = EvalCostClient(
        stage="guard",
        pricing=guard_pricing,
        csv_path=csv_path,
        run_id=run_id,
        model=OPENAI_OCR_GUARD_MODEL,
    )
    ocr_client = EvalCostClient(
        stage="ocr",
        pricing=ocr_pricing,
        csv_path=csv_path,
        run_id=run_id,
        model=OPENAI_OCR_MODEL,
    )
    # Match the production OCR client's two retries; guard uses one.
    ocr_client.max_retries = 2
    guard = OpenAIImageGuard(openai_client=guard_client)
    ocr = OpenAIVisionOCR(openai_client=ocr_client)
    print(
        f"run_id={run_id} guard={guard.model} ocr={ocr.model} "
        f"reasoning={ocr.reasoning_effort} max_dim={OCR_MAX_DIM} images=25 csv={csv_path}"
    )
    known_total = 0.0
    errors = incomplete = 0
    try:
        for index, path in enumerate(images, 1):
            name = path.relative_to(images_dir).as_posix()
            for client in (guard_client, ocr_client):
                client.records.clear()
                client.job = {"file": name, "max_dim": OCR_MAX_DIM, "repeat": 1}
            result = None
            verdict = None
            error = None
            try:
                content = path.read_bytes()
                verdict = await guard.classify(content)
                if not verdict.is_accepted_by(OCR_ACCEPTED):
                    raise ImageNotSupportedError(
                        verdict.reason or "Image is not a label or invoice"
                    )
                result = await ocr.recognize_image_bytes(content)
            except (
                ExtractionError,
                OSError,
                ValueError,
                TypeError,
                AttributeError,
            ) as exc:
                error = f"{type(exc).__name__}: {exc}"
            calls = guard_client.records + ocr_client.records
            known_cost = sum(call["cost_usd"] or 0 for call in calls)
            complete = bool(calls) and all(
                call["cost_usd"] is not None and call["usage_status"] == "reported"
                for call in calls
            )
            known_total += known_cost
            errors += error is not None
            incomplete += not complete
            record = {
                "run_id": run_id,
                "file": name,
                "guard_category": verdict.category.value if verdict else None,
                "ocr_model": ocr.model,
                "reasoning_effort": ocr.reasoning_effort,
                "result": result,
                "error": error,
                "api_calls": calls,
                "known_cost_usd": known_cost,
                "cost_complete": complete,
            }
            (artifact_dir / f"{index:02d}.json").write_text(
                json.dumps(record, ensure_ascii=False, indent=2), encoding="utf-8"
            )
            print(
                f"[{index}/25] {'ERR' if error else 'OK'} {name} "
                f"known_cum_cost=${known_total:.8f} cost_complete={complete}"
            )
    finally:
        await guard.aclose()
        await ocr.aclose()
    print(
        f"Completed run_id={run_id} known_total_usd=${known_total:.8f} "
        f"known_avg_usd=${known_total / 25:.8f} errors={errors} incomplete_cost_images={incomplete}"
    )


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--images", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    asyncio.run(run_eval(args.images, args.out))


if __name__ == "__main__":
    main()
