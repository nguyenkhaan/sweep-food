"""Request and response DTOs for current-user APIs."""

from datetime import datetime
from uuid import UUID

from pydantic import BaseModel, Field, field_validator

from src.helper.contact import ContactEmail, PhoneNumber
from src.module.user.nutrition_profile import validate_preferences_patch

SAFETY_PREFERENCE_KEYS = frozenset(
    {
        "diet",
        "dietary_preference",
        "health_conditions",
        "allergies",
        "disliked_ingredients",
    }
)


class CurrentUserDTO(BaseModel):
    """Minimal identity data required by the frontend after authentication."""

    user_id: UUID
    roles: list[str]


class UserProfileDTO(BaseModel):
    """Profile fields owned by the authenticated user."""

    user_id: UUID
    name: str | None
    phone: str
    phone_verified_at: datetime | None
    email: str | None
    email_verified_at: datetime | None
    preferences: dict[str, object]


class UpdateUserProfileRequestDTO(BaseModel):
    """Mutable user profile fields."""

    name: str | None = Field(default=None, max_length=100)
    preferences: dict[str, object] | None = None

    @field_validator("name")
    @classmethod
    def normalize_name(cls, value: str | None) -> str | None:
        """Trim a supplied display name while allowing it to be cleared."""
        return value.strip() if value is not None else None

    @field_validator("preferences")
    @classmethod
    def normalize_preferences(
        cls,
        value: dict[str, object] | None,
    ) -> dict[str, object] | None:
        """Validate and normalize nutrition profile fields inside preferences."""
        if value is None:
            return None
        normalized = validate_preferences_patch(value)
        if SAFETY_PREFERENCE_KEYS.intersection(normalized):
            raise ValueError("Safety preferences require a conditional profile update")
        return normalized


class ConditionalUserProfileRequestDTO(BaseModel):
    """Compare the editor's raw snapshot before applying a preference patch."""

    expected_user_id: UUID
    expected_preferences: dict[str, object]
    preferences: dict[str, object] = Field(min_length=1)

    @field_validator("preferences")
    @classmethod
    def normalize_preferences(cls, value: dict[str, object]) -> dict[str, object]:
        return validate_preferences_patch(value)


class EmailRequestDTO(BaseModel):
    """New email destination that must be verified before use."""

    email: ContactEmail


class PhoneRequestDTO(BaseModel):
    """New E.164 phone destination that must be verified before use."""

    phone: PhoneNumber


class EmailVerificationRequestDTO(BaseModel):
    """OTP submitted for the email destination stored by the prior request."""

    otp: str = Field(pattern=r"^[0-9]{6}$")


class PhoneVerificationRequestDTO(BaseModel):
    """OTP submitted for the phone destination stored by the prior request."""

    otp: str = Field(pattern=r"^[0-9]{6}$")


class UserOTPIssueResponseDTO(BaseModel):
    """Generated current-user OTP returned by the local MVP contract."""

    otp: str = Field(pattern=r"^[0-9]{6}$")
    expires_in_seconds: int
