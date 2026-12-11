"""Live HTTP E2E test against the local SweepFood backend (http://127.0.0.1:4000/api)."""

from __future__ import annotations

import time
from datetime import date

import httpx

BASE_URL = "http://127.0.0.1:4000/api"
DEMO_PHONE = "+84900003101"
DEMO_PASSWORD = "123456"


def main() -> None:
    with httpx.Client(base_url=BASE_URL, timeout=20.0) as client:
        # 1. Login
        login_res = client.post("/auth/login", json={"phone": DEMO_PHONE, "password": DEMO_PASSWORD})
        assert login_res.status_code == 200, f"Login failed: {login_res.status_code} {login_res.text}"
        token = login_res.json()["access_token"]
        headers = {"Authorization": f"Bearer {token}"}

        # 2. Save original profile preferences
        me_res = client.get("/users/me", headers=headers)
        assert me_res.status_code == 200, f"GET /users/me failed: {me_res.text}"
        orig_prefs = me_res.json().get("preferences") or {}

        try:
            # Case 1: Diabetes + Kidney Stone
            p1 = client.patch(
                "/users/profile",
                headers=headers,
                json={"preferences": {"diet": "balanced", "health_conditions": ["nguoi_tieu_duong", "nguoi_soi_than"]}},
            )
            assert p1.status_code == 200, f"PATCH profile 1 failed: {p1.status_code} {p1.text}"

            t0 = time.perf_counter()
            r1 = client.post("/recommendations", headers=headers, json={"items": []})
            r1_ms = (time.perf_counter() - t0) * 1000
            assert r1.status_code == 200, f"POST /recommendations 1 failed: {r1.status_code} {r1.text}"
            d1 = r1.json()
            assert d1.get("analysis", {}).get("is_mock") is False
            assert len(d1.get("items", [])) > 0
            tiers = [it.get("personalization_tier") for it in d1["items"]]
            print(f"Case 1 (Diabetes+KidneyStone): {len(d1['items'])} items, {r1_ms:.1f}ms, tiers={set(tiers)}")

            # Case 2: Flexible Vegetarian
            p2 = client.patch(
                "/users/profile",
                headers=headers,
                json={"preferences": {"diet": "vegetarian", "health_conditions": []}},
            )
            assert p2.status_code == 200, f"PATCH profile 2 failed: {p2.status_code} {p2.text}"
            r2 = client.post("/recommendations", headers=headers, json={"items": []})
            assert r2.status_code == 200, f"POST /recommendations 2 failed: {r2.status_code} {r2.text}"
            d2 = r2.json()
            print(f"Case 2 (Flexible Vegetarian): {len(d2.get('items', []))} items")

            # Case 3: 7-day Meal Plan Proposal
            t1 = time.perf_counter()
            mp = client.post(
                "/meal-plans/propose",
                headers=headers,
                json={
                    "starts_on": date.today().isoformat(),
                    "days": 7,
                    "slots": ["LUNCH", "DINNER"],
                    "servings": 2,
                },
            )
            mp_ms = (time.perf_counter() - t1) * 1000
            assert mp.status_code == 200, f"POST /meal-plans/propose failed: {mp.status_code} {mp.text}"
            dmp = mp.json()
            assert dmp.get("status") in {"OPTIMAL", "FEASIBLE"}
            print(f"Case 3 (7-day Meal Plan): status={dmp['status']}, items={len(dmp.get('items', []))}, {mp_ms:.1f}ms")
        finally:
            # Restore original preferences
            client.patch("/users/profile", headers=headers, json={"preferences": orig_prefs})

    print("LIVE LOCAL BACKEND HTTP E2E PASSED!")


if __name__ == "__main__":
    main()
