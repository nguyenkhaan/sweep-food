"""Contact fields shared by authentication and current-user requests."""

import re
from typing import Annotated

from pydantic import AfterValidator, Field

_PHONE_E164_PATTERN = re.compile(r"^\+[1-9][0-9]{7,14}$")
_EMAIL_PATTERN = re.compile(r"^[^@\s]+@[^@\s]+\.[^@\s]+$")


def is_e164_phone(value: str) -> bool:
    return _PHONE_E164_PATTERN.fullmatch(value) is not None


def _normalize_phone(value: str) -> str:
    phone = value.strip()
    if not is_e164_phone(phone):
        raise ValueError("Phone must use E.164 format")
    return phone


def _normalize_email(value: str) -> str:
    email = value.strip().lower()
    if not _EMAIL_PATTERN.fullmatch(email):
        raise ValueError("Email must be valid")
    return email


PhoneNumber = Annotated[str, AfterValidator(_normalize_phone)]
ContactEmail = Annotated[str, Field(max_length=254), AfterValidator(_normalize_email)]
