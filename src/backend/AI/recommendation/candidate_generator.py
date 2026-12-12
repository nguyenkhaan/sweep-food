"""Inverted index candidate generator for sub-millisecond recipe retrieval.

Indexes non-staple ingredients across recipes to rapidly retrieve
promising candidate recipes matching pantry items.
"""

from __future__ import annotations

from collections import defaultdict
from itertools import islice
from typing import Any

from AI.catalog.master_index import get_effective_codes
from AI.ingredient_names import extract_pantry_name_aliases


def is_pantry_match(
    ing_code: str,
    ing_name: str,
    pantry_codes: set[str],
    pantry_names: set[str],
) -> tuple[bool, str]:
    """Check dictionary-first matching: 1. Exact code, 2. Surface text alias."""
    c = str(ing_code or "").strip().replace(".0", "")
    n = (ing_name or "").strip().lower()

    if c and c in pantry_codes:
        return True, "exact_code"

    if n:
        name_aliases = extract_pantry_name_aliases(n) | {n}
        if name_aliases & pantry_names:
            return True, "text_alias"

    return False, "missing"


class CandidateGenerator:
    """Inverted index indexer and retriever for candidate recipes."""

    def __init__(
        self,
        recipes: list[dict[str, Any]],
        ingredients: list[dict[str, Any]],
    ) -> None:
        self.recipes = {str(r["id"]): r for r in recipes if r.get("id")}
        self.recipe_ingredients: dict[str, list[dict[str, Any]]] = defaultdict(list)
        for ing in ingredients:
            r_id = str(ing.get("recipe_id") or "")
            if r_id:
                self.recipe_ingredients[r_id].append(ing)

        self.code_to_recipes: dict[str, set[str]] = defaultdict(set)
        self.name_to_recipes: dict[str, set[str]] = defaultdict(set)
        self.recipe_non_staples_count: dict[str, int] = defaultdict(int)
        # Per recipe: (code, name aliases, role) of each non-staple line. Catalog
        # lines are static, so their alias expansion is computed once here.
        self.recipe_non_staple_lines: dict[
            str, list[tuple[str, frozenset[str], str]]
        ] = {}

        self._build_index()

    def _build_index(self) -> None:
        for r_id, ing_list in self.recipe_ingredients.items():
            non_staple_count = 0
            lines: list[tuple[str, frozenset[str], str]] = []
            for ing in ing_list:
                code = (
                    str(ing.get("master_ingredient_code") or "")
                    .strip()
                    .replace(".0", "")
                )
                name = (ing.get("cleaned_name") or "").strip().lower()
                role = (ing.get("ingredient_role") or "core").strip().lower()

                if role not in ("seasoning", "garnish", "accompaniment"):
                    non_staple_count += 1
                    lines.append(
                        (code, frozenset(extract_pantry_name_aliases(name)), role)
                    )
                    if code:
                        self.code_to_recipes[code].add(r_id)
                    if name:
                        self.name_to_recipes[name].add(r_id)

            self.recipe_non_staples_count[r_id] = max(1, non_staple_count)
            self.recipe_non_staple_lines[r_id] = lines

    def retrieve_candidates(
        self,
        pantry_items: list[dict[str, Any]],
        top_n: int | None = 35,
    ) -> list[dict[str, Any]]:
        """Fast inverted index retrieval using non-staple ingredients."""
        pantry_codes: set[str] = set()
        pantry_names: set[str] = set()
        candidate_ids: set[str] = set()
        urgent_candidate_ids: set[str] = set()
        candidates_per_item: list[set[str]] = []

        expiring_codes: set[str] = set()
        expiring_names: set[str] = set()
        non_staple_items = [it for it in pantry_items if not it.get("is_staple", False)]
        if not non_staple_items:
            non_staple_items = pantry_items[:3]

        for item in non_staple_items:
            item_codes = get_effective_codes(item)
            item_aliases = extract_pantry_name_aliases(item.get("name") or "")
            pantry_codes.update(item_codes)
            pantry_names.update(item_aliases)

            matches: set[str] = set()
            for code in item_codes:
                matches.update(self.code_to_recipes.get(code, ()))
            for alias in item_aliases:
                matches.update(self.name_to_recipes.get(alias, ()))
            candidates_per_item.append(matches)
            candidate_ids.update(matches)
            hours = item.get("hours_to_expire")
            if hours is not None and 0 <= float(hours) <= 48.0:
                expiring_codes.update(item_codes)
                expiring_names.update(item_aliases)
                urgent_candidate_ids.update(matches)

        if not candidate_ids:
            return []

        scored: list[tuple[float, str]] = []
        score_map: dict[str, float] = {}
        for r_id in candidate_ids:
            r = self.recipes.get(r_id)
            if not r:
                continue

            total_req = self.recipe_non_staples_count.get(r_id, 1)

            overlap = 0
            core_overlap = 0
            rescues = False
            for c, ing_aliases, role in self.recipe_non_staple_lines.get(r_id, []):
                matched = (bool(c) and c in pantry_codes) or bool(
                    ing_aliases & pantry_names
                )
                if matched:
                    overlap += 1
                    if role == "core":
                        core_overlap += 1
                if (bool(c) and c in expiring_codes) or bool(
                    ing_aliases & expiring_names
                ):
                    rescues = True

            if overlap < 1:
                continue

            rough_score = (
                (overlap / total_req)
                + 0.25 * min(core_overlap, 1)
                + (0.5 if rescues else 0.0)
            )
            scored.append((rough_score, r_id))
            score_map[r_id] = rough_score

        scored.sort(key=lambda x: (-x[0], x[1]))
        if top_n is None:
            return [self.recipes[rid] for _, rid in scored]

        selected_ids: set[str] = set()
        for matches in candidates_per_item:
            selected_ids.update(
                islice((rid for _, rid in scored if rid in matches), 12)
            )

        for _, r_id in scored[:top_n]:
            selected_ids.add(r_id)

        sorted_urgent_ids = sorted(
            urgent_candidate_ids,
            key=lambda rid: (
                (0, -score_map[rid], rid) if rid in score_map else (1, 0.0, rid)
            ),
        )
        for r_id in sorted_urgent_ids:
            if len(selected_ids) >= top_n + 25:
                break
            if r_id in self.recipes:
                selected_ids.add(r_id)

        final_ids = sorted(
            [r_id for r_id in selected_ids if r_id in self.recipes],
            key=lambda rid: (
                (0, -score_map[rid], rid) if rid in score_map else (1, 0.0, rid)
            ),
        )
        return [self.recipes[r_id] for r_id in final_ids]
