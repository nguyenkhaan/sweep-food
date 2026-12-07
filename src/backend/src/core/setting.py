"""Environment-backed backend configuration."""

import os
from typing import Final
from urllib.parse import urlsplit

from dotenv import load_dotenv

load_dotenv()


class _NoArg:
    pass


NO_ARG: Final = _NoArg()


def get_env_var(key: str, default: str | _NoArg = NO_ARG) -> str:
    """Return an environment value or raise when a required value is absent."""
    value = os.getenv(key)
    if value is not None:
        return value
    if isinstance(default, _NoArg):
        raise KeyError(f"Environment variable {key} is missing")
    return default


def get_positive_int_env(key: str, default: int) -> int:
    """Return a positive integer environment value or its positive default."""
    raw_value = get_env_var(key, str(default))
    try:
        value = int(raw_value)
    except ValueError as error:
        raise ValueError(f"Environment variable {key} must be an integer") from error
    if value <= 0:
        raise ValueError(f"Environment variable {key} must be greater than zero")
    return value


def get_bool_env(key: str, default: bool) -> bool:
    """Return an explicitly configured boolean environment value."""
    value = get_env_var(key, str(default)).strip().lower()
    if value not in {"true", "false"}:
        raise ValueError(f"Environment variable {key} must be true or false")
    return value == "true"


def get_http_base_url_env(key: str, default: str) -> str:
    """Return a normalized absolute HTTP(S) base URL from the environment."""
    value = get_env_var(key, default).strip().rstrip("/")
    parsed = urlsplit(value)
    if (
        parsed.scheme not in {"http", "https"}
        or not parsed.netloc
        or parsed.query
        or parsed.fragment
    ):
        raise ValueError(f"Environment variable {key} must be an HTTP(S) base URL")
    return value


DATABASE_URL: Final[str] = get_env_var("DATABASE_URL")
REDIS_URL: Final[str] = get_env_var("REDIS_URL")
ENV: Final[str] = get_env_var("ENV", "dev")
JWT_ACCESS_SECRET: Final[str] = get_env_var("JWT_ACCESS_SECRET")
JWT_REFRESH_SECRET: Final[str] = get_env_var("JWT_REFRESH_SECRET")
JWT_ALGORITHM: Final[str] = get_env_var("JWT_ALGORITHM", "HS256")
OTP_CHALLENGE_TTL_SECONDS: Final[int] = get_positive_int_env(
    "OTP_CHALLENGE_TTL_SECONDS",
    300,
)
OTP_GRANT_TTL_SECONDS: Final[int] = get_positive_int_env("OTP_GRANT_TTL_SECONDS", 300)
OTP_RESEND_COOLDOWN_SECONDS: Final[int] = get_positive_int_env(
    "OTP_RESEND_COOLDOWN_SECONDS",
    60,
)
OTP_DESTINATION_REQUEST_LIMIT: Final[int] = get_positive_int_env(
    "OTP_DESTINATION_REQUEST_LIMIT",
    5,
)
OTP_IP_REQUEST_LIMIT: Final[int] = get_positive_int_env("OTP_IP_REQUEST_LIMIT", 20)
OTP_REQUEST_WINDOW_SECONDS: Final[int] = get_positive_int_env(
    "OTP_REQUEST_WINDOW_SECONDS",
    3600,
)
OTP_MAX_VERIFICATION_ATTEMPTS: Final[int] = get_positive_int_env(
    "OTP_MAX_VERIFICATION_ATTEMPTS",
    5,
)
OTP_FAILED_ATTEMPT_COOLDOWN_SECONDS: Final[int] = get_positive_int_env(
    "OTP_FAILED_ATTEMPT_COOLDOWN_SECONDS",
    900,
)
WIREMOCK_URL: Final[str] = get_env_var("WIREMOCK_URL")
SMS_PROVIDER: Final[str] = get_env_var("SMS_PROVIDER", "wiremock")
SMS_DELIVERY_TIMEOUT_SECONDS: Final[int] = get_positive_int_env(
    "SMS_DELIVERY_TIMEOUT_SECONDS",
    2,
)
EMAIL_SMTP_HOST: Final[str] = get_env_var("EMAIL_SMTP_HOST")
EMAIL_SMTP_PORT: Final[int] = get_positive_int_env("EMAIL_SMTP_PORT", 1025)
EMAIL_SMTP_USERNAME: Final[str] = get_env_var("EMAIL_SMTP_USERNAME", "")
EMAIL_SMTP_PASSWORD: Final[str] = get_env_var("EMAIL_SMTP_PASSWORD", "")
EMAIL_SMTP_USE_STARTTLS: Final[bool] = get_bool_env("EMAIL_SMTP_USE_STARTTLS", False)
EMAIL_FROM: Final[str] = get_env_var("EMAIL_FROM")
JWT_ACCESS_TOKEN_TTL_MINUTES: Final[int] = get_positive_int_env(
    "JWT_ACCESS_TOKEN_TTL_MINUTES",
    15,
)
JWT_REFRESH_TOKEN_TTL_DAYS: Final[int] = get_positive_int_env(
    "JWT_REFRESH_TOKEN_TTL_DAYS",
    30,
)
EXTRACTION_MAX_IMAGE_SIZE: Final[int] = get_positive_int_env(
    "EXTRACTION_MAX_IMAGE_SIZE",
    5_242_880,
)
EXTRACTION_MAX_AUDIO_SIZE: Final[int] = get_positive_int_env(
    "EXTRACTION_MAX_AUDIO_SIZE",
    10_485_760,
)
EXTRACTION_MAX_AUDIO_DURATION: Final[int] = get_positive_int_env(
    "EXTRACTION_MAX_AUDIO_DURATION",
    60,
)
EXTRACTION_ALLOWED_IMAGE_TYPES: Final[str] = get_env_var(
    "EXTRACTION_ALLOWED_IMAGE_TYPES",
    "image/jpeg,image/png,image/webp",
)
EXTRACTION_ALLOWED_AUDIO_TYPES: Final[str] = get_env_var(
    "EXTRACTION_ALLOWED_AUDIO_TYPES",
    "audio/mpeg,audio/wav,audio/ogg",
)
EXTRACTION_PROVIDER_TIMEOUT: Final[int] = get_positive_int_env(
    "EXTRACTION_PROVIDER_TIMEOUT",
    15,
)


def get_reasoning_effort_env(key: str, default: str) -> str:
    """Return a validated OpenAI reasoning effort, or an empty string to omit it."""
    value = get_env_var(key, default).strip().lower()
    if value not in {"", "minimal", "low", "medium", "high"}:
        raise ValueError(
            f"Environment variable {key} must be empty, minimal, low, medium, or high"
        )
    return value


OPENAI_API_KEY: Final[str] = get_env_var("OPENAI_API_KEY", "")
OPENAI_BASE_URL: Final[str] = get_http_base_url_env(
    "OPENAI_BASE_URL", "https://api.openai.com/v1"
)
OPENAI_OCR_MODEL: Final[str] = get_env_var("OPENAI_OCR_MODEL", "gpt-5.6-terra")
OPENAI_INGREDIENT_PHOTO_MODEL: Final[str] = get_env_var(
    "OPENAI_INGREDIENT_PHOTO_MODEL", OPENAI_OCR_MODEL
)
INGREDIENT_PHOTO_MAX_DIM: Final[int] = get_positive_int_env(
    "INGREDIENT_PHOTO_MAX_DIM", 1280
)
OPENAI_OCR_GUARD_MODEL: Final[str] = get_env_var(
    "OPENAI_OCR_GUARD_MODEL", "gpt-4o-mini"
)
OPENAI_OCR_REASONING_EFFORT: Final[str] = get_reasoning_effort_env(
    "OPENAI_OCR_REASONING_EFFORT", "medium"
)
OPENAI_INGREDIENT_PHOTO_REASONING_EFFORT: Final[str] = get_reasoning_effort_env(
    "OPENAI_INGREDIENT_PHOTO_REASONING_EFFORT", OPENAI_OCR_REASONING_EFFORT
)
INGREDIENT_PHOTO_MAX_COMPLETION_TOKENS: Final[int] = get_positive_int_env(
    "INGREDIENT_PHOTO_MAX_COMPLETION_TOKENS", 4096
)
OPENAI_LLM_MODEL: Final[str] = get_env_var("OPENAI_LLM_MODEL", "gpt-4o-mini")
# Model for FreshCheck "Khác" free-text sensory scoring (separate from the smart
# parser's OPENAI_LLM_MODEL so each can be tuned on its own).
OPENAI_FRESHCHECK_MODEL: Final[str] = get_env_var("OPENAI_FRESHCHECK_MODEL", "gpt-4o")
OPENAI_TIMEOUT_SECONDS: Final[int] = get_positive_int_env("OPENAI_TIMEOUT_SECONDS", 45)
OPENAI_GUARD_TIMEOUT_SECONDS: Final[int] = get_positive_int_env(
    "OPENAI_GUARD_TIMEOUT_SECONDS", 12
)
INGREDIENT_PHOTO_DEADLINE_SECONDS: Final[int] = get_positive_int_env(
    "INGREDIENT_PHOTO_DEADLINE_SECONDS", 60
)
GROQ_API_KEY: Final[str] = get_env_var("GROQ_API_KEY", "")
GROQ_ASR_MODEL: Final[str] = get_env_var("GROQ_ASR_MODEL", "whisper-large-v3-turbo")
GROQ_TIMEOUT_SECONDS: Final[int] = get_positive_int_env("GROQ_TIMEOUT_SECONDS", 60)
AI_DATA_DIR: Final[str] = get_env_var("AI_DATA_DIR", "AI/data")
AI_MODEL_PATH: Final[str] = get_env_var(
    "AI_MODEL_PATH",
    "AI/data/training/lgbm_contextual.txt",
)
