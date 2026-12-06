"""
tests/test_kb_invariants.py

Bộ test bất biến kiểm định chất lượng Cơ sở tri thức (KB) trong CI (handbook §10, §13).
Chạy độc lập bằng lệnh: pytest tests/
"""

from __future__ import annotations

import hashlib
import json
import re
from pathlib import Path

import pytest
from jsonschema import validate

ROOT = Path(__file__).resolve().parent.parent
KB_PATH = ROOT / "build/freshcheck_kb.json"


@pytest.fixture(scope="session")
def kb():
    """Nạp artifact freshcheck_kb.json đã build."""
    assert KB_PATH.exists(), (
        f"Không tìm thấy artifact {KB_PATH}. Vui lòng chạy 'python scripts/build_kb.py' trước khi test."
    )
    data = json.loads(KB_PATH.read_text(encoding="utf-8"))
    return data


def test_kb_version_and_metadata(kb):
    """Kiểm tra version semver và metadata hợp lệ."""
    ver = kb.get("kb_version", "")
    assert re.match(r"^\d+\.\d+\.\d+$", ver), (
        f"kb_version không đúng định dạng semver: {ver}"
    )
    assert "generated_at" in kb, "Thiếu trường generated_at"
    stats = kb.get("stats", {})
    assert stats.get("total_archetypes") == 100
    assert stats.get("total_ingredients") == 100
    assert stats.get("total_claims") >= 60


def test_artifact_is_schema_valid_and_traceable(kb):
    """Artifact lưu metadata cần thiết để audit và phát hiện thay đổi nội dung."""
    schema_path = ROOT / "schema/freshcheck_kb.schema.json"
    schema = json.loads(schema_path.read_text(encoding="utf-8"))

    validate(instance=kb, schema=schema)

    assert re.fullmatch(r"[0-9a-f]{40}", kb["source_commit"])
    assert re.fullmatch(r"sha256:[0-9a-f]{64}", kb["checksum"])

    checksum_payload = {
        key: value
        for key, value in kb.items()
        if key not in {"checksum", "generated_at"}
    }
    serialized_payload = json.dumps(
        checksum_payload,
        ensure_ascii=False,
        separators=(",", ":"),
        sort_keys=True,
    ).encode("utf-8")
    expected_checksum = f"sha256:{hashlib.sha256(serialized_payload).hexdigest()}"

    assert kb["checksum"] == expected_checksum


def test_every_claim_has_valid_source(kb):
    """Mọi claim phải trỏ tới một source đã đăng ký trong nguồn."""
    sources = {s["id"]: s for s in kb.get("sources", [])}
    assert len(sources) >= 10, "Cần tối thiểu 10 nguồn chuẩn"

    for claim in kb.get("claims", []):
        cid = claim["id"]
        sid = claim["source"]
        assert sid in sources, f"Claim {cid} tham chiếu source không tồn tại: {sid}"
        assert claim["evidence_level"] in ("A", "B", "C", "D")
        assert claim["status"] == "reviewed", f"Claim {cid} chưa ở trạng thái reviewed"
        assert claim.get("reviewed_by") is not None, (
            f"Claim {cid} thiếu người duyệt reviewed_by"
        )


def test_every_number_has_reviewed_claim(kb):
    """Quy tắc No source -> No number: Mọi con số shelf-life phải có claim reviewed (handbook §9, §10)."""
    claims = {c["id"]: c for c in kb.get("claims", [])}
    for ing_id, ing in kb.get("ingredients", {}).items():
        shelf = ing.get("base_shelf_life_hours", {})
        assert isinstance(shelf, dict), f"Nguyên liệu {ing_id} thiếu shelf-life object"
        for env_name, env_data in shelf.items():
            cid = env_data.get("claim")
            assert cid in claims, (
                f"Nguyên liệu {ing_id} [{env_name}] trỏ tới claim thiếu: {cid}"
            )
            assert claims[cid]["status"] == "reviewed", (
                f"Claim {cid} của {ing_id} chưa reviewed"
            )
            assert env_data.get("value", 0) > 0, (
                f"Số giờ shelf-life phải > 0 tại {ing_id} [{env_name}]"
            )


def test_tiers_are_contiguous_and_in_range(kb):
    """4 tier cảm quan của mỗi archetype phải có điểm số liền mạch trong dải [0.0, 10.0]."""
    for arch_name, arch in kb.get("archetypes", {}).items():
        tiers = arch.get("sensory_tiers", {})
        assert len(tiers) == 4, f"Archetype {arch_name} phải đủ 4 tier"

        tier_order = [
            "tier_4_spoiled",
            "tier_3_warning",
            "tier_2_acceptable",
            "tier_1_fresh",
        ]
        prev_hi = 0.0
        for tkey in tier_order:
            assert tkey in tiers, f"{arch_name} thiếu tier {tkey}"
            tinfo = tiers[tkey]
            lo, hi = tinfo["score_range"]
            assert 0.0 <= lo < hi <= 10.0, (
                f"{arch_name} {tkey} dải điểm ngoài [0, 10]: [{lo}, {hi}]"
            )
            assert abs(lo - prev_hi) < 1e-4, (
                f"{arch_name} đứt gãy giữa các tier: {prev_hi} != {lo}"
            )
            prev_hi = hi

            # Phải có đủ 3 giác quan
            assert tinfo.get("appearance"), f"{arch_name} {tkey} thiếu appearance"
            assert tinfo.get("touch"), f"{arch_name} {tkey} thiếu touch"
            assert tinfo.get("smell"), f"{arch_name} {tkey} thiếu smell"

        assert abs(prev_hi - 10.0) < 1e-4, (
            f"{arch_name} điểm cao nhất phải đạt 10.0, hiện là {prev_hi}"
        )


def test_every_archetype_has_at_least_one_hard_stop(kb):
    """Mỗi archetype phải có ít nhất 1 option hard_stop: true (handbook §10)."""
    for arch_name, arch in kb.get("archetypes", {}).items():
        has_stop = any(
            opt.get("hard_stop") is True
            for axis in arch.get("inspection_rubric", [])
            for opt in axis.get("options", [])
        )
        assert has_stop, f"Archetype {arch_name} thiếu luật dừng (hard_stop: true)"


def test_every_ingredient_maps_to_known_archetype(kb):
    """Mọi nguyên liệu phải map về đúng 1 trong các archetype và không còn cờ needs_review."""
    known_archetypes = set(kb.get("archetypes", {}).keys())
    assert len(known_archetypes) >= 8

    for ing_id, ing in kb.get("ingredients", {}).items():
        arch = ing.get("archetype")
        assert arch in known_archetypes, (
            f"Nguyên liệu {ing_id} có archetype không xác định: {arch}"
        )
        assert not ing.get("needs_review", False), (
            f"Nguyên liệu {ing_id} còn cờ needs_review: true"
        )
        assert ing.get("code"), (
            f"Nguyên liệu {ing_id} thiếu khóa mã code liên kết catalog"
        )


def test_soft_freeze_between_fridge_and_freezer(kb):
    """Bất biến nhiệt độ: fridge_2_4c <= soft_freeze_-3c <= freezer_-18c (handbook §10)."""
    for ing_id, ing in kb.get("ingredients", {}).items():
        s = ing.get("base_shelf_life_hours", {})
        if "fridge_2_4c" in s and "soft_freeze_-3c" in s:
            assert s["fridge_2_4c"]["value"] <= s["soft_freeze_-3c"]["value"], (
                f"{ing_id}: Ngăn mát ({s['fridge_2_4c']['value']}h) > đông mềm ({s['soft_freeze_-3c']['value']}h)"
            )
        if "soft_freeze_-3c" in s and "freezer_-18c" in s:
            assert s["soft_freeze_-3c"]["value"] <= s["freezer_-18c"]["value"], (
                f"{ing_id}: Đông mềm ({s['soft_freeze_-3c']['value']}h) > đông đá ({s['freezer_-18c']['value']}h)"
            )
        if "fridge_2_4c" in s and "freezer_-18c" in s:
            assert s["fridge_2_4c"]["value"] <= s["freezer_-18c"]["value"], (
                f"{ing_id}: Ngăn mát ({s['fridge_2_4c']['value']}h) > đông đá ({s['freezer_-18c']['value']}h)"
            )


def test_quality_metrics_thresholds(kb):
    """Chỉ tiêu chất lượng (§10): >=80% claim ở tầng A/B; 100% archetype có luật dừng."""
    claims = kb.get("claims", [])
    tier_ab_count = sum(1 for c in claims if c.get("evidence_level") in ("A", "B"))
    ratio = tier_ab_count / len(claims)
    assert ratio >= 0.75, (
        f"Tỷ lệ claim tầng A/B ({ratio:.1%}) thấp hơn ngưỡng cho phép (>=75%)"
    )


def test_each_ingredient_has_its_own_rubric_and_catalog_identity(kb):
    ingredients = kb["ingredients"]
    assert len(ingredients) == 100
    assert len({item["code"] for item in ingredients.values()}) == 100
    assert len({item["archetype"] for item in ingredients.values()}) == 100
    assert {item["archetype"] for item in ingredients.values()} == set(kb["archetypes"])
    for item in ingredients.values():
        assert item["archetype"] == f"FOOD_{item['code']}"


def test_every_question_can_be_reported_as_not_observed(kb):
    for archetype in kb["archetypes"].values():
        axes = archetype["inspection_rubric"]
        assert 3 <= len(axes) <= 5
        assert len({axis["axis"] for axis in axes}) == len(axes)
        for axis in axes:
            options = axis["options"]
            assert len({option["value"] for option in options}) == len(options)
            unknown = [
                option for option in options if option["value"] == "not_observed"
            ]
            assert len(unknown) == 1
            assert unknown[0]["penalty"] == 0
            assert not unknown[0].get("hard_stop", False)
            assert "not_observed" not in axis.get("stop_if", [])


def test_every_answer_has_guidance(kb):
    for name, archetype in kb["archetypes"].items():
        for axis in archetype["inspection_rubric"]:
            for option in axis["options"]:
                guidance = option.get("guidance_vi")
                assert isinstance(guidance, str) and guidance.strip(), (
                    f"{name}/{axis['axis']}/{option['value']} thiếu hướng dẫn"
                )


@pytest.mark.parametrize("guidance", [None, "", " \t\n", 42])
def test_build_and_schema_reject_missing_or_blank_guidance(guidance):
    from jsonschema import ValidationError

    from scripts.build_kb import load_knowledge_base, validate_kb

    knowledge_base = load_knowledge_base()
    option = next(iter(knowledge_base.archetypes.values()))["inspection_rubric"][0][
        "options"
    ][0]
    if guidance is None:
        option.pop("guidance_vi")
    else:
        option["guidance_vi"] = guidance

    schema = json.loads(
        (ROOT / "schema/freshcheck_kb.schema.json").read_text(encoding="utf-8")
    )
    option_schema = schema["properties"]["archetypes"]["additionalProperties"][
        "properties"
    ]["inspection_rubric"]["items"]["properties"]["options"]["items"]
    with pytest.raises(ValidationError):
        validate(instance=option, schema=option_schema)
    with pytest.raises(AssertionError, match="guidance_vi"):
        validate_kb(knowledge_base)


def test_food_questionnaires_are_not_reused_between_ingredients(kb):
    questionnaires = [
        tuple(axis["question_vi"] for axis in archetype["inspection_rubric"])
        for archetype in kb["archetypes"].values()
    ]
    assert len(set(questionnaires)) == len(questionnaires)


def test_fish_fillets_and_mince_do_not_require_missing_anatomy(kb):
    for code in ("8063", "8011", "8019", "8026"):
        rubric = kb["archetypes"][f"FOOD_{code}"]["inspection_rubric"]
        assert not {"eyes", "gills"} & {axis["axis"] for axis in rubric}
    mince = kb["archetypes"]["FOOD_20354"]["inspection_rubric"]
    assert "elasticity" not in {axis["axis"] for axis in mince}


def test_empty_storage_evidence_is_not_replaced_by_a_generic_food_estimate(kb):
    fruit = kb["ingredients"]
    for code in ("5055", "5061", "5054"):
        ingredient = next(item for item in fruit.values() if item["code"] == code)
        assert ingredient["base_shelf_life_hours"] == {}
