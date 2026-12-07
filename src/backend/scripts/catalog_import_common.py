"""Shared file format and ingredient identity rules for catalog transforms."""

import json
import unicodedata
from collections.abc import Iterable, Mapping, Sequence
from pathlib import Path
from typing import Any

UNCLASSIFIED_CATEGORY = "Chưa phân loại"
QWEN_MATCH_METHOD = "QWEN_LLM_MATCH"
QWEN_NO_INGREDIENT = "không có nguyên liệu cụ thể"
TRUSTED_ALIAS_METHODS = frozenset({"PRESET_ALIAS_MATCH"})


def normalize_text(value: str) -> str:
    normalized = unicodedata.normalize("NFC", value).replace("\u200b", "")
    return " ".join(normalized.split())


def load_rows(
    input_path: Path, label: str, *, invalid_shape: type[Exception] = TypeError
) -> list[dict[str, Any]]:
    rows = json.loads(input_path.read_text(encoding="utf-8"))
    if not isinstance(rows, list) or not all(isinstance(row, dict) for row in rows):
        raise invalid_shape(f"Expected {label} to contain an array of objects.")
    return rows


def write_json(output_path: Path, rows: Sequence[Mapping[str, object]]) -> None:
    output_path.parent.mkdir(parents=True, exist_ok=True)
    temporary_path = output_path.with_suffix(f"{output_path.suffix}.tmp")
    temporary_path.write_text(
        json.dumps(rows, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    temporary_path.replace(output_path)


def display_name(name: str) -> str:
    return f"{name[:1].upper()}{name[1:]}"


def uniquely_named_nutrition_rows(
    nutrition_rows: Iterable[dict[str, Any]],
) -> list[tuple[dict[str, Any], str]]:
    """Assign the same category/name natural key when writing and linking masters."""
    result: list[tuple[dict[str, Any], str]] = []
    used_keys: set[tuple[str, str]] = set()
    codes: set[str] = set()
    for row in sorted(nutrition_rows, key=lambda row: str(row.get("code", ""))):
        code, raw_name, raw_category = (
            row.get("code"),
            row.get("name_vi"),
            row.get("category_vi"),
        )
        if (
            not isinstance(code, str)
            or not isinstance(raw_name, str)
            or not isinstance(raw_category, str)
        ):
            raise TypeError(
                "Nutrition rows require string code, name_vi, and category_vi."
            )
        if code in codes:
            raise ValueError(f"Duplicate nutrition food code: {code!r}")
        codes.add(code)
        name = normalize_text(raw_name)
        category = normalize_text(raw_category).casefold()
        key = (category, name.casefold())
        if key in used_keys:
            name = f"{name} ({code})"
            key = (category, name.casefold())
        if key in used_keys:
            raise ValueError(f"Cannot disambiguate nutrition food {code!r}.")
        used_keys.add(key)
        result.append((row, name))
    return result
