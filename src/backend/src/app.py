"""FastAPI application factory and runtime lifespan."""

from collections.abc import AsyncGenerator
from contextlib import asynccontextmanager

from fastapi import FastAPI
from redis.exceptions import RedisError

from AI.catalog.snapshot import warm_up
from AI.extraction.service import close_ai_extraction_service
from src.core.exceptions import register_exception_handlers
from src.core.openapi import BearerOpenAPIFastAPI
from src.core.setting import DATABASE_URL, REDIS_URL, get_env_var
from src.db import db_session
from src.module.admin.admin_router import admin_router
from src.module.auth.auth_router import auth_router
from src.module.catalog.catalog_router import catalog_router
from src.module.category.category_router import category_router
from src.module.cooking.cooking_route import cooking_router
from src.module.extractions.extraction_route import extraction_router
from src.module.favorites.favorite_router import favorite_router
from src.module.freshness.freshness_router import freshness_router
from src.module.health.health_router import health_router
from src.module.ingredient.ingredient_router import ingredient_router
from src.module.inventory.inventory_router import inventory_router
from src.module.meal_plans.meal_plan_router import meal_plan_router
from src.module.notification.notification_router import notification_router
from src.module.rating.rating_router import rating_router
from src.module.recipes.recipe_router import recipe_router
from src.module.recommendations.recommendation_router import recommendation_router
from src.module.reports.report_router import report_router
from src.module.shopping_lists.shopping_router import shopping_router
from src.module.subscription.subscription_router import subscription_router
from src.module.user.user_router import user_router
from src.service.redis_service import redis_service

APP_NAME = "Sweep Food API"
APP_VERSION = "0.1.0"
API_PREFIX = "/api"


@asynccontextmanager
async def lifespan(application: FastAPI) -> AsyncGenerator[None, None]:
    """Open the database before serving requests and close it at shutdown."""
    await db_session.initialize(DATABASE_URL)
    try:
        await redis_service.initialize(REDIS_URL)
    except (RedisError, ValueError):
        await db_session.close()
        raise

    application.state.db_session = db_session
    print("Database connected")
    application.state.redis_service = redis_service
    print("Redis connected")

    try:
        async with db_session.session() as warm_session:
            await warm_up(warm_session)
        yield
    finally:
        await close_ai_extraction_service()
        await redis_service.close()
        print("Redis closed")
        await db_session.close()
        print("Database closed")


def create_app() -> FastAPI:
    """Create the configured Sweep Food API application."""
    application = BearerOpenAPIFastAPI(
        title=APP_NAME,
        version=APP_VERSION,
        description="Sweep Food backend API.",
        lifespan=lifespan,
    )
    application.state.environment = get_env_var("ENV", "dev")
    register_exception_handlers(application)
    application.include_router(health_router, prefix=API_PREFIX)
    application.include_router(admin_router, prefix=API_PREFIX)
    application.include_router(auth_router, prefix=API_PREFIX)
    application.include_router(catalog_router, prefix=API_PREFIX)
    application.include_router(category_router, prefix=API_PREFIX)
    application.include_router(ingredient_router, prefix=API_PREFIX)
    application.include_router(recipe_router, prefix=API_PREFIX)
    application.include_router(favorite_router, prefix=API_PREFIX)
    application.include_router(recommendation_router, prefix=API_PREFIX)
    application.include_router(report_router, prefix=API_PREFIX)
    application.include_router(meal_plan_router, prefix=API_PREFIX)
    application.include_router(shopping_router, prefix=API_PREFIX)
    application.include_router(subscription_router, prefix=API_PREFIX)
    application.include_router(cooking_router, prefix=API_PREFIX)
    application.include_router(inventory_router, prefix=API_PREFIX)
    application.include_router(freshness_router, prefix=API_PREFIX)
    application.include_router(extraction_router, prefix=API_PREFIX)
    application.include_router(user_router, prefix=API_PREFIX)
    application.include_router(notification_router, prefix=API_PREFIX)
    application.include_router(rating_router, prefix=API_PREFIX)
    return application


app = create_app()
