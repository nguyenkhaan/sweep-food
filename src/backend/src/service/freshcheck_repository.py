"""PostgreSQL-backed loading and version-aware caching for FreshCheck KBs."""

from __future__ import annotations

from datetime import datetime
from uuid import UUID

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from src.model.enum_model import FreshCheckKBVersionStatus, StorageMode
from src.model.freshcheck_mapping_model import MasterIngredientFreshCheckMappingModel
from src.model.freshcheck_model import (
    FreshCheckArchetypeModel,
    FreshCheckIngredientModel,
    FreshCheckKBVersionModel,
)
from src.service.freshcheck_engine import (
    FreshCheckArchetype,
    FreshCheckIngredient,
    FreshCheckKnowledgeBase,
    unchecked_expiry,
)


async def default_batch_expiry(
    session: AsyncSession, ingredient_id: UUID | None, storage_mode: StorageMode, entered_at: datetime,
) -> datetime:
    """Resolve the selected compartment against the active, reviewed food mapping."""
    if ingredient_id is not None:
        result = await session.execute(
            select(FreshCheckIngredientModel.base_shelf_life_hours, FreshCheckArchetypeModel.preservation_protocols)
            .select_from(MasterIngredientFreshCheckMappingModel)
            .join(FreshCheckIngredientModel)
            .join_from(FreshCheckIngredientModel, FreshCheckArchetypeModel)
            .join_from(FreshCheckIngredientModel, FreshCheckKBVersionModel)
            .where(
                MasterIngredientFreshCheckMappingModel.master_ingredient_id == ingredient_id,
                FreshCheckKBVersionModel.status == FreshCheckKBVersionStatus.ACTIVE,
            )
        )
        row = result.one_or_none()
        if row is not None:
            return unchecked_expiry(row[0], row[1], storage_mode, entered_at)
    return unchecked_expiry({}, {}, storage_mode, entered_at)


class FreshCheckKBUnavailableError(RuntimeError):
    """Raised when FreshCheck is called before a KB release is activated."""


class FreshCheckKnowledgeBaseCache:
    """Keep immutable KB snapshots separate by their release version."""

    def __init__(self) -> None:
        self._snapshots: dict[str, FreshCheckKnowledgeBase] = {}

    def get(self, kb_version: str) -> FreshCheckKnowledgeBase | None:
        """Return a cached immutable snapshot for one known version."""
        return self._snapshots.get(kb_version)

    def store(self, snapshot: FreshCheckKnowledgeBase) -> FreshCheckKnowledgeBase:
        """Cache a snapshot, keeping only the latest release.

        An already-cached instance of the same version is preserved; storing a
        new version drops superseded releases so the cache cannot grow.
        """
        cached = self._snapshots.get(snapshot.kb_version)
        if cached is not None:
            return cached
        self._snapshots = {snapshot.kb_version: snapshot}
        return snapshot


class FreshCheckKnowledgeBaseRepository:
    """Load the currently active FreshCheck KB without filesystem dependencies."""

    def __init__(
        self,
        session: AsyncSession,
        cache: FreshCheckKnowledgeBaseCache,
    ) -> None:
        self._session = session
        self._cache = cache

    async def get_active(self) -> FreshCheckKnowledgeBase:
        """Return the current active release, refreshing cache selection by version."""
        active_version = await self._session.scalar(
            select(FreshCheckKBVersionModel).where(
                FreshCheckKBVersionModel.status == FreshCheckKBVersionStatus.ACTIVE
            )
        )
        if active_version is None:
            raise FreshCheckKBUnavailableError("No FreshCheck KB version is active.")
        cached_snapshot = self._cache.get(active_version.kb_version)
        if cached_snapshot is not None:
            return cached_snapshot
        return self._cache.store(await self._load_version(active_version.kb_version))

    async def _load_version(self, kb_version: str) -> FreshCheckKnowledgeBase:
        archetype_rows = (
            await self._session.scalars(
                select(FreshCheckArchetypeModel).where(
                    FreshCheckArchetypeModel.kb_version == kb_version
                )
            )
        ).all()
        ingredient_rows = (
            await self._session.scalars(
                select(FreshCheckIngredientModel).where(
                    FreshCheckIngredientModel.kb_version == kb_version
                )
            )
        ).all()
        archetypes = {
            row.archetype_id: FreshCheckArchetype(
                archetype_id=row.archetype_id,
                sensory_tiers=row.sensory_tiers,
                inspection_rubric=tuple(row.inspection_rubric),
                preservation_protocols=row.preservation_protocols,
            )
            for row in archetype_rows
        }
        ingredients = {
            row.freshcheck_ingredient_id: FreshCheckIngredient(
                freshcheck_ingredient_id=row.freshcheck_ingredient_id,
                archetype_id=row.archetype_id,
                base_shelf_life_hours=row.base_shelf_life_hours,
            )
            for row in ingredient_rows
        }
        return FreshCheckKnowledgeBase(kb_version, archetypes, ingredients)
