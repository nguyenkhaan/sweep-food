"""Process-wide RecommendationEngine reuse keyed by catalog revision."""

import threading
from collections.abc import Iterator
from types import SimpleNamespace

import pytest

from AI.recommendation import engine_cache
from AI.recommendation.engine_cache import engine_for_snapshot, reset_engine_cache


class _CountingEngine:
    builds = 0

    def __init__(self, snapshot: object, model_path: object = None) -> None:
        type(self).builds += 1
        self.snapshot = snapshot
        self.model_path = model_path


@pytest.fixture(autouse=True)
def counting_engine(monkeypatch: pytest.MonkeyPatch) -> Iterator[None]:
    reset_engine_cache()
    _CountingEngine.builds = 0
    monkeypatch.setattr(engine_cache, "RecommendationEngine", _CountingEngine)
    yield
    reset_engine_cache()


def test_engine_for_snapshot_reuses_engine_for_same_revision() -> None:
    first = engine_for_snapshot(SimpleNamespace(revision="r1"), "model.txt")
    second = engine_for_snapshot(SimpleNamespace(revision="r1"), "model.txt")
    assert first is second
    assert _CountingEngine.builds == 1


def test_engine_for_snapshot_rebuilds_on_new_revision() -> None:
    first = engine_for_snapshot(SimpleNamespace(revision="r1"))
    second = engine_for_snapshot(SimpleNamespace(revision="r2"))
    assert first is not second
    assert _CountingEngine.builds == 2


def test_concurrent_callers_build_one_engine() -> None:
    snapshot = SimpleNamespace(revision="r1")
    results: list[object] = []
    threads = [
        threading.Thread(target=lambda: results.append(engine_for_snapshot(snapshot)))
        for _ in range(8)
    ]
    for thread in threads:
        thread.start()
    for thread in threads:
        thread.join()
    assert _CountingEngine.builds == 1
    assert all(result is results[0] for result in results)


@pytest.mark.anyio
async def test_recommendation_dependency_uses_shared_engine(monkeypatch) -> None:
    """The recommendation route reuses the engine across requests."""
    from src.module.recommendations import recommendation_dependency

    snapshot = SimpleNamespace(revision="r1")

    async def cached_snapshot(_session):
        return snapshot

    monkeypatch.setattr(recommendation_dependency, "get_catalog_snapshot", cached_snapshot)
    first = await recommendation_dependency.get_recommendation_engine(object())
    second = await recommendation_dependency.get_recommendation_engine(object())
    assert first is second
    assert _CountingEngine.builds == 1
