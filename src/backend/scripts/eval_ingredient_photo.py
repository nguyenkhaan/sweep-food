"""Evaluate ingredient photo recognition prompts and resolutions (prefill, run, grade)."""

from __future__ import annotations

import argparse
import asyncio
import csv
import json
import math
import re
import statistics
import sys
import time
import unicodedata
from collections import Counter
from collections.abc import Callable, Sequence
from dataclasses import asdict, dataclass
from datetime import UTC, datetime
from pathlib import Path
from typing import Any
from uuid import uuid4

import httpx
import yaml

from AI.catalog.snapshot import load_snapshot_from_bundle
from AI.errors import ExtractionError, ImageNotSupportedError
from AI.extraction.ocr.image_guard import INGREDIENTS_PHOTO_ACCEPTED, OpenAIImageGuard
from AI.extraction.pantry_parser import CatalogPantryParser, PantryItemMatcher
from AI.extraction.photo.ingredient_photo_recognizer import (
    CONFIDENCE_RANK,
    OpenAIIngredientPhotoRecognizer,
    PhotoConfidence,
    RecognitionMetadata,
)
from AI.llm.openai_client import OpenAIClient
from AI.smart_parser.matching import count_master_usage
from src.core.setting import (
    INGREDIENT_PHOTO_DEADLINE_SECONDS,
    OPENAI_API_KEY,
    OPENAI_GUARD_TIMEOUT_SECONDS,
    OPENAI_INGREDIENT_PHOTO_MODEL,
    OPENAI_OCR_GUARD_MODEL,
)
from src.module.extractions.extraction_service import normalize_catalog_code
from src.module.extractions.photo_line_items import MAX_PHOTO_LINE_ITEMS

VALID_SCENES: frozenset[str] = frozenset({"tidy", "crowded", "single"})
VALID_SPLITS: frozenset[str] = frozenset({"dev", "test"})
SCENE_LABELS: tuple[tuple[str, str], ...] = (
    ("tidy", "Tidy"),
    ("crowded", "Crowded"),
    ("single", "Single"),
)

_VISIBLE_KEY_RE = re.compile(r"^(\s*)visible\s*:\s*(?:#.*)?$")
_SECTION_KEY_RE = re.compile(r"^(\s*)([A-Za-z_][A-Za-z0-9_]*)\s*:")
_ITEM_NAME_RE = re.compile(r"^(\s*)-\s+name\s*:\s*(.+?)\s*(?:#.*)?$")
_CODE_LINE_RE = re.compile(r"^(\s*)code\s*:\s*(.*?)(\s*#.*)?$")


@dataclass(frozen=True)
class AnswerItem:
    """One labeled ingredient in answers.yaml."""

    name: str
    code: str
    aliases: tuple[str, ...]


@dataclass(frozen=True)
class ImageAnswer:
    """Ground-truth annotation for a single evaluation image."""

    file: str
    scene: str
    split: str
    visible: tuple[AnswerItem, ...]
    hidden: tuple[AnswerItem, ...]


@dataclass(frozen=True)
class AnswersDataset:
    """Validated answers.yaml dataset."""

    version: int
    images: tuple[ImageAnswer, ...]


@dataclass(frozen=True)
class PredictedItem:
    """One deduplicated predicted ingredient saved in a run JSON."""

    name: str
    raw_name: str
    code: str | None
    quantity: float | None
    unit: str | None
    confidence: str
    note: str | None


@dataclass(frozen=True)
class ImageMatchResult:
    """Deterministic 1-1 matching outcome for one image run."""

    true_positives: tuple[tuple[PredictedItem, AnswerItem], ...]
    hidden_matches: tuple[tuple[PredictedItem, AnswerItem], ...]
    false_positives: tuple[PredictedItem, ...]
    missed_visible: tuple[AnswerItem, ...]


@dataclass(frozen=True)
class PricingConfig:
    """Token pricing and FX rate for cost estimation."""

    input_price_per_1m: float
    output_price_per_1m: float
    usd_vnd: float | None = None
    cached_input_price_per_1m: float | None = None

    def __post_init__(self) -> None:
        rates = [self.input_price_per_1m, self.output_price_per_1m]
        if self.cached_input_price_per_1m is not None:
            rates.append(self.cached_input_price_per_1m)
        if any(not math.isfinite(rate) or rate < 0 for rate in rates):
            raise ValueError("Token prices must be finite and non-negative")
        if self.usd_vnd is not None and (
            not math.isfinite(self.usd_vnd) or self.usd_vnd <= 0
        ):
            raise ValueError("usd_vnd must be finite and positive")

    def cost_usd(
        self,
        prompt_tokens: int,
        completion_tokens: int,
        cached_tokens: int = 0,
    ) -> float:
        """Compute request cost in USD separating cached and non-cached input tokens."""
        cached = max(0, min(cached_tokens, prompt_tokens))
        non_cached = max(0, prompt_tokens - cached)
        cached_rate = (
            self.cached_input_price_per_1m
            if self.cached_input_price_per_1m is not None
            else self.input_price_per_1m
        )
        usd = (
            non_cached * self.input_price_per_1m
            + cached * cached_rate
            + completion_tokens * self.output_price_per_1m
        ) / 1_000_000.0
        return usd

    def cost_vnd(
        self, prompt_tokens: int, completion_tokens: int, cached_tokens: int = 0
    ) -> float | None:
        """Convert only when an exchange rate was explicitly supplied."""
        if self.usd_vnd is None:
            return None
        return (
            self.cost_usd(prompt_tokens, completion_tokens, cached_tokens)
            * self.usd_vnd
        )


# OpenAI Standard USD/1M tokens, checked 2026-12-11:
# https://developers.openai.com/api/docs/pricing.md
OPENAI_STANDARD_PRICES = {
    "gpt-5.6-terra": (2.0, 12.0, 0.20),
    "gpt-4o-mini": (0.15, 0.60, 0.075),
    "gpt-4o-mini-2024-07-18": (0.15, 0.60, 0.075),
}


def pricing_for_model(model: str, usd_vnd: float | None = None) -> PricingConfig:
    """Select verified OpenAI rates; never guess a price for another model."""
    if model not in OPENAI_STANDARD_PRICES:
        raise ValueError(
            f"No verified OpenAI Standard pricing for model {model!r}; "
            "update OPENAI_STANDARD_PRICES from https://developers.openai.com/api/docs/pricing.md"
        )
    input_rate, output_rate, cached_rate = OPENAI_STANDARD_PRICES[model]
    return PricingConfig(input_rate, output_rate, usd_vnd, cached_rate)


COST_FIELDS = (
    "run_id",
    "timestamp_utc",
    "file",
    "max_dim",
    "repeat",
    "stage",
    "requested_model",
    "response_model",
    "response_id",
    "prompt_tokens",
    "cached_tokens",
    "completion_tokens",
    "input_price_per_1m",
    "cached_input_price_per_1m",
    "output_price_per_1m",
    "usd_vnd",
    "cost_usd",
    "cost_vnd",
    "usage_status",
    "http_attempts",
    "error",
)


class EvalCostClient(OpenAIClient):
    """Keep provider usage before response parsing, including rejected/invalid answers."""

    def __init__(
        self,
        *,
        stage: str,
        pricing: PricingConfig | None,
        csv_path: Path,
        run_id: str,
        model: str,
    ) -> None:
        super().__init__(model=model, max_retries=1)
        self.stage = stage
        self.pricing = pricing
        self.csv_path = csv_path
        self.run_id = run_id
        self.job: dict[str, object] = {}
        self.records: list[dict[str, Any]] = []
        self.http_attempts = 0

    async def _count_attempt(self, request: httpx.Request) -> None:
        self.http_attempts += 1

    def _get_client(self) -> httpx.AsyncClient:
        client = super()._get_client()
        if self._count_attempt not in client.event_hooks["request"]:
            client.event_hooks["request"].append(self._count_attempt)
        return client

    async def create_raw_chat_completion(
        self, payload: dict[str, Any], **kwargs: Any
    ) -> dict[str, Any]:
        self.http_attempts = 0
        response: dict[str, Any] = {}
        error = ""
        try:
            response = await super().create_raw_chat_completion(payload, **kwargs)
            return response
        except ExtractionError as exc:
            error = type(exc).__name__
            raise
        finally:
            raw_usage = response.get("usage")
            usage = raw_usage if isinstance(raw_usage, dict) else {}
            raw_details = usage.get("prompt_tokens_details")
            details = raw_details if isinstance(raw_details, dict) else {}
            prompt = usage.get("prompt_tokens")
            completion = usage.get("completion_tokens")
            cached = details.get("cached_tokens", 0)
            known = all(
                isinstance(v, int) and not isinstance(v, bool) and v >= 0
                for v in (prompt, completion, cached)
            )
            cost = (
                self.pricing.cost_usd(prompt, completion, cached)
                if known
                and isinstance(prompt, int)
                and isinstance(completion, int)
                and self.pricing is not None
                else None
            )
            row = dict.fromkeys(COST_FIELDS, None)
            row.update(self.job)
            row.update(
                run_id=self.run_id,
                timestamp_utc=datetime.now(UTC).isoformat(),
                stage=self.stage,
                requested_model=payload.get("model"),
                response_model=response.get("model"),
                response_id=response.get("id"),
                prompt_tokens=prompt,
                cached_tokens=cached,
                completion_tokens=completion,
                cost_usd=cost,
                cost_vnd=cost * self.pricing.usd_vnd
                if cost is not None
                and self.pricing
                and self.pricing.usd_vnd is not None
                else None,
                usage_status=("partial_retry" if self.http_attempts > 1 else "reported")
                if known
                else "unknown",
                http_attempts=self.http_attempts,
                error=error,
            )
            if self.pricing:
                row.update(asdict(self.pricing))
            self.records.append(row)
            with self.csv_path.open("a", encoding="utf-8", newline="") as handle:
                csv.DictWriter(handle, fieldnames=COST_FIELDS).writerow(row)


@dataclass(frozen=True)
class SceneMetrics:
    """Aggregated metrics for a single scene type at one resolution."""

    recall: float | None
    hallucinations_per_image: float | None
    successful_runs: int


@dataclass(frozen=True)
class DimMetrics:
    """Aggregated metrics for one max_dim across all evaluated runs."""

    max_dim: int
    total_runs: int
    successful_runs: int
    error_runs: int
    recall: float | None
    hallucinations_per_image: float | None
    catalog_match: float | None
    latency_p50_s: float | None
    latency_p90_s: float | None
    avg_cost_vnd: float | None
    avg_cost_usd: float | None
    incomplete_cost_runs: int
    avg_prompt_tokens: float | None
    avg_cached_tokens: float | None
    avg_completion_tokens: float | None
    avg_reasoning_tokens: float | None
    by_scene: dict[str, SceneMetrics]
    top_hallucinations: tuple[tuple[str, int], ...]
    top_missed: tuple[tuple[str, int], ...]
    top_catalog_mismatches: tuple[tuple[str, int], ...]


@dataclass(frozen=True)
class GradeReport:
    """Full grading report across one or more resolutions."""

    dims: tuple[int, ...]
    by_dim: dict[int, DimMetrics]


def build_catalog_parser() -> CatalogPantryParser:
    """Construct CatalogPantryParser identically to production AIExtractionService."""
    snapshot = load_snapshot_from_bundle()
    return CatalogPantryParser(
        master_alias_index=snapshot.master_alias_index,
        master_by_code=snapshot.master_by_code,
        master_usage=count_master_usage(snapshot.ingredients),
    )


def normalize_name(text: str) -> str:
    """Normalize an ingredient name for case- and spacing-insensitive matching."""
    return " ".join(unicodedata.normalize("NFC", text).casefold().split())


def _schema_error(message: str) -> ValueError:
    return ValueError(message)


def _parse_answer_item(raw: object, *, allow_string: bool) -> AnswerItem:
    if allow_string and isinstance(raw, str):
        cleaned = raw.strip()
        if not cleaned:
            raise _schema_error("Hidden item string must not be empty.")
        return AnswerItem(name=cleaned, code="", aliases=())
    if not isinstance(raw, dict):
        raise _schema_error("Answer item must be a mapping.")
    raw_name = raw.get("name")
    if not isinstance(raw_name, str) or not raw_name.strip():
        raise _schema_error("Answer item requires a non-empty 'name'.")
    code = normalize_catalog_code(raw.get("code")) or ""
    raw_aliases = raw.get("aliases")
    aliases: list[str] = []
    if raw_aliases is not None:
        if not isinstance(raw_aliases, list):
            raise _schema_error("Answer item 'aliases' must be a list.")
        for alias in raw_aliases:
            if not isinstance(alias, str) or not alias.strip():
                raise _schema_error("Each alias must be a non-empty string.")
            aliases.append(alias.strip())
    return AnswerItem(name=raw_name.strip(), code=code, aliases=tuple(aliases))


def load_answers(path: Path) -> AnswersDataset:
    """Load and strictly validate answers.yaml."""
    raw_data: object = yaml.safe_load(path.read_text(encoding="utf-8"))
    if not isinstance(raw_data, dict):
        raise _schema_error("answers.yaml root must be a mapping.")
    version = raw_data.get("version")
    if not isinstance(version, int) or isinstance(version, bool):
        raise _schema_error("answers.yaml requires an integer 'version'.")
    raw_images = raw_data.get("images")
    if not isinstance(raw_images, list):
        raise _schema_error("answers.yaml requires an 'images' list.")

    images: list[ImageAnswer] = []
    seen_files: set[str] = set()
    for idx, entry in enumerate(raw_images):
        if not isinstance(entry, dict):
            raise _schema_error(f"images[{idx}] must be a mapping.")
        file_name = entry.get("file")
        if not isinstance(file_name, str) or not file_name.strip():
            raise _schema_error(f"images[{idx}] requires a non-empty 'file'.")
        if file_name in seen_files:
            raise _schema_error(f"Duplicate image file in answers.yaml: {file_name}")
        seen_files.add(file_name)

        scene = entry.get("scene")
        if not isinstance(scene, str) or scene not in VALID_SCENES:
            raise _schema_error(
                f"images[{idx}] has invalid 'scene': {scene!r}; expected one of {sorted(VALID_SCENES)}."
            )
        split = entry.get("split")
        if not isinstance(split, str) or split not in VALID_SPLITS:
            raise _schema_error(
                f"images[{idx}] has invalid 'split': {split!r}; expected one of {sorted(VALID_SPLITS)}."
            )
        raw_visible = entry.get("visible")
        raw_hidden = entry.get("hidden")
        if not isinstance(raw_visible, list):
            raise _schema_error(f"images[{idx}] requires a 'visible' list.")
        if not isinstance(raw_hidden, list):
            raise _schema_error(f"images[{idx}] requires a 'hidden' list.")

        visible = tuple(
            _parse_answer_item(item, allow_string=False) for item in raw_visible
        )
        hidden = tuple(
            _parse_answer_item(item, allow_string=True) for item in raw_hidden
        )
        images.append(
            ImageAnswer(
                file=file_name.strip(),
                scene=scene,
                split=split,
                visible=visible,
                hidden=hidden,
            )
        )
    return AnswersDataset(version=version, images=tuple(images))


def _confidence_enum(value: str) -> PhotoConfidence:
    try:
        return PhotoConfidence(value.strip().upper())
    except ValueError:
        return PhotoConfidence.LOW


def dedup_predictions(items: Sequence[PredictedItem]) -> list[PredictedItem]:
    """Apply production deduplication, confidence ranking, and 30-item cap."""
    merged: dict[str, PredictedItem] = {}
    for item in items:
        norm_code = normalize_catalog_code(item.code)
        key = (
            f"code:{norm_code}"
            if norm_code is not None
            else f"name:{unicodedata.normalize('NFC', item.name).casefold().strip()}"
        )
        normalized_item = PredictedItem(
            name=item.name,
            raw_name=item.raw_name,
            code=norm_code,
            quantity=item.quantity,
            unit=item.unit,
            confidence=_confidence_enum(item.confidence).value,
            note=item.note,
        )
        previous = merged.get(key)
        if previous is None:
            merged[key] = normalized_item
            continue

        quantity = previous.quantity
        if (
            quantity is not None
            and normalized_item.quantity is not None
            and previous.unit == normalized_item.unit
        ):
            quantity += normalized_item.quantity
        lower_conf = max(
            (
                _confidence_enum(previous.confidence),
                _confidence_enum(normalized_item.confidence),
            ),
            key=CONFIDENCE_RANK.__getitem__,
        )
        merged[key] = PredictedItem(
            name=previous.name,
            raw_name=previous.raw_name,
            code=previous.code,
            quantity=quantity,
            unit=previous.unit,
            confidence=lower_conf.value,
            note=previous.note if previous.note is not None else normalized_item.note,
        )

    ordered = sorted(
        merged.values(),
        key=lambda item: CONFIDENCE_RANK[_confidence_enum(item.confidence)],
    )
    return ordered[:MAX_PHOTO_LINE_ITEMS]


def _run_three_pass_match(
    preds: Sequence[PredictedItem],
    unmatched_pred_indices: list[int],
    targets: Sequence[AnswerItem],
) -> tuple[list[tuple[PredictedItem, AnswerItem]], list[int], list[AnswerItem]]:
    """Run deterministic 3-pass 1-1 matching (code -> normalized name -> aliases)."""
    matched_pairs: list[tuple[PredictedItem, AnswerItem]] = []
    used_preds: set[int] = set()
    used_targets: set[int] = set()

    # Pass 1: exact normalized catalog code
    for p_idx in unmatched_pred_indices:
        if p_idx in used_preds:
            continue
        p_code = normalize_catalog_code(preds[p_idx].code)
        if not p_code:
            continue
        for t_idx, target in enumerate(targets):
            if t_idx in used_targets or not target.code:
                continue
            if p_code == target.code:
                used_preds.add(p_idx)
                used_targets.add(t_idx)
                matched_pairs.append((preds[p_idx], target))
                break

    # Pass 2: normalized name (pred.name or pred.raw_name == ans.name)
    for p_idx in unmatched_pred_indices:
        if p_idx in used_preds:
            continue
        p_names = {
            normalize_name(preds[p_idx].name),
            normalize_name(preds[p_idx].raw_name),
        }
        for t_idx, target in enumerate(targets):
            if t_idx in used_targets:
                continue
            if normalize_name(target.name) in p_names:
                used_preds.add(p_idx)
                used_targets.add(t_idx)
                matched_pairs.append((preds[p_idx], target))
                break

    # Pass 3: aliases
    for p_idx in unmatched_pred_indices:
        if p_idx in used_preds:
            continue
        p_names = {
            normalize_name(preds[p_idx].name),
            normalize_name(preds[p_idx].raw_name),
        }
        for t_idx, target in enumerate(targets):
            if t_idx in used_targets or not target.aliases:
                continue
            alias_norms = {normalize_name(alias) for alias in target.aliases}
            if p_names & alias_norms:
                used_preds.add(p_idx)
                used_targets.add(t_idx)
                matched_pairs.append((preds[p_idx], target))
                break

    remaining_preds = [idx for idx in unmatched_pred_indices if idx not in used_preds]
    unmatched_targets = [
        target for t_idx, target in enumerate(targets) if t_idx not in used_targets
    ]
    return matched_pairs, remaining_preds, unmatched_targets


def match_image_predictions(
    predictions: Sequence[PredictedItem], answer: ImageAnswer
) -> ImageMatchResult:
    """Match predictions against visible first, then hidden, using 3-pass 1-1 matching."""
    initial_indices = list(range(len(predictions)))
    tp_pairs, rem_after_visible, missed_visible = _run_three_pass_match(
        predictions, initial_indices, answer.visible
    )
    hidden_pairs, rem_after_hidden, _ = _run_three_pass_match(
        predictions, rem_after_visible, answer.hidden
    )
    false_positives = tuple(predictions[idx] for idx in rem_after_hidden)
    return ImageMatchResult(
        true_positives=tuple(tp_pairs),
        hidden_matches=tuple(hidden_pairs),
        false_positives=false_positives,
        missed_visible=tuple(missed_visible),
    )


def _is_empty_yaml_scalar(raw_value: str) -> bool:
    stripped = raw_value.strip()
    return stripped in {"", '""', "''", "null", "Null", "NULL", "~"}


def prefill_answers(answers_path: Path, parser: PantryItemMatcher) -> int:
    """Fill missing/empty catalog codes in answers.yaml while preserving comments."""
    load_answers(answers_path)
    original_text = answers_path.read_text(encoding="utf-8")
    lines = original_text.splitlines(keepends=True)

    output_lines: list[str] = []
    in_visible = False
    visible_indent = -1
    updated_count = 0

    idx = 0
    while idx < len(lines):
        line = lines[idx]
        stripped = line.strip()

        if not stripped or stripped.startswith("#"):
            output_lines.append(line)
            idx += 1
            continue

        vis_match = _VISIBLE_KEY_RE.match(line)
        if vis_match:
            in_visible = True
            visible_indent = len(vis_match.group(1))
            output_lines.append(line)
            idx += 1
            continue

        if in_visible:
            current_indent = len(line) - len(line.lstrip(" "))
            if current_indent <= visible_indent and (
                not stripped.startswith("-") or _SECTION_KEY_RE.match(line)
            ):
                in_visible = False

        if in_visible:
            item_match = _ITEM_NAME_RE.match(line)
            if item_match:
                item_indent = item_match.group(1)
                field_indent = f"{item_indent}  "
                raw_name_scalar = item_match.group(2)
                parsed_name = yaml.safe_load(raw_name_scalar)
                item_name = str(parsed_name).strip() if parsed_name is not None else ""

                block_lines = [line]
                scan = idx + 1
                item_indent_len = len(item_indent)
                while scan < len(lines):
                    next_line = lines[scan]
                    next_stripped = next_line.strip()
                    if not next_stripped or next_stripped.startswith("#"):
                        block_lines.append(next_line)
                        scan += 1
                        continue
                    next_indent = len(next_line) - len(next_line.lstrip(" "))
                    if next_indent <= item_indent_len:
                        break
                    block_lines.append(next_line)
                    scan += 1

                code_line_pos: int | None = None
                for pos in range(1, len(block_lines)):
                    if _CODE_LINE_RE.match(block_lines[pos]):
                        code_line_pos = pos
                        break

                if code_line_pos is not None:
                    code_match = _CODE_LINE_RE.match(block_lines[code_line_pos])
                    assert code_match is not None
                    existing_val = code_match.group(2)
                    trailing_comment = code_match.group(3) or ""
                    if _is_empty_yaml_scalar(existing_val):
                        matched = parser.resolve_master_ingredient(item_name)
                        resolved_code = (
                            normalize_catalog_code(matched.get("code"))
                            if matched is not None
                            else None
                        )
                        if resolved_code:
                            newline = (
                                "\n"
                                if block_lines[code_line_pos].endswith("\n")
                                else ""
                            )
                            block_lines[code_line_pos] = (
                                f'{code_match.group(1)}code: "{resolved_code}"'
                                f"{trailing_comment}{newline}"
                            )
                            updated_count += 1
                else:
                    matched = parser.resolve_master_ingredient(item_name)
                    resolved_code = (
                        normalize_catalog_code(matched.get("code"))
                        if matched is not None
                        else None
                    )
                    if resolved_code:
                        block_lines.insert(
                            1, f'{field_indent}code: "{resolved_code}"\n'
                        )
                        updated_count += 1

                output_lines.extend(block_lines)
                idx = scan
                continue

        output_lines.append(line)
        idx += 1

    new_text = "".join(output_lines)
    # Validate YAML syntax and schema before overwriting original file
    parsed_check: object = yaml.safe_load(new_text)
    if not isinstance(parsed_check, dict):
        raise _schema_error("Prefilled YAML failed validation.")

    backup_path = answers_path.with_name(f"{answers_path.name}.bak")
    backup_path.write_text(original_text, encoding="utf-8")
    answers_path.write_text(new_text, encoding="utf-8")
    load_answers(answers_path)
    return updated_count


def _select_images(dataset: AnswersDataset, split: str) -> list[ImageAnswer]:
    if split == "all":
        return list(dataset.images)
    return [img for img in dataset.images if img.split == split]


def _output_filename(max_dim: int, repeat: int, image_file: str) -> str:
    return f"dim{max_dim}_r{repeat}_{image_file}.json"


def _is_completed_run(path: Path) -> bool:
    if not path.is_file():
        return False
    try:
        data: object = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return False
    return (
        isinstance(data, dict)
        and data.get("error") is None
        and isinstance(data.get("api_calls"), list)
        and bool(data["api_calls"])
    )


async def run_eval(
    *,
    images_dir: Path,
    answers_path: Path,
    out_dir: Path,
    max_dims: Sequence[int],
    split: str = "dev",
    repeats: int = 1,
    prompt_file: Path | None = None,
    reasoning_effort: str | None = None,
    enhance_contrast: bool = False,
    resume: bool = False,
    pricing: PricingConfig | None = None,
    recognizer_factory: Callable[[int], OpenAIIngredientPhotoRecognizer] | None = None,
    parser: PantryItemMatcher | None = None,
    guard_pricing: PricingConfig | None = None,
    guard_factory: Callable[[], OpenAIImageGuard] | None = None,
) -> None:
    """Execute evaluation runs sequentially and persist JSON artifacts to out_dir."""
    if repeats < 1 or not max_dims or any(dim <= 0 for dim in max_dims):
        raise ValueError("repeats and max_dims must be positive")
    dataset = load_answers(answers_path)
    selected = _select_images(dataset, split)

    # Fail-fast: verify all selected image files exist before any OpenAI API call
    missing = [img.file for img in selected if not (images_dir / img.file).is_file()]
    if missing:
        raise FileNotFoundError(
            f"Missing {len(missing)} image(s) in {images_dir}: {', '.join(missing[:5])}"
        )

    prompt_text = (
        prompt_file.read_text(encoding="utf-8").strip()
        if prompt_file is not None
        else None
    )
    catalog_parser = parser or build_catalog_parser()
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
    print(
        f"run_id={run_id} guard={OPENAI_OCR_GUARD_MODEL} recognizer={OPENAI_INGREDIENT_PHOTO_MODEL} csv={csv_path}"
    )
    total_prompt_tokens = 0
    total_cached_tokens = 0
    total_completion_tokens = 0
    total_cost_usd = 0.0
    total_jobs = len(max_dims) * repeats * len(selected)
    done_jobs = 0

    for dim in max_dims:
        guard_client = EvalCostClient(
            stage="guard",
            pricing=guard_pricing,
            csv_path=csv_path,
            run_id=run_id,
            model=OPENAI_OCR_GUARD_MODEL,
        )
        recognition_client = EvalCostClient(
            stage="recognition",
            pricing=pricing,
            csv_path=csv_path,
            run_id=run_id,
            model=OPENAI_INGREDIENT_PHOTO_MODEL,
        )
        guard = (
            guard_factory()
            if guard_factory
            else OpenAIImageGuard(openai_client=guard_client)
        )
        recognizer = (
            recognizer_factory(dim)
            if recognizer_factory is not None
            else OpenAIIngredientPhotoRecognizer(
                max_dim=dim,
                prompt=prompt_text,
                reasoning_effort=reasoning_effort,
                enhance_contrast=enhance_contrast,
                openai_client=recognition_client,
            )
        )
        try:
            for repeat in range(1, repeats + 1):
                for image in selected:
                    done_jobs += 1
                    out_file = out_dir / _output_filename(dim, repeat, image.file)
                    if resume and _is_completed_run(out_file):
                        print(
                            f"[{done_jobs}/{total_jobs}] SKIP dim={dim} r={repeat} {image.file} (resume)"
                        )
                        continue

                    image_bytes = (images_dir / image.file).read_bytes()
                    error_msg: str | None = None
                    deduped_items: list[PredictedItem] = []
                    raw_item_count = 0
                    has_opaque = False
                    metadata: RecognitionMetadata | None = None

                    job = {"file": image.file, "max_dim": dim, "repeat": repeat}
                    for client in (guard_client, recognition_client):
                        client.job = job
                        client.records.clear()
                    verdict = None
                    try:
                        deadline = time.monotonic() + INGREDIENT_PHOTO_DEADLINE_SECONDS
                        verdict = await guard.classify(
                            image_bytes,
                            strict=True,
                            deadline=min(
                                deadline,
                                time.monotonic() + OPENAI_GUARD_TIMEOUT_SECONDS,
                            ),
                        )
                        if not verdict.is_accepted_by(INGREDIENTS_PHOTO_ACCEPTED):
                            raise ImageNotSupportedError(
                                verdict.reason or "Image is not an ingredients photo."
                            )
                        photo, metadata = await recognizer.recognize_with_metadata(
                            image_bytes,
                            deadline=deadline,
                            min_retry_headroom=15.0,
                            request_id=f"eval-dim{dim}-r{repeat}-{image.file}",
                        )
                        raw_item_count = len(photo.items)
                        has_opaque = photo.has_opaque_containers
                        enriched: list[PredictedItem] = []
                        for item in photo.items:
                            matched = catalog_parser.resolve_master_ingredient(
                                item.name
                            )
                            if matched is not None:
                                name = str(matched.get("name") or item.name)
                                code = normalize_catalog_code(matched.get("code"))
                            else:
                                name = item.name.strip()
                                code = None
                            enriched.append(
                                PredictedItem(
                                    name=name,
                                    raw_name=item.name,
                                    code=code,
                                    quantity=item.quantity,
                                    unit=item.unit.value
                                    if item.unit is not None
                                    else None,
                                    confidence=item.confidence.value,
                                    note=item.note,
                                )
                            )
                        deduped_items = dedup_predictions(enriched)
                    except (ExtractionError, OSError, ValueError) as exc:
                        error_msg = f"{type(exc).__name__}: {exc}"

                    calls = guard_client.records + recognition_client.records
                    known_cost = sum(call["cost_usd"] or 0 for call in calls)
                    cost_complete = bool(calls) and all(
                        call["cost_usd"] is not None
                        and call["usage_status"] == "reported"
                        for call in calls
                    )
                    total_cost_usd += known_cost
                    record = {
                        "run_id": run_id,
                        "guard": asdict(verdict) if verdict is not None else None,
                        "api_calls": calls,
                        "known_cost_usd": known_cost,
                        "known_cost_vnd": sum(call["cost_vnd"] or 0 for call in calls)
                        if calls and all(call["cost_vnd"] is not None for call in calls)
                        else None,
                        "cost_complete": cost_complete,
                        "file": image.file,
                        "scene": image.scene,
                        "split": image.split,
                        "max_dim": dim,
                        "repeat": repeat,
                        "items": [asdict(item) for item in deduped_items],
                        "raw_item_count": raw_item_count,
                        "has_opaque_containers": has_opaque,
                        "metadata": asdict(metadata) if metadata is not None else None,
                        "error": error_msg,
                    }
                    out_file.write_text(
                        json.dumps(record, ensure_ascii=False, indent=2),
                        encoding="utf-8",
                    )

                    if metadata is not None:
                        p_tok = metadata.prompt_tokens or 0
                        c_tok = metadata.completion_tokens or 0
                        cached_tok = metadata.cached_tokens or 0
                        total_prompt_tokens += p_tok
                        total_cached_tokens += cached_tok
                        total_completion_tokens += c_tok

                    cost_suffix = (
                        f" | known_cum_cost=${total_cost_usd:.8f}"
                        if pricing is not None
                        else ""
                    )
                    status_label = "ERR" if error_msg else f"OK({len(deduped_items)})"
                    print(
                        f"[{done_jobs}/{total_jobs}] {status_label} dim={dim} r={repeat} {image.file} "
                        f"| recognition_tokens={total_prompt_tokens}/{total_completion_tokens}{cost_suffix}"
                        f" | cost_complete={cost_complete}"
                    )
        finally:
            await recognizer.aclose()
            await guard.aclose()
            await recognition_client.aclose()
            await guard_client.aclose()


def _percentile(values: Sequence[float], pct: float) -> float | None:
    if not values:
        return None
    ordered = sorted(values)
    if len(ordered) == 1:
        return ordered[0]
    rank = (len(ordered) - 1) * (pct / 100.0)
    low = math.floor(rank)
    high = math.ceil(rank)
    if low == high:
        return ordered[low]
    return ordered[low] + (ordered[high] - ordered[low]) * (rank - low)


def _load_predicted_items(raw_items: object) -> list[PredictedItem]:
    if not isinstance(raw_items, list):
        return []
    result: list[PredictedItem] = []
    for raw in raw_items:
        if not isinstance(raw, dict):
            continue
        name = str(raw.get("name") or "").strip()
        if not name:
            continue
        raw_name = str(raw.get("raw_name") or name).strip()
        code = normalize_catalog_code(raw.get("code"))
        qty_raw = raw.get("quantity")
        quantity = (
            float(qty_raw)
            if isinstance(qty_raw, (int, float)) and not isinstance(qty_raw, bool)
            else None
        )
        unit_raw = raw.get("unit")
        unit = str(unit_raw) if isinstance(unit_raw, str) else None
        confidence = str(raw.get("confidence") or "LOW")
        note_raw = raw.get("note")
        note = str(note_raw) if isinstance(note_raw, str) else None
        result.append(
            PredictedItem(
                name=name,
                raw_name=raw_name,
                code=code,
                quantity=quantity,
                unit=unit,
                confidence=confidence,
                note=note,
            )
        )
    return result


def grade_eval(
    answers_path: Path,
    out_dir: Path,
    pricing: PricingConfig | None = None,
    *,
    usd_vnd: float | None = None,
) -> GradeReport:
    """Grade all run JSON files in out_dir against answers.yaml."""
    dataset = load_answers(answers_path)
    answers_by_file = {img.file: img for img in dataset.images}

    runs_by_dim: dict[int, list[dict[str, object]]] = {}
    for path in sorted(out_dir.glob("*.json")):
        payload: object = json.loads(path.read_text(encoding="utf-8"))
        if not isinstance(payload, dict):
            continue
        raw_dim = payload.get("max_dim")
        if not isinstance(raw_dim, int) or isinstance(raw_dim, bool):
            continue
        runs_by_dim.setdefault(raw_dim, []).append(payload)

    by_dim: dict[int, DimMetrics] = {}
    for dim in sorted(runs_by_dim):
        runs = runs_by_dim[dim]
        total_runs = len(runs)
        successful_runs = 0
        error_runs = 0
        total_tp = 0
        total_visible = 0
        total_fp = 0
        catalog_matched = 0
        catalog_denom = 0

        latencies_s: list[float] = []
        costs_vnd: list[float] = []
        costs_usd: list[float] = []
        prompt_tokens_list: list[int] = []
        cached_tokens_list: list[int] = []
        completion_tokens_list: list[int] = []
        reasoning_tokens_list: list[int] = []

        scene_tp: dict[str, int] = {key: 0 for key, _ in SCENE_LABELS}
        scene_visible: dict[str, int] = {key: 0 for key, _ in SCENE_LABELS}
        scene_fp: dict[str, int] = {key: 0 for key, _ in SCENE_LABELS}
        scene_runs: dict[str, int] = {key: 0 for key, _ in SCENE_LABELS}

        hallucination_counter: Counter[str] = Counter()
        missed_counter: Counter[str] = Counter()
        catalog_mismatch_counter: Counter[str] = Counter()

        for run in runs:
            file_name = str(run.get("file") or "")
            answer = answers_by_file.get(file_name)
            if answer is None:
                continue
            calls = run.get("api_calls")
            if isinstance(calls, list) and run.get("cost_complete") is True:
                usd_costs = [
                    call.get("cost_usd") for call in calls if isinstance(call, dict)
                ]
                if len(usd_costs) == len(calls) and all(
                    isinstance(cost, (int, float)) for cost in usd_costs
                ):
                    costs_usd.append(
                        sum(
                            float(cost)
                            for cost in usd_costs
                            if isinstance(cost, (int, float))
                        )
                    )
            stored_cost = run.get("known_cost_vnd")
            if (
                isinstance(calls, list)
                and run.get("cost_complete") is True
                and isinstance(stored_cost, (int, float))
            ):
                costs_vnd.append(float(stored_cost))
            if run.get("error") is not None:
                error_runs += 1
                continue

            successful_runs += 1
            preds = dedup_predictions(_load_predicted_items(run.get("items")))
            match = match_image_predictions(preds, answer)

            tp_count = len(match.true_positives)
            vis_count = len(answer.visible)
            fp_count = len(match.false_positives)

            total_tp += tp_count
            total_visible += vis_count
            total_fp += fp_count

            scene_tp[answer.scene] += tp_count
            scene_visible[answer.scene] += vis_count
            scene_fp[answer.scene] += fp_count
            scene_runs[answer.scene] += 1

            for pred, ans in match.true_positives:
                if ans.code:
                    catalog_denom += 1
                    if pred.code == ans.code:
                        catalog_matched += 1
                    else:
                        catalog_mismatch_counter[
                            f"{ans.name} ({ans.code}) → {pred.name} ({pred.code or 'none'})"
                        ] += 1

            for fp_item in match.false_positives:
                hallucination_counter[fp_item.name] += 1
            for missed in match.missed_visible:
                missed_counter[missed.name] += 1

            meta = run.get("metadata")
            if isinstance(meta, dict):
                lat_raw = meta.get("latency_ms")
                if isinstance(lat_raw, (int, float)) and not isinstance(lat_raw, bool):
                    latencies_s.append(float(lat_raw) / 1000.0)
                p_raw = meta.get("prompt_tokens")
                c_raw = meta.get("completion_tokens")
                cached_raw = meta.get("cached_tokens")
                reas_raw = meta.get("reasoning_tokens")
                if (
                    isinstance(p_raw, int)
                    and not isinstance(p_raw, bool)
                    and isinstance(c_raw, int)
                    and not isinstance(c_raw, bool)
                ):
                    cached_val = (
                        cached_raw
                        if isinstance(cached_raw, int)
                        and not isinstance(cached_raw, bool)
                        else 0
                    )
                    prompt_tokens_list.append(p_raw)
                    cached_tokens_list.append(cached_val)
                    completion_tokens_list.append(c_raw)
                    if not isinstance(calls, list):
                        model_pricing = pricing or pricing_for_model(
                            str(meta.get("model")), usd_vnd
                        )
                        costs_usd.append(
                            model_pricing.cost_usd(p_raw, c_raw, cached_val)
                        )
                        vnd_cost = model_pricing.cost_vnd(p_raw, c_raw, cached_val)
                        if vnd_cost is not None:
                            costs_vnd.append(vnd_cost)
                if isinstance(reas_raw, int) and not isinstance(reas_raw, bool):
                    reasoning_tokens_list.append(reas_raw)

        by_scene: dict[str, SceneMetrics] = {}
        for scene_key, _ in SCENE_LABELS:
            s_runs = scene_runs[scene_key]
            s_vis = scene_visible[scene_key]
            by_scene[scene_key] = SceneMetrics(
                recall=(scene_tp[scene_key] / s_vis) if s_vis > 0 else None,
                hallucinations_per_image=(
                    (scene_fp[scene_key] / s_runs) if s_runs > 0 else None
                ),
                successful_runs=s_runs,
            )

        by_dim[dim] = DimMetrics(
            max_dim=dim,
            total_runs=total_runs,
            successful_runs=successful_runs,
            error_runs=error_runs,
            recall=(total_tp / total_visible) if total_visible > 0 else None,
            hallucinations_per_image=(
                (total_fp / successful_runs) if successful_runs > 0 else None
            ),
            catalog_match=(
                (catalog_matched / catalog_denom) if catalog_denom > 0 else None
            ),
            latency_p50_s=statistics.median(latencies_s) if latencies_s else None,
            latency_p90_s=_percentile(latencies_s, 90.0),
            avg_cost_vnd=statistics.fmean(costs_vnd) if costs_vnd else None,
            avg_cost_usd=statistics.fmean(costs_usd) if costs_usd else None,
            incomplete_cost_runs=sum(
                run.get("cost_complete") is not True for run in runs
            ),
            avg_prompt_tokens=(
                statistics.fmean(prompt_tokens_list) if prompt_tokens_list else None
            ),
            avg_cached_tokens=(
                statistics.fmean(cached_tokens_list) if cached_tokens_list else None
            ),
            avg_completion_tokens=(
                statistics.fmean(completion_tokens_list)
                if completion_tokens_list
                else None
            ),
            avg_reasoning_tokens=(
                statistics.fmean(reasoning_tokens_list)
                if reasoning_tokens_list
                else None
            ),
            by_scene=by_scene,
            top_hallucinations=tuple(hallucination_counter.most_common(5)),
            top_missed=tuple(missed_counter.most_common(5)),
            top_catalog_mismatches=tuple(catalog_mismatch_counter.most_common(5)),
        )

    return GradeReport(dims=tuple(sorted(by_dim)), by_dim=by_dim)


def _fmt_pct(value: float | None) -> str:
    return f"{value * 100:.1f}%" if value is not None else "—"


def _fmt_float(value: float | None, suffix: str = "") -> str:
    return f"{value:.2f}{suffix}" if value is not None else "—"


def _fmt_cost(value: float | None) -> str:
    return f"{value:,.0f} đ" if value is not None else "—"


def _fmt_tokens(metrics: DimMetrics) -> str:
    if metrics.avg_prompt_tokens is None or metrics.avg_completion_tokens is None:
        return "—"
    in_str = f"{metrics.avg_prompt_tokens:.0f}"
    if metrics.avg_cached_tokens and metrics.avg_cached_tokens > 0:
        in_str += f" (cached {metrics.avg_cached_tokens:.0f})"
    out_str = f"{metrics.avg_completion_tokens:.0f}"
    if metrics.avg_reasoning_tokens and metrics.avg_reasoning_tokens > 0:
        out_str += f" (reasoning {metrics.avg_reasoning_tokens:.0f})"
    return f"{in_str} / {out_str}"


def render_markdown_report(report: GradeReport) -> str:
    """Render Markdown tables matching docs/eval/ingredient-photo-resolution.md."""
    dims = report.dims
    headers = [f"{d}px" for d in dims]
    sep = [" :-- "] * len(dims)

    lines: list[str] = []
    lines.append("### 5.1. Toàn bộ")
    lines.append("")
    lines.append(f"| Chỉ số | Mục tiêu | {' | '.join(headers)} |")
    lines.append(f"| :-- | :-- | {'|'.join(sep)} |")

    def row(label: str, target: str, fn: Callable[[DimMetrics], str]) -> str:
        vals = " | ".join(fn(report.by_dim[d]) for d in dims)
        return f"| {label} | {target} | {vals} |"

    lines.append(row("Nhận ra món nhìn rõ", "≥ 80%", lambda m: _fmt_pct(m.recall)))
    lines.append(
        row(
            "Món bịa (trung bình mỗi ảnh)",
            "≤ 0,5",
            lambda m: _fmt_float(m.hallucinations_per_image),
        )
    )
    lines.append(row("Khớp catalog", "≥ 85%", lambda m: _fmt_pct(m.catalog_match)))
    lines.append(
        row(
            "Thời gian trung vị",
            "≤ 12 giây (Recognizer; E2E ≤ 15 giây)",
            lambda m: _fmt_float(m.latency_p50_s, " giây"),
        )
    )
    lines.append(
        row("Thời gian p90", "—", lambda m: _fmt_float(m.latency_p90_s, " giây"))
    )
    lines.append(
        row(
            "Chi phí TB/lượt USD (JSON mới: guard + nhận diện; JSON cũ: chỉ nhận diện)",
            "ghi số thật",
            lambda m: f"${m.avg_cost_usd:.8f}" if m.avg_cost_usd is not None else "—",
        )
    )
    lines.append(
        row(
            "Chi phí TB/lượt VND (nếu có tỷ giá)",
            "ghi số thật",
            lambda m: _fmt_cost(m.avg_cost_vnd),
        )
    )
    lines.append(
        row("Lượt thiếu chi phí toàn luồng", "0", lambda m: str(m.incomplete_cost_runs))
    )
    lines.append(row("Token TB nhận diện (input / output)", "—", _fmt_tokens))
    lines.append(row("Lượt lỗi", "—", lambda m: f"{m.error_runs} / {m.total_runs}"))

    lines.append("")
    lines.append("### 5.2. Nhận ra món nhìn rõ theo kiểu ảnh")
    lines.append("")
    lines.append(f"| Kiểu ảnh | {' | '.join(headers)} | Chênh lệch 1280 − 720 |")
    lines.append(f"| :-- | {'|'.join(sep)} | :-- |")
    for scene_key, scene_label in SCENE_LABELS:
        vals = " | ".join(
            _fmt_pct(report.by_dim[d].by_scene[scene_key].recall) for d in dims
        )
        diff_str = "—"
        if 720 in report.by_dim and 1280 in report.by_dim:
            r720 = report.by_dim[720].by_scene[scene_key].recall
            r1280 = report.by_dim[1280].by_scene[scene_key].recall
            if r720 is not None and r1280 is not None:
                diff_pts = (r1280 - r720) * 100.0
                diff_str = f"{diff_pts:+.1f} điểm"
        lines.append(f"| {scene_label} | {vals} | {diff_str} |")

    lines.append("")
    lines.append("### 5.3. Món bịa theo kiểu ảnh")
    lines.append("")
    lines.append(f"| Kiểu ảnh | {' | '.join(headers)} |")
    lines.append(f"| :-- | {'|'.join(sep)} |")
    for scene_key, scene_label in SCENE_LABELS:
        vals = " | ".join(
            _fmt_float(report.by_dim[d].by_scene[scene_key].hallucinations_per_image)
            for d in dims
        )
        lines.append(f"| {scene_label} | {vals} |")

    lines.append("")
    lines.append("## 6. Lỗi điển hình")
    lines.append("")
    lines.append("| Loại lỗi | Ví dụ (đáp án → model trả) | Số lần | Mức gặp |")
    lines.append("| :-- | :-- | :-- | :-- |")
    for d in dims:
        m = report.by_dim[d]
        for label, count in m.top_hallucinations:
            lines.append(f"| Bịa món | {label} | {count} | {d}px |")
        for label, count in m.top_missed:
            lines.append(f"| Bỏ sót món nhìn rõ | {label} | {count} | {d}px |")
        for label, count in m.top_catalog_mismatches:
            lines.append(f"| Khớp sai catalog | {label} | {count} | {d}px |")

    return "\n".join(lines)


def _build_arg_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)

    prefill_p = sub.add_parser(
        "prefill", help="Prefill missing catalog codes in answers.yaml."
    )
    prefill_p.add_argument("--images", type=Path, required=True)
    prefill_p.add_argument("--answers", type=Path, required=True)

    run_p = sub.add_parser("run", help="Run ingredient photo recognizer on dataset.")
    run_p.add_argument("--images", type=Path, required=True)
    run_p.add_argument("--answers", type=Path, required=True)
    run_p.add_argument("--out", type=Path, required=True)
    run_p.add_argument("--max-dim", type=int, action="append", required=True)
    run_p.add_argument("--split", choices=("dev", "test", "all"), default="dev")
    run_p.add_argument("--repeats", type=int, default=1)
    run_p.add_argument("--prompt-file", type=Path, default=None)
    run_p.add_argument("--reasoning-effort", type=str, default=None)
    run_p.add_argument(
        "--enhance-contrast",
        action=argparse.BooleanOptionalAction,
        default=False,
    )
    run_p.add_argument("--resume", action="store_true")
    run_p.add_argument("--usd-vnd", type=float, default=None)

    grade_p = sub.add_parser(
        "grade", help="Grade run outputs and print Markdown report."
    )
    grade_p.add_argument("--answers", type=Path, required=True)
    grade_p.add_argument("--out", type=Path, required=True)
    grade_p.add_argument("--usd-vnd", type=float, default=None)

    return parser


def main(argv: Sequence[str] | None = None) -> int:
    """CLI entrypoint for prefill, run, and grade."""
    args = _build_arg_parser().parse_args(argv)
    if args.command == "prefill":
        parser = build_catalog_parser()
        count = prefill_answers(args.answers, parser)
        print(f"Prefilled {count} catalog code(s) in {args.answers} (backup saved).")
        return 0

    if args.command == "run":
        if not OPENAI_API_KEY.strip():
            print("OPENAI_API_KEY is required.", file=sys.stderr)
            return 2
        try:
            pricing = pricing_for_model(OPENAI_INGREDIENT_PHOTO_MODEL, args.usd_vnd)
            guard_pricing = pricing_for_model(OPENAI_OCR_GUARD_MODEL, args.usd_vnd)
        except ValueError as exc:
            print(str(exc), file=sys.stderr)
            return 2
        asyncio.run(
            run_eval(
                images_dir=args.images,
                answers_path=args.answers,
                out_dir=args.out,
                max_dims=args.max_dim,
                split=args.split,
                repeats=args.repeats,
                prompt_file=args.prompt_file,
                reasoning_effort=args.reasoning_effort,
                enhance_contrast=args.enhance_contrast,
                resume=args.resume,
                pricing=pricing,
                guard_pricing=guard_pricing,
            )
        )
        return 0

    if args.command == "grade":
        report = grade_eval(args.answers, args.out, usd_vnd=args.usd_vnd)
        print(render_markdown_report(report))
        return 0

    return 1


if __name__ == "__main__":
    raise SystemExit(main())
