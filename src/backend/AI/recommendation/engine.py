"""Pure, typed, testable RecommendationEngine for SweepFood AI."""

from __future__ import annotations

import logging
import time
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any, Literal
from uuid import UUID

from AI.catalog.master_index import merge_pantry_items, resolve_pantry_items
from AI.catalog.snapshot import CatalogSnapshot
from AI.recommendation.candidate_generator import CandidateGenerator
from AI.recommendation.culinary_adaptations import CulinaryAdaptation
from AI.recommendation.formatting import format_candidate_recommendation
from AI.recommendation.profile_reranker import compute_profile_adjustment
from AI.recommendation.ranking import (
    RankerInference,
    feasibility_rank_key,
    select_urgent_round_robin,
)
from AI.recommendation.restriction_decisions import safety_diagnostic
from AI.recommendation.scenario_rules import evaluate_candidate_restrictions

logger = logging.getLogger(__name__)


@dataclass(frozen=True)
class EngineTimings:
    total_ms: float
    candidate_ms: float
    ranker_ms: float

    def model_dump(self) -> dict[str, float]:
        return {
            "total_ms": self.total_ms,
            "candidate_ms": self.candidate_ms,
            "ranker_ms": self.ranker_ms,
        }


@dataclass(frozen=True)
class EngineIngredient:
    name: str
    code: str | None
    required_g: float
    display: str = ""
    is_staple: bool = False
    is_present: bool = False
    is_optional: bool = False

    def model_dump(self) -> dict[str, Any]:
        return {
            "name": self.name,
            "code": self.code,
            "required_g": self.required_g,
            "display": self.display,
            "is_staple": self.is_staple,
            "is_present": self.is_present,
            "is_optional": self.is_optional,
        }


@dataclass(frozen=True)
class EngineRankingFeatures:
    core_coverage: float
    core_missing_count: float
    secondary_coverage: float
    shopping_gap_items: float
    rescue_weight_g: float
    nutrition_confidence: float
    kcal_per_serving: float
    protein_per_serving: float
    prep_complexity: float

    def model_dump(self) -> dict[str, float]:
        return {
            "core_coverage": self.core_coverage,
            "core_missing_count": self.core_missing_count,
            "secondary_coverage": self.secondary_coverage,
            "shopping_gap_items": self.shopping_gap_items,
            "rescue_weight_g": self.rescue_weight_g,
            "nutrition_confidence": self.nutrition_confidence,
            "kcal_per_serving": self.kcal_per_serving,
            "protein_per_serving": self.protein_per_serving,
            "prep_complexity": self.prep_complexity,
        }


@dataclass(frozen=True)
class EngineRescuedItem:
    """An urgent pantry item a recipe uses, with the grams the recipe needs of it."""

    name: str
    required_g: float


@dataclass(frozen=True)
class EngineRecommendation:
    id: UUID
    name: str
    rank_score: float
    ranking_features: EngineRankingFeatures
    matched_ingredients: list[EngineIngredient]
    missing_ingredients: list[EngineIngredient]
    optional_ingredients: list[EngineIngredient]
    rescued_items: list[str]
    status_badge: str
    rescued_requirements: list[EngineRescuedItem] = field(default_factory=list)
    staple_ingredients: list[EngineIngredient] = field(default_factory=list)
    servings: int = 4
    calories_total: float | None = None
    calories_per_serving: float | None = None
    protein_g: float | None = None
    fat_g: float | None = None
    carbs_g: float | None = None
    fit_reasons: list[str] = field(default_factory=list)
    adaptations: list[CulinaryAdaptation] = field(default_factory=list)
    personalization_tier: Literal["FIT", "ADAPTABLE"] = "FIT"
    explanation: str = ""


@dataclass(frozen=True)
class EngineResult:
    status: Literal["success", "empty"]
    contract_version: str
    model_version: str
    catalog_revision: str
    ranker_model: str
    timings: EngineTimings
    recommendations: list[EngineRecommendation]
    message: str = ""
    safety_diagnostic: dict[str, Any] | None = None
    empty_reason: Literal["no_candidates", "filtered"] | None = None


class RecommendationEngine:
    """Core recommendation pipeline: pantry resolve -> retrieval -> filters -> rank -> format."""

    def __init__(
        self,
        snapshot: CatalogSnapshot,
        model_path: str | Path | None = None,
    ) -> None:
        self.snapshot = snapshot
        self.candidate_generator = CandidateGenerator(
            snapshot.recipes,
            snapshot.ingredients,
        )
        self.ranker = RankerInference(model_path=model_path)
        self.categories_map: dict[str, str] = {
            code: str(m.get("category_vi") or "")
            for code, m in snapshot.master_by_code.items()
        }

    def recommend(
        self,
        request: Any,
        *,
        profile_context: dict[str, Any] | None = None,
    ) -> EngineResult:
        """Run candidate retrieval, scenario filters, ranker scoring, and tiered selection."""
        t0 = time.perf_counter()

        if hasattr(request, "model_dump"):
            req_dict = request.model_dump()
        elif isinstance(request, dict):
            req_dict = request
        else:
            req_dict = {}

        raw_items: list[dict[str, Any]] = req_dict.get("items", [])
        household_size = float(req_dict.get("household_size") or 4.0)
        scenario_type = str(req_dict.get("scenario_type") or "custom")

        resolved_items = resolve_pantry_items(
            merge_pantry_items(raw_items),
            self.snapshot.master_alias_index,
        )
        pantry_dict: dict[str, Any] = {
            "pantry_id": "live_user_query",
            "scenario_type": scenario_type,
            "items": resolved_items,
            "household_size": household_size,
        }

        # 1. Candidate Retrieval via Inverted Index
        t_cand_start = time.perf_counter()
        excluded_id = req_dict.get("alternative_to_recipe_id")
        excluded_id = str(excluded_id) if excluded_id is not None else None
        raw_candidates = self.candidate_generator.retrieve_candidates(
            pantry_dict["items"],
            top_n=None if excluded_id is not None else 35,
        )
        cand_time_ms = round((time.perf_counter() - t_cand_start) * 1000, 2)

        if not raw_candidates:
            total_time_ms = round((time.perf_counter() - t0) * 1000, 2)
            return EngineResult(
                status="empty",
                contract_version="2",
                model_version=self.ranker.model_version_string,
                catalog_revision=self.snapshot.revision,
                ranker_model=self.ranker.ranker_model_name,
                timings=EngineTimings(
                    total_ms=total_time_ms,
                    candidate_ms=cand_time_ms,
                    ranker_ms=0.0,
                ),
                recommendations=[],
                empty_reason="no_candidates",
                message="Không tìm thấy món ăn phù hợp với nguyên liệu hiện tại. Thử thêm thịt, cá hoặc rau nhé!",
            )

        # 2. Hard Constraint Filtering & 3-Tier Adaptation Layer
        filtered_candidates: list[dict[str, Any]] = []
        adaptations_by_id: dict[str, list[CulinaryAdaptation]] = {}
        tiers_by_id: dict[str, Literal["FIT", "ADAPTABLE"]] = {}
        blocked_diagnostic = None
        evaluated_candidates = False
        seen_ids: set[str] = set()
        for phase in range(2):
            if phase:
                # The alternative path retrieved every candidate in phase 0.
                if len(filtered_candidates) >= 7 or excluded_id is not None:
                    break
                raw_candidates = self.candidate_generator.retrieve_candidates(
                    pantry_dict["items"], top_n=None,
                )
            for cand in raw_candidates:
                r_id = str(cand["id"])
                if r_id == excluded_id or r_id in seen_ids:
                    continue
                seen_ids.add(r_id)
                evaluated_candidates = True
                r_ings = self.snapshot.ingredients_by_recipe.get(r_id, [])
                ok, decisions, adaptations, tier = evaluate_candidate_restrictions(
                    cand, r_ings, self.categories_map, req_dict
                )
                if ok:
                    filtered_candidates.append(cand)
                    adaptations_by_id[r_id] = adaptations
                    tiers_by_id[r_id] = tier
                    if (phase and len(filtered_candidates) >= 7) or (
                        excluded_id is not None and len(filtered_candidates) >= 35
                    ):
                        break
                elif decisions and blocked_diagnostic is None:
                    blocked_diagnostic = safety_diagnostic(r_id, decisions)

        if not filtered_candidates:
            total_time_ms = round((time.perf_counter() - t0) * 1000, 2)
            return EngineResult(
                status="empty",
                contract_version="2",
                model_version=self.ranker.model_version_string,
                catalog_revision=self.snapshot.revision,
                ranker_model=self.ranker.ranker_model_name,
                timings=EngineTimings(
                    total_ms=total_time_ms,
                    candidate_ms=cand_time_ms,
                    ranker_ms=0.0,
                ),
                recommendations=[],
                empty_reason="filtered" if evaluated_candidates else "no_candidates",
                safety_diagnostic=blocked_diagnostic,
                message="Không tìm thấy món ăn phù hợp với yêu cầu dinh dưỡng và nguyên liệu hiện tại.",
            )

        # 3. Model Scoring (LightGBM or Domain Heuristic Fallback)
        t_rank_start = time.perf_counter()
        scores, features_list = self.ranker.score_candidates(
            pantry_dict,
            filtered_candidates,
            self.snapshot.ingredients_by_recipe,
        )
        rank_time_ms = round((time.perf_counter() - t_rank_start) * 1000, 2)

        # 4. Format, Apply Personalized Profile Re-ranking, and Rank Candidates
        diet = str(req_dict.get("diet") or "balanced").strip().lower()
        scored_candidates: list[dict[str, Any]] = []
        for cand, score, feats in zip(filtered_candidates, scores, features_list):
            r_id = str(cand["id"])
            full_rec = self.snapshot.recipes_by_id.get(r_id, cand)
            r_ings = self.snapshot.ingredients_by_recipe.get(r_id, [])
            formatted = format_candidate_recommendation(
                cand=cand,
                full_rec=full_rec,
                score=score,
                feats=feats,
                r_ings=r_ings,
                pantry_dict=pantry_dict,
                household_size=household_size,
            )
            cand_adaptations = adaptations_by_id.get(r_id, [])
            cand_tier = tiers_by_id.get(r_id, "FIT")
            delta_profile, fit_reasons = compute_profile_adjustment(
                full_rec,
                r_ings,
                self.categories_map,
                diet=diet,
                profile_ctx=profile_context,
                adaptations=cand_adaptations,
                missing_count=len(formatted.get("missing_ingredients", [])),
                rescued_items=[str(x) for x in formatted.get("rescued_items", [])],
            )
            adjusted_score = float(score) + delta_profile
            formatted["score"] = adjusted_score
            formatted["rank_score"] = adjusted_score
            formatted["fit_reasons"] = fit_reasons
            formatted["adaptations"] = cand_adaptations
            formatted["personalization_tier"] = cand_tier
            formatted["explanation"] = (
                " · ".join(fit_reasons)
                if fit_reasons
                else "Xếp hạng theo nguyên liệu sẵn có, hạn dùng và mục tiêu dinh dưỡng."
            )
            scored_candidates.append(formatted)

        # Feasibility-First Tiered Sorting
        scored_candidates.sort(key=feasibility_rank_key)

        # Multi-Urgent Round-Robin Diversity Selection
        top_candidates = select_urgent_round_robin(
            scored_candidates,
            pantry_dict["items"],
            top_k=7,
        )

        recommendations: list[EngineRecommendation] = []
        for cand in top_candidates:
            rec_id = UUID(str(cand["id"]))
            feats_dict = cand["ranking_features"]
            recommendations.append(
                EngineRecommendation(
                    id=rec_id,
                    name=str(cand["name"]),
                    rank_score=float(cand["rank_score"]),
                    ranking_features=EngineRankingFeatures(
                        core_coverage=float(feats_dict.get("core_coverage", 0.0)),
                        core_missing_count=float(
                            feats_dict.get("core_missing_count", 0.0)
                        ),
                        secondary_coverage=float(
                            feats_dict.get("secondary_coverage", 0.0)
                        ),
                        shopping_gap_items=float(
                            feats_dict.get("shopping_gap_items", 0.0)
                        ),
                        rescue_weight_g=float(feats_dict.get("rescue_weight_g", 0.0)),
                        nutrition_confidence=float(
                            feats_dict.get("nutrition_confidence", 0.0)
                        ),
                        kcal_per_serving=float(feats_dict.get("kcal_per_serving", 0.0)),
                        protein_per_serving=float(
                            feats_dict.get("protein_per_serving", 0.0)
                        ),
                        prep_complexity=float(feats_dict.get("prep_complexity", 0.0)),
                    ),
                    matched_ingredients=[
                        EngineIngredient(
                            name=str(ing["name"]),
                            code=str(ing["code"]) if ing.get("code") else None,
                            required_g=float(ing.get("required_g", 0.0)),
                            display=str(ing.get("display") or ""),
                            is_staple=bool(ing.get("is_staple")),
                            is_present=bool(ing.get("is_present")),
                            is_optional=bool(ing.get("is_optional")),
                        )
                        for ing in cand.get("matched_ingredients", [])
                    ],
                    missing_ingredients=[
                        EngineIngredient(
                            name=str(ing["name"]),
                            code=str(ing["code"]) if ing.get("code") else None,
                            required_g=float(ing.get("required_g", 0.0)),
                            display=str(ing.get("display") or ""),
                            is_staple=bool(ing.get("is_staple")),
                            is_present=bool(ing.get("is_present")),
                            is_optional=bool(ing.get("is_optional")),
                        )
                        for ing in cand.get("missing_ingredients", [])
                    ],
                    optional_ingredients=[
                        EngineIngredient(
                            name=str(ing["name"]),
                            code=str(ing["code"]) if ing.get("code") else None,
                            required_g=float(ing.get("required_g", 0.0)),
                            display=str(ing.get("display") or ""),
                            is_staple=bool(ing.get("is_staple")),
                            is_present=bool(ing.get("is_present")),
                            is_optional=bool(ing.get("is_optional")),
                        )
                        for ing in cand.get("optional_ingredients", [])
                    ],
                    staple_ingredients=[
                        EngineIngredient(
                            name=str(ing["name"]),
                            code=str(ing["code"]) if ing.get("code") else None,
                            required_g=float(ing.get("required_g", 0.0)),
                            display=str(ing.get("display") or ""),
                            is_staple=bool(ing.get("is_staple")),
                            is_present=bool(ing.get("is_present")),
                        )
                        for ing in cand.get("staple_ingredients", [])
                    ],
                    servings=int(cand["servings"]),
                    calories_total=cand["calories_total"],
                    calories_per_serving=cand["calories_per_serving"],
                    protein_g=cand["protein_g"],
                    fat_g=cand["fat_g"],
                    carbs_g=cand["carbs_g"],
                    rescued_items=[str(x) for x in cand.get("rescued_items", [])],
                    status_badge=str(cand.get("status_badge", "shopping")),
                    rescued_requirements=[
                        EngineRescuedItem(
                            name=str(item["name"]),
                            required_g=float(item.get("required_g", 0.0)),
                        )
                        for item in cand.get("rescued_requirements", [])
                    ],
                    fit_reasons=list(cand.get("fit_reasons", [])),
                    adaptations=list(cand.get("adaptations", [])),
                    personalization_tier=cand.get("personalization_tier", "FIT"),
                    explanation=str(cand.get("explanation") or ""),
                )
            )

        total_time_ms = round((time.perf_counter() - t0) * 1000, 2)

        return EngineResult(
            status="success",
            contract_version="2",
            model_version=self.ranker.model_version_string,
            catalog_revision=self.snapshot.revision,
            ranker_model=self.ranker.ranker_model_name,
            timings=EngineTimings(
                total_ms=total_time_ms,
                candidate_ms=cand_time_ms,
                ranker_ms=rank_time_ms,
            ),
            recommendations=recommendations,
        )
