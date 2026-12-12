"""Startup and shutdown guarantees for the application lifespan."""

from contextlib import asynccontextmanager
from unittest.mock import AsyncMock

import pytest
from fastapi import FastAPI

from src import app as app_module


@pytest.mark.anyio
async def test_lifespan_closes_pools_when_warm_up_fails(monkeypatch) -> None:
    """A failing catalog warm-up must not leak the database or Redis pools."""
    db = AsyncMock()

    @asynccontextmanager
    async def session():
        yield object()

    db.session = session
    redis = AsyncMock()
    monkeypatch.setattr(app_module, "db_session", db)
    monkeypatch.setattr(app_module, "redis_service", redis)
    monkeypatch.setattr(
        app_module, "warm_up", AsyncMock(side_effect=RuntimeError("warm-up failed"))
    )
    monkeypatch.setattr(app_module, "close_ai_extraction_service", AsyncMock())

    with pytest.raises(RuntimeError, match="warm-up failed"):
        async with app_module.lifespan(FastAPI()):
            pass

    redis.close.assert_awaited_once()
    db.close.assert_awaited_once()
