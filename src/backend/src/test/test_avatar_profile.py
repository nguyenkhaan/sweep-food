"""Avatar validation and account-scope contract."""

import base64
from io import BytesIO
from uuid import UUID

import pytest
from fastapi import HTTPException
from PIL import Image
from pydantic import ValidationError

from src.module.user.user_dto import ConditionalUserProfileRequestDTO, UpdateUserProfileRequestDTO
from src.module.user.user_service import UserService
from src.test.test_user_service import FakeDatabaseSession, FakeOTPDeliveryService, build_service, build_user

USER = UUID('018f0f90-26e6-7ce7-8f61-8769b9e5aabb')
OTHER = UUID('018f0f90-26e6-7ce7-8f61-8769b9e5aabc')


def image_data(fmt='JPEG', size=(4, 4)):
    buffer = BytesIO()
    Image.new('RGB', size).save(buffer, format=fmt)
    return base64.b64encode(buffer.getvalue()).decode('ascii')

@pytest.mark.parametrize('value', [42, '', 'https://example.com/a.jpg', '!!!!', 'YQ==', image_data('PNG'), image_data(size=(513, 2)), 'A' * 699056], ids=['type', 'empty', 'url', 'base64', 'not-jpeg', 'png', 'dimensions', 'size'])
def test_both_write_paths_reject_invalid_avatar(value):
    with pytest.raises(ValidationError):
        UpdateUserProfileRequestDTO(expected_user_id=USER, preferences={'avatar_jpeg_base64': value})
    with pytest.raises(ValidationError):
        ConditionalUserProfileRequestDTO(expected_user_id=USER, expected_preferences={}, preferences={'avatar_jpeg_base64': value})


def test_avatar_requires_account_and_accepts_valid_jpeg_or_clear():
    encoded = image_data()
    with pytest.raises(ValidationError):
        UpdateUserProfileRequestDTO(preferences={'avatar_jpeg_base64': encoded})
    for value in (encoded, None):
        request = UpdateUserProfileRequestDTO(expected_user_id=USER, preferences={'avatar_jpeg_base64': value})
        assert request.preferences['avatar_jpeg_base64'] == value
    with pytest.raises(ValidationError):
        UpdateUserProfileRequestDTO(preferences={'avatar_url': 'https://example.com'})


@pytest.mark.anyio
async def test_account_mismatch_rejected_before_database_access():
    service = object.__new__(UserService)
    request = UpdateUserProfileRequestDTO(expected_user_id=OTHER, preferences={'avatar_jpeg_base64': image_data()})
    with pytest.raises(HTTPException) as error:
        await service.update_profile(USER, request)
    assert error.value.status_code == 403


@pytest.mark.anyio
async def test_avatar_persists_with_other_preferences_and_can_be_cleared():
    user = build_user()
    database = FakeDatabaseSession(query_values=[user, user, user])
    service = build_service(database, FakeOTPDeliveryService(), FakeOTPDeliveryService())
    encoded = image_data()
    await service.update_profile(USER, UpdateUserProfileRequestDTO(
        expected_user_id=USER, preferences={'avatar_jpeg_base64': encoded},
    ))
    profile = await service.get_profile(USER)
    assert profile.preferences == {'locale': 'vi', 'avatar_jpeg_base64': encoded}
    cleared = await service.update_profile(USER, UpdateUserProfileRequestDTO(
        expected_user_id=USER, preferences={'avatar_jpeg_base64': None},
    ))
    assert cleared.preferences == {'locale': 'vi', 'avatar_jpeg_base64': None}
