"""Exercise the local backend with a disposable synthetic account.

Each run creates one account in the local database. Never point this script at
production or use an existing user's account.
"""

from __future__ import annotations

import secrets
import time
from datetime import UTC, datetime

import httpx

BASE_URL = "http://127.0.0.1:4000/api"
PANTRY_ITEMS = [
    {"name": "thịt gà", "code": "7001", "quantity_g": 400},
    {"name": "cà chua", "code": "4002", "quantity_g": 300},
    {"name": "đậu phụ", "quantity_g": 300},
    {"name": "cà rốt", "quantity_g": 250},
]


def main() -> None:
    with httpx.Client(base_url=BASE_URL, timeout=20.0) as client:
        # The US 555-0100..0199 range is reserved for fictional use.
        phone = f"+120255501{secrets.randbelow(100):02d}"
        password = secrets.token_urlsafe(24)
        registration = client.post(
            "/auth/register",
            json={"phone": phone, "password": password, "name": "Local recommendation E2E"},
        )
        assert registration.status_code == 200, (
            f"Local registration failed: {registration.status_code} {registration.text}"
        )
        verification = client.post(
            "/auth/verify/register",
            json={"phone": phone, "otp": registration.json()["otp"]},
        )
        assert verification.status_code == 200, (
            f"Local registration verification failed: {verification.status_code} {verification.text}"
        )
        login = client.post("/auth/login", json={"phone": phone, "password": password})
        assert login.status_code == 200, f"Login failed: {login.status_code} {login.text}"
        headers = {"Authorization": f"Bearer {login.json()['access_token']}"}
        profile = client.get("/users/profile", headers=headers)
        assert profile.status_code == 200, f"GET profile failed: {profile.status_code} {profile.text}"
        current = profile.json()
        print(f"Disposable local test account: {current['user_id']} ({phone})")

        def update_profile(patch: dict[str, object]) -> None:
            nonlocal current
            response = client.patch(
                "/users/profile/conditional",
                headers=headers,
                json={
                    "expected_user_id": current["user_id"],
                    "expected_preferences": current["preferences"],
                    "preferences": patch,
                },
            )
            assert response.status_code == 200, (
                f"Conditional profile update failed: {response.status_code} {response.text}"
            )
            current = response.json()

        # Case 1: Diabetes + kidney stone; items are supplied explicitly because
        # the recommendation endpoint returns early when the request is empty.
        update_profile({"diet": "balanced", "health_conditions": ["nguoi_tieu_duong", "nguoi_soi_than"]})
        t0 = time.perf_counter()
        r1 = client.post("/recommendations", headers=headers, json={"items": PANTRY_ITEMS})
        r1_ms = (time.perf_counter() - t0) * 1000
        assert r1.status_code == 200, f"POST /recommendations 1 failed: {r1.status_code} {r1.text}"
        d1 = r1.json()
        assert d1.get("analysis", {}).get("is_mock") is False
        assert {"nguoi_tieu_duong", "nguoi_soi_than"} <= set(d1["request"]["scenario_types"])
        assert d1.get("items"), "No recommendations for the supplied pantry."
        assert "HEALTH_CONDITION_GUIDANCE_ONLY" in d1.get("warnings", [])
        assert all("personalization_tier" in item and "adaptations" in item for item in d1["items"])
        adjustments = [a for item in d1["items"] for a in item["adaptations"]]
        assert adjustments, "The test pantry must exercise the real adaptation payload."
        assert all(
            a["action"] in {"OMIT", "REDUCE", "SUBSTITUTE"} and a["restriction"] and a["ingredient_name"]
            and a["suggested_display"].strip() and a["suggested_display_en"].strip()
            for a in adjustments
        ), "Missing action, ingredient or localized cooking instruction."
        print(f"Case 1 (Diabetes+KidneyStone): {len(d1['items'])} items, {r1_ms:.1f}ms")

        # Case 2: Flexible vegetarian.
        update_profile({"diet": "vegetarian", "health_conditions": []})
        r2 = client.post("/recommendations", headers=headers, json={"items": PANTRY_ITEMS})
        assert r2.status_code == 200, f"POST /recommendations 2 failed: {r2.status_code} {r2.text}"
        d2 = r2.json()
        assert d2.get("items"), "No vegetarian recommendations for the supplied pantry."
        assert d2["request"]["diet"] == "vegetarian"
        assert all("personalization_tier" in item and "adaptations" in item for item in d2.get("items", []))
        print(f"Case 2 (Flexible Vegetarian): {len(d2.get('items', []))} items")

        # Case 3: 7-day meal plan proposal.
        t1 = time.perf_counter()
        mp = client.post(
            "/meal-plans/proposals",
            headers=headers,
            json={
                "starts_on": datetime.now(UTC).date().isoformat(),
                "days": 7,
                "slots": ["LUNCH", "DINNER"],
                "servings": 2,
            },
        )
        mp_ms = (time.perf_counter() - t1) * 1000
        assert mp.status_code == 200, f"POST /meal-plans/proposals failed: {mp.status_code} {mp.text}"
        dmp = mp.json()
        assert dmp.get("status") in {"OPTIMAL", "FEASIBLE"}
        assert len(dmp["items"]) == 14, "Expected lunch and dinner for seven days."
        print(f"Case 3 (7-day Meal Plan): status={dmp['status']}, items={len(dmp.get('items', []))}, {mp_ms:.1f}ms")

    print("LIVE LOCAL BACKEND HTTP E2E PASSED!")


if __name__ == "__main__":
    main()
