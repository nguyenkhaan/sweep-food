"""Process-wide RecommendationEngine reuse keyed by catalog revision.

Building an engine loads the LightGBM booster from disk and indexes the
catalog, so every caller shares one engine per snapshot revision.
"""

from __future__ import annotations

import threading
from pathlib import Path

from AI.catalog.snapshot import CatalogSnapshot
from AI.recommendation.engine import RecommendationEngine

_ENGINE: RecommendationEngine | None = None
_ENGINE_LOCK = threading.Lock()


def engine_for_snapshot(
    snapshot: CatalogSnapshot,
    model_path: str | Path | None = None,
) -> RecommendationEngine:
    """Return the cached engine for ``snapshot``, building it once per revision.

    Blocking (the build is CPU and disk bound): async callers run it in a
    threadpool. The lock makes concurrent first callers share one build.
    """
    global _ENGINE
    with _ENGINE_LOCK:
        if _ENGINE is None or _ENGINE.snapshot.revision != snapshot.revision:
            _ENGINE = RecommendationEngine(snapshot, model_path=model_path)
        return _ENGINE


def reset_engine_cache() -> None:
    """Drop the cached engine (tests and catalog reloads)."""
    global _ENGINE
    with _ENGINE_LOCK:
        _ENGINE = None
