"""Unit tests for Redis-backed OTP and password-hashing services."""

import json
from dataclasses import dataclass, field

import anyio
import anyio.lowlevel
import pytest

from src.helper.pwd_hash import compare_hash, hashing
from src.model.enum_model import OTPChannel, OTPPurpose
from src.service.otp_service import (
    OTPAttemptsCooldownError,
    OTPAttemptsExceededError,
    OTPChallengeNotFoundError,
    OTPGrantNotFoundError,
    OTPInvalidCodeError,
    OTPInvalidDestinationError,
    OTPPolicy,
    OTPPurposeMismatchError,
    OTPRequestRateLimit,
    OTPResendCooldownError,
    OTPService,
)


@dataclass(slots=True)
class FakeOTPStore:
    """Minimal expiry-aware Redis replacement for OTP unit tests."""

    now_seconds: int = 0
    _values: dict[str, tuple[str, int]] = field(default_factory=dict)

    async def get(self, key: str) -> str | None:
        """Return a stored value unless its TTL has expired."""
        self._remove_expired(key)
        item = self._values.get(key)
        return None if item is None else item[0]

    async def set(self, key: str, value: str, ttl_seconds: int) -> None:
        """Store a value with its fake-clock expiration time."""
        self._values[key] = (value, self.now_seconds + ttl_seconds)

    async def set_if_absent(self, key: str, value: str, ttl_seconds: int) -> bool:
        """Store a value only if it has not been set or has expired."""
        if await self.get(key) is not None:
            return False
        await self.set(key, value, ttl_seconds)
        return True

    async def delete(self, key: str) -> None:
        """Delete a stored key when present."""
        self._values.pop(key, None)

    async def compare_and_update(
        self,
        key: str,
        expected: str,
        replacement: str | None,
        cooldown_key: str | None = None,
        cooldown_seconds: int = 0,
    ) -> bool:
        """Apply a compare-and-update without yielding, preserving expiration."""
        self._remove_expired(key)
        item = self._values.get(key)
        if item is None or item[0] != expected:
            return False
        if replacement is None:
            self._values.pop(key)
        else:
            self._values[key] = (replacement, item[1])
        if cooldown_key is not None:
            self._values[cooldown_key] = ("1", self.now_seconds + cooldown_seconds)
        return True

    async def increment(self, key: str, ttl_seconds: int) -> int:
        """Increment an expiring integer counter."""
        value = await self.get(key)
        count = 1 if value is None else int(value) + 1
        if value is None:
            await self.set(key, str(count), ttl_seconds)
        else:
            ttl = await self.ttl(key)
            await self.set(key, str(count), ttl)
        return count

    async def ttl(self, key: str) -> int:
        """Return a Redis-compatible remaining TTL value."""
        self._remove_expired(key)
        item = self._values.get(key)
        if item is None:
            return -2
        return item[1] - self.now_seconds

    def advance(self, seconds: int) -> None:
        """Advance the fake clock to test Redis TTL behavior."""
        self.now_seconds += seconds

    def _remove_expired(self, key: str) -> None:
        item = self._values.get(key)
        if item is not None and item[1] <= self.now_seconds:
            self._values.pop(key, None)


def _policy(
    *,
    challenge_ttl_seconds: int = 300,
    max_verification_attempts: int = 5,
) -> OTPPolicy:
    return OTPPolicy(
        challenge_ttl_seconds=challenge_ttl_seconds,
        grant_ttl_seconds=300,
        resend_cooldown_seconds=60,
        max_verification_attempts=max_verification_attempts,
        failed_attempt_cooldown_seconds=900,
        request_rate_limit=OTPRequestRateLimit(
            destination_request_limit=5,
            ip_request_limit=20,
            request_window_seconds=3600,
        ),
    )


def _service(
    store: FakeOTPStore,
    *,
    policy: OTPPolicy | None = None,
) -> OTPService:
    return OTPService(
        store,
        policy=policy or _policy(),
    )


@pytest.mark.anyio
@pytest.mark.parametrize(
    ("channel", "destination", "purpose"),
    [
        (OTPChannel.SMS, "+84901234991", OTPPurpose.REGISTER),
        (OTPChannel.EMAIL, "user@example.test", OTPPurpose.REGISTER),
        (OTPChannel.SMS, "+84901234991", OTPPurpose.RESET_PASSWORD),
    ],
)
async def test_only_the_issued_code_is_accepted(
    monkeypatch: pytest.MonkeyPatch,
    channel: OTPChannel,
    destination: str,
    purpose: OTPPurpose,
) -> None:
    monkeypatch.setattr("src.service.otp_service.generate_otp", lambda: "654321")
    service = _service(FakeOTPStore())
    issue = await service.issue_otp(channel, destination, purpose, None)
    assert issue.otp == "654321"
    with pytest.raises(OTPInvalidCodeError):
        await service.verify_otp(channel, destination, purpose, "123456")
    assert (await service.verify_otp(channel, destination, purpose, issue.otp)).grant


@pytest.mark.anyio
@pytest.mark.parametrize(
    "destination", ["00001991", "01234991", "1234991", "０1234991"]
)
async def test_invalid_sms_destinations_are_rejected_before_storage(
    destination: str,
) -> None:
    purpose = OTPPurpose.REGISTER
    store = FakeOTPStore()
    with pytest.raises(OTPInvalidDestinationError):
        await _service(store).issue_otp(OTPChannel.SMS, destination, purpose, None)
    assert not store._values
    with pytest.raises(OTPInvalidDestinationError):
        await _service(store).verify_otp(OTPChannel.SMS, destination, purpose, "123456")


@pytest.mark.anyio
async def test_stale_verification_cannot_consume_reissued_same_code(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    monkeypatch.setattr("src.service.otp_service.generate_otp", lambda: "123456")

    class ReissuingStore(FakeOTPStore):
        reissue = True

        async def compare_and_update(
            self,
            key: str,
            expected: str,
            replacement: str | None,
            cooldown_key: str | None = None,
            cooldown_seconds: int = 0,
        ) -> bool:
            if self.reissue and key.startswith("otp:code:"):
                self.reissue = False
                record = json.loads(expected)
                record["otp_hash"] = hashing("123456")
                await self.set(key, json.dumps(record, separators=(",", ":")), 300)
            return await super().compare_and_update(
                key, expected, replacement, cooldown_key, cooldown_seconds
            )

    service = _service(ReissuingStore())
    args = (OTPChannel.SMS, "+84901234991", OTPPurpose.REGISTER)
    await service.issue_otp(*args, None)
    with pytest.raises(OTPChallengeNotFoundError):
        await service.verify_otp(*args, "123456")
    assert (await service.verify_otp(*args, "123456")).grant


@pytest.mark.anyio
async def test_concurrent_verification_consumes_challenge_once() -> None:

    class RacingStore(FakeOTPStore):
        async def get(self, key: str) -> str | None:
            value = await super().get(key)
            if key.startswith("otp:code:"):
                await anyio.lowlevel.checkpoint()
            return value

    service = _service(RacingStore())
    issued = await service.issue_otp(
        OTPChannel.SMS, "+84901234991", OTPPurpose.REGISTER, None
    )
    results: list[str] = []

    async def verify() -> None:
        try:
            await service.verify_otp(
                OTPChannel.SMS, "+84901234991", OTPPurpose.REGISTER, issued.otp
            )
            results.append("success")
        except OTPChallengeNotFoundError:
            results.append("missing")

    async with anyio.create_task_group() as group:
        group.start_soon(verify)
        group.start_soon(verify)
    assert sorted(results) == ["missing", "success"]


@pytest.mark.anyio
async def test_production_style_code_is_six_random_digits() -> None:
    """Without the mock configuration, a six-digit code is issued."""
    issue = await _service(FakeOTPStore()).issue_otp(
        OTPChannel.SMS,
        "+84901234567",
        OTPPurpose.REGISTER,
        "127.0.0.1",
    )

    assert issue.otp.isdigit()
    assert len(issue.otp) == 6


@pytest.mark.anyio
async def test_challenge_expires_after_its_ttl() -> None:
    """An expired challenge cannot be verified."""
    store = FakeOTPStore()
    await _service(store, policy=_policy(challenge_ttl_seconds=10)).issue_otp(
        OTPChannel.SMS,
        "+84901234567",
        OTPPurpose.REGISTER,
        "127.0.0.1",
    )
    store.advance(10)

    with pytest.raises(OTPChallengeNotFoundError):
        await _service(store, policy=_policy(challenge_ttl_seconds=10)).verify_otp(
            OTPChannel.SMS,
            "+84901234567",
            OTPPurpose.REGISTER,
            "123456",
        )


@pytest.mark.anyio
async def test_replacement_invalidates_the_previous_otp(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """Issuing another OTP for a scope invalidates the prior code."""
    generated_codes = iter(("654321", "987654"))

    def next_otp() -> str:
        return next(generated_codes)

    monkeypatch.setattr("src.service.otp_service.generate_otp", next_otp)
    store = FakeOTPStore()
    service = _service(store)
    first_issue = await service.issue_otp(
        OTPChannel.SMS,
        "+84901234567",
        OTPPurpose.REGISTER,
        "127.0.0.1",
    )
    store.advance(60)
    second_issue = await service.issue_otp(
        OTPChannel.SMS,
        "+84901234567",
        OTPPurpose.REGISTER,
        "127.0.0.1",
    )

    with pytest.raises(OTPInvalidCodeError):
        await service.verify_otp(
            OTPChannel.SMS,
            "+84901234567",
            OTPPurpose.REGISTER,
            first_issue.otp,
        )

    grant = await service.verify_otp(
        OTPChannel.SMS,
        "+84901234567",
        OTPPurpose.REGISTER,
        second_issue.otp,
    )
    assert grant.grant


@pytest.mark.anyio
async def test_invalid_code_tracks_attempts_and_locks_the_challenge(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """Repeated invalid codes consume the challenge at the configured limit."""
    monkeypatch.setattr("src.service.otp_service.generate_otp", lambda: "654321")
    store = FakeOTPStore()
    service = _service(store, policy=_policy(max_verification_attempts=2))
    await service.issue_otp(
        OTPChannel.SMS,
        "+84901234567",
        OTPPurpose.REGISTER,
        "127.0.0.1",
    )

    with pytest.raises(OTPInvalidCodeError):
        await service.verify_otp(
            OTPChannel.SMS,
            "+84901234567",
            OTPPurpose.REGISTER,
            "000000",
        )
    with pytest.raises(OTPAttemptsExceededError):
        await service.verify_otp(
            OTPChannel.SMS,
            "+84901234567",
            OTPPurpose.REGISTER,
            "000000",
        )
    with pytest.raises(OTPAttemptsCooldownError):
        await service.issue_otp(
            OTPChannel.SMS,
            "+84901234567",
            OTPPurpose.REGISTER,
            "127.0.0.1",
        )


@pytest.mark.anyio
async def test_grant_purpose_mismatch_cannot_authorize_another_operation() -> None:
    """A registration grant cannot authorize password reset."""
    service = _service(FakeOTPStore())
    issue = await service.issue_otp(
        OTPChannel.SMS,
        "+84901234567",
        OTPPurpose.REGISTER,
        "127.0.0.1",
    )

    grant = await service.verify_otp(
        OTPChannel.SMS,
        "+84901234567",
        OTPPurpose.REGISTER,
        issue.otp,
    )
    with pytest.raises(OTPPurposeMismatchError):
        await service.consume_grant(
            grant.grant,
            OTPChannel.SMS,
            "+84901234567",
            OTPPurpose.RESET_PASSWORD,
        )


@pytest.mark.anyio
async def test_grant_is_single_use() -> None:
    """A consumed verification grant cannot authorize a second operation."""
    service = _service(FakeOTPStore())
    issue = await service.issue_otp(
        OTPChannel.SMS,
        "+84901234567",
        OTPPurpose.REGISTER,
        "127.0.0.1",
    )
    grant = await service.verify_otp(
        OTPChannel.SMS,
        "+84901234567",
        OTPPurpose.REGISTER,
        issue.otp,
    )

    await service.consume_grant(
        grant.grant,
        OTPChannel.SMS,
        "+84901234567",
        OTPPurpose.REGISTER,
    )

    with pytest.raises(OTPGrantNotFoundError):
        await service.consume_grant(
            grant.grant,
            OTPChannel.SMS,
            "+84901234567",
            OTPPurpose.REGISTER,
        )


@pytest.mark.anyio
async def test_resend_cooldown_blocks_second_issue_until_expiry() -> None:
    """The destination/purpose cooldown blocks rapid resend requests."""
    store = FakeOTPStore()
    service = _service(store)
    await service.issue_otp(
        OTPChannel.SMS,
        "+84901234567",
        OTPPurpose.REGISTER,
        "127.0.0.1",
    )

    with pytest.raises(OTPResendCooldownError):
        await service.issue_otp(
            OTPChannel.SMS,
            "+84901234567",
            OTPPurpose.REGISTER,
            "127.0.0.1",
        )

    store.advance(60)
    issue = await service.issue_otp(
        OTPChannel.SMS,
        "+84901234567",
        OTPPurpose.REGISTER,
        "127.0.0.1",
    )
    assert issue.otp.isdigit()
    assert len(issue.otp) == 6


def test_password_hash_helper_uses_argon2id_verification() -> None:
    """Passwords are hashed and compared without retaining plaintext."""
    password_hash = hashing("secure-password")

    assert password_hash.startswith("$argon2id$")
    assert compare_hash("secure-password", password_hash)
    assert not compare_hash("incorrect-password", password_hash)
