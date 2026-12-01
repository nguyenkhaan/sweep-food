"""Classify local images with the configured image guard."""

from __future__ import annotations

import argparse
import asyncio
import sys
from collections.abc import Sequence
from pathlib import Path

from AI.extraction.ocr.image_guard import GuardVerdict, OpenAIImageGuard
from src.core.setting import OPENAI_API_KEY


def collect_image_paths(inputs: Sequence[Path]) -> list[Path]:
    """Collect supported images recursively, sorted by path."""
    paths = (
        path
        for source in inputs
        for path in (source.rglob("*") if source.is_dir() else [source])
    )
    return sorted(
        path
        for path in paths
        if path.is_file() and path.suffix.lower() in {".jpg", ".jpeg", ".png", ".webp"}
    )


def format_verdict_table(rows: Sequence[tuple[str, GuardVerdict]]) -> str:
    """Render classifications as a Markdown table."""
    lines = ["| file | category | confidence | reason |", "| --- | --- | --- | --- |"]
    lines.extend(
        f"| {name} | {verdict.category.value} | {verdict.confidence:.2f} | {verdict.reason} |"
        for name, verdict in rows
    )
    return "\n".join(lines)


async def _classify(paths: Sequence[Path]) -> list[tuple[str, GuardVerdict]]:
    guard = OpenAIImageGuard()
    try:
        return [(str(path), await guard.classify(path.read_bytes())) for path in paths]
    finally:
        await guard.aclose()


def main(argv: Sequence[str] | None = None) -> int:
    """Run the guard on the supplied files and directories."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("paths", nargs="+", type=Path)
    args = parser.parse_args(argv)
    if not OPENAI_API_KEY.strip():
        print("OPENAI_API_KEY is required.", file=sys.stderr)
        return 2
    print(format_verdict_table(asyncio.run(_classify(collect_image_paths(args.paths)))))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
