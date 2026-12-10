"""Tests for environment-backed application settings."""

import importlib

import dotenv
import pytest

from src.core import setting as setting_module
from src.core.setting import (
    get_bool_env,
    get_http_base_url_env,
    get_positive_int_env,
    get_reasoning_effort_env,
)


@pytest.mark.parametrize("value,expected", [("true", True), ("FALSE", False)])
def test_boolean_setting_accepts_explicit_values(
    monkeypatch: pytest.MonkeyPatch, value: str, expected: bool
) -> None:
    monkeypatch.setenv("TEST_BOOL", value)

    assert get_bool_env("TEST_BOOL", False) is expected


def test_boolean_setting_rejects_ambiguous_values(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    monkeypatch.setenv("TEST_BOOL", "maybe")

    with pytest.raises(ValueError, match="TEST_BOOL must be true or false"):
        get_bool_env("TEST_BOOL", False)


def test_http_base_url_uses_normalized_default(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """Use the local AI URL by default and remove its trailing slash."""
    monkeypatch.delenv("TEST_AI_BASE_URL", raising=False)

    value = get_http_base_url_env(
        "TEST_AI_BASE_URL",
        "http://127.0.0.1:8001/",
    )

    assert value == "http://127.0.0.1:8001"


def test_http_base_url_uses_normalized_environment_override(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """Prefer an explicitly configured HTTP(S) AI service URL."""
    monkeypatch.setenv("TEST_AI_BASE_URL", " https://ai.internal/v1/ ")

    value = get_http_base_url_env(
        "TEST_AI_BASE_URL",
        "http://127.0.0.1:8001",
    )

    assert value == "https://ai.internal/v1"


@pytest.mark.parametrize(
    "value",
    ["", "localhost:8001", "ftp://ai.internal", "http://", "http://ai/?key=x"],
)
def test_http_base_url_rejects_invalid_values(
    monkeypatch: pytest.MonkeyPatch,
    value: str,
) -> None:
    """Fail during settings import when the AI base URL is malformed."""
    monkeypatch.setenv("TEST_AI_BASE_URL", value)

    with pytest.raises(ValueError, match=r"must be an HTTP\(S\) base URL"):
        get_http_base_url_env("TEST_AI_BASE_URL", "http://127.0.0.1:8001")


def test_positive_timeout_uses_default(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """Use the operation-specific timeout default when no override exists."""
    monkeypatch.delenv("TEST_AI_TIMEOUT_SECONDS", raising=False)

    assert get_positive_int_env("TEST_AI_TIMEOUT_SECONDS", 3) == 3


def test_positive_timeout_uses_environment_override(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """Read a positive timeout override as an integer number of seconds."""
    monkeypatch.setenv("TEST_AI_TIMEOUT_SECONDS", "17")

    assert get_positive_int_env("TEST_AI_TIMEOUT_SECONDS", 3) == 17


@pytest.mark.parametrize("value", ["0", "-1", "1.5", "invalid"])
def test_positive_timeout_rejects_invalid_values(
    monkeypatch: pytest.MonkeyPatch,
    value: str,
) -> None:
    """Reject non-positive and non-integer timeout settings."""
    monkeypatch.setenv("TEST_AI_TIMEOUT_SECONDS", value)

    with pytest.raises(
        ValueError, match="Environment variable TEST_AI_TIMEOUT_SECONDS"
    ):
        get_positive_int_env("TEST_AI_TIMEOUT_SECONDS", 3)


@pytest.mark.parametrize(
    ("raw", "expected"),
    [
        ("", ""),
        ("minimal", "minimal"),
        ("LOW", "low"),
        (" medium ", "medium"),
        ("high", "high"),
    ],
)
def test_reasoning_effort_env_accepts_valid_values(
    monkeypatch: pytest.MonkeyPatch, raw: str, expected: str
) -> None:
    monkeypatch.setenv("TEST_REASONING_EFFORT", raw)

    assert get_reasoning_effort_env("TEST_REASONING_EFFORT", "medium") == expected


def test_reasoning_effort_env_rejects_invalid_value(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    monkeypatch.setenv("TEST_REASONING_EFFORT", "ultra")

    with pytest.raises(ValueError, match="TEST_REASONING_EFFORT"):
        get_reasoning_effort_env("TEST_REASONING_EFFORT", "medium")


def test_photo_and_openai_default_settings_do_not_depend_on_dotenv(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    required_defaults = {
        "DATABASE_URL": "postgresql+asyncpg://u:p@localhost:5432/db",
        "REDIS_URL": "redis://localhost:6379/0",
        "JWT_ACCESS_SECRET": "a" * 32,
        "JWT_REFRESH_SECRET": "b" * 32,
        "WIREMOCK_URL": "http://localhost:8080",
        "EMAIL_SMTP_HOST": "localhost",
        "EMAIL_FROM": "noreply@example.test",
    }
    for key, val in required_defaults.items():
        monkeypatch.setenv(key, val)

    for key in (
        "OPENAI_TIMEOUT_SECONDS",
        "OPENAI_GUARD_TIMEOUT_SECONDS",
        "INGREDIENT_PHOTO_DEADLINE_SECONDS",
        "OPENAI_OCR_REASONING_EFFORT",
        "OPENAI_INGREDIENT_PHOTO_REASONING_EFFORT",
        "INGREDIENT_PHOTO_MAX_COMPLETION_TOKENS",
        "INGREDIENT_PHOTO_MAX_DIM",
    ):
        monkeypatch.delenv(key, raising=False)

    monkeypatch.setattr(dotenv, "load_dotenv", lambda *args, **kwargs: False)
    try:
        reloaded = importlib.reload(setting_module)
        assert reloaded.OPENAI_TIMEOUT_SECONDS == 45
        assert reloaded.OPENAI_GUARD_TIMEOUT_SECONDS == 12
        assert reloaded.INGREDIENT_PHOTO_DEADLINE_SECONDS == 60
        assert reloaded.OPENAI_INGREDIENT_PHOTO_REASONING_EFFORT == "low"
        assert reloaded.INGREDIENT_PHOTO_MAX_COMPLETION_TOKENS == 4096
        assert reloaded.INGREDIENT_PHOTO_MAX_DIM == 720

        monkeypatch.setenv("OPENAI_OCR_REASONING_EFFORT", "high")
        reloaded = importlib.reload(setting_module)
        assert reloaded.OPENAI_INGREDIENT_PHOTO_REASONING_EFFORT == "low"

        monkeypatch.setenv("OPENAI_INGREDIENT_PHOTO_REASONING_EFFORT", "medium")
        reloaded = importlib.reload(setting_module)
        assert reloaded.OPENAI_INGREDIENT_PHOTO_REASONING_EFFORT == "medium"
    finally:
        monkeypatch.undo()
        importlib.reload(setting_module)
