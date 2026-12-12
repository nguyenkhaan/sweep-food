"""Public correction API requires authentication, a key and valid amounts."""
from types import SimpleNamespace
from uuid import UUID

import httpx
import pytest

from src.app import app
from src.middleware.auth_middleware import AuthenticatedUser, require_authentication
from src.model.enum_model import MeasurementUnit, UserRole
from src.module.cooking import cooking_route
from src.module.cooking.cooking_dependency import get_cooking_service
from src.module.cooking.cooking_dto import CookingCorrectionStateDTO

USER = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5a031")
SESSION = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5a033")
BATCH = UUID("018f0f90-26e6-7ce7-8f61-8769f9e5a037")


@pytest.mark.anyio
async def test_correction_route_validates_and_passes_subject_and_key(api_client: httpx.AsyncClient, monkeypatch):
    calls = []

    class FakeCorrection:
        def __init__(self, db):
            assert db == "fake-db"

        async def get(self, user_id, session_id, batch_id):
            assert (user_id, session_id, batch_id) == (USER, SESSION, BATCH)
            return CookingCorrectionStateDTO(original_quantity=100, corrected_quantity=80,
                                             current_stock=120, unit=MeasurementUnit.GRAM)

        async def correct(self, user_id, session_id, batch_id, key, body):
            calls.append((user_id, session_id, batch_id, key, body.corrected_quantity))
            return body.corrected_quantity

    monkeypatch.setattr(cooking_route, "CookingCorrectionService", FakeCorrection)
    app.dependency_overrides[get_cooking_service] = lambda: SimpleNamespace(db_session="fake-db")
    app.dependency_overrides[require_authentication] = lambda: AuthenticatedUser(USER, (UserRole.USER,))
    path = f"/api/cooking/sessions/{SESSION}/corrections/{BATCH}"
    try:
        response = await api_client.get(path)
        assert response.status_code == 200 and response.json()["corrected_quantity"] == 80
        body = {"expected_quantity": 80, "corrected_quantity": 60}
        assert (await api_client.post(path, json=body)).status_code == 422
        assert (await api_client.post(path, headers={"Idempotency-Key": "key"},
                                      json={**body, "corrected_quantity": -1})).status_code == 422
        response = await api_client.post(path, headers={"Idempotency-Key": "key"}, json=body)
        assert response.status_code == 200 and response.json() == {"corrected_quantity": 60}
        assert calls == [(USER, SESSION, BATCH, "key", 60)]
    finally:
        app.dependency_overrides.pop(get_cooking_service, None)
        app.dependency_overrides.pop(require_authentication, None)
