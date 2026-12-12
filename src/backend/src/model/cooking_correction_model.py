"""Append-only corrections to a completed cooking session."""

from uuid import UUID

from sqlalchemy import Float, ForeignKey, String, UniqueConstraint
from sqlalchemy.dialects.postgresql import UUID as PostgreSQLUUID
from sqlalchemy.orm import Mapped, mapped_column

from src.model.base import CreatedAtUUIDModel


class CookingCorrectionModel(CreatedAtUUIDModel):
    __tablename__ = "cooking_corrections"
    __table_args__ = (UniqueConstraint("user_id", "idempotency_key"),)

    user_id: Mapped[UUID] = mapped_column(PostgreSQLUUID(as_uuid=True), ForeignKey("users.id"), nullable=False)
    cooking_session_id: Mapped[UUID] = mapped_column(PostgreSQLUUID(as_uuid=True), ForeignKey("cooking_sessions.id"), nullable=False, index=True)
    inventory_batch_id: Mapped[UUID] = mapped_column(PostgreSQLUUID(as_uuid=True), ForeignKey("inventory_batches.id"), nullable=False)
    inventory_ledger_entry_id: Mapped[UUID] = mapped_column(PostgreSQLUUID(as_uuid=True), ForeignKey("inventory_ledger_entries.id"), nullable=False, unique=True)
    expected_quantity: Mapped[float] = mapped_column(Float, nullable=False)
    corrected_quantity: Mapped[float] = mapped_column(Float, nullable=False)
    idempotency_key: Mapped[str] = mapped_column(String, nullable=False)
