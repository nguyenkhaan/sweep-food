# Run the provisional source-labelled cases against the current bundle.
from __future__ import annotations

import hashlib
import json
import os
import subprocess
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parent


def main() -> int:
    fixture_path = ROOT / "candidate_cases.json"
    fixture = json.loads(fixture_path.read_text(encoding="utf-8"))
    measurement = json.loads(subprocess.check_output(
        [sys.executable, str(ROOT / "baseline.py")],
        encoding="utf-8",
        env={**os.environ, "PYTHONIOENCODING": "utf-8"},
    ))
    bundle = ROOT.parent / "src" / "backend" / "AI" / "data"
    for name, expected in measurement["bundle_sha256"].items():
        if hashlib.sha256((bundle / name).read_bytes()).hexdigest() != expected:
            raise RuntimeError(f"Bundle changed during measurement: {name}")
    recipes = json.loads((bundle / "catalog" / "recipes.json").read_text(encoding="utf-8"))
    recipe_ids = {str(recipe["id"]) for recipe in recipes}
    case_ids = [case["id"] for case in fixture["cases"]]
    if not case_ids or len(case_ids) != len(set(case_ids)):
        raise ValueError("Evaluation case IDs must be nonempty and unique")
    results = []
    for case in fixture["cases"]:
        pantry = measurement["cases"][case["pantry"]]
        recipe_id = case["recipe_id"]
        if recipe_id not in recipe_ids or case["label"] not in {"CONFLICT", "UNKNOWN"}:
            raise ValueError(f"Invalid recipe or label in {case['id']}")
        if recipe_id not in pantry["retrieved_recipe_ids"]:
            outcome = "NOT_RETRIEVED"
        elif recipe_id in pantry["profiles"][case["profile"]]["allowed_recipe_ids"]:
            outcome = "LEAKED"
        else:
            outcome = "BLOCKED"
        results.append({**case, "outcome": outcome})
    counts = Counter(result["outcome"] for result in results)
    print(json.dumps({
        "fixture_version": fixture["version"],
        "review_status": fixture["review_status"],
        "fixture_sha256": hashlib.sha256(fixture_path.read_bytes()).hexdigest(),
        "bundle_sha256": measurement["bundle_sha256"],
        "catalog_revision_label_unverified": measurement["catalog_revision_label_unverified"],
        "counts": dict(counts),
        "cases": results,
    }, ensure_ascii=False, sort_keys=True, indent=2))
    return 1 if counts["LEAKED"] else 0


if __name__ == "__main__":
    raise SystemExit(main())
