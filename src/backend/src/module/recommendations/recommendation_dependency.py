"""Dependencies for recommendation routes."""

from typing import Annotated

from fastapi import Depends
from sqlalchemy.ext.asyncio import AsyncSession
from starlette.concurrency import run_in_threadpool

from AI.catalog.snapshot import get_catalog_snapshot
from AI.recommendation.engine import RecommendationEngine
from AI.recommendation.engine_cache import engine_for_snapshot
from src.core.setting import AI_MODEL_PATH
from src.db import get_db_session
from src.module.recommendations.recommendation_ai_service import (
    RecommendationAIService,
)


async def get_recommendation_engine(
    db_session: Annotated[AsyncSession, Depends(get_db_session)],
) -> RecommendationEngine:
    """Provide the shared engine for the current cached catalog snapshot."""
    snapshot = await get_catalog_snapshot(db_session)
    return await run_in_threadpool(engine_for_snapshot, snapshot, AI_MODEL_PATH)


async def get_recommendation_service(
    db_session: Annotated[AsyncSession, Depends(get_db_session)],
    engine: Annotated[RecommendationEngine, Depends(get_recommendation_engine)],
) -> RecommendationAIService:
    """Build the request-scoped recommendation service."""
    return RecommendationAIService(db_session, engine)
