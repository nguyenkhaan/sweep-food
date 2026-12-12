"""Authenticated FreshCheck sensory-question routes."""

import json
import os
import re
from pathlib import Path
from typing import Annotated
from uuid import UUID

from fastapi import APIRouter, Depends, Header, HTTPException, Request
from fastapi.responses import FileResponse

from src.middleware.auth_middleware import AuthenticatedUser, require_authentication
from src.module.freshness.freshness_dependency import (
    get_freshness_assessment_service,
    get_freshness_questions_service,
)
from src.module.freshness.freshness_dto import (
    FreshnessAssessmentRequestDTO,
    FreshnessAssessmentResponseDTO,
    FreshnessPreviewRequestDTO,
    FreshnessPreviewResponseDTO,
    FreshnessQuestionsResponseDTO,
)
from src.module.freshness.freshness_service import (
    FreshnessAssessmentService,
    FreshnessQuestionService,
)

freshness_router = APIRouter(prefix="/freshness", tags=["freshness"])


def _media() -> tuple[Path | None, dict[str, str]]:
    directory = os.environ.get("FRESHCHECK_MEDIA_DIR")
    if not directory:
        return None, {}
    root = Path(directory)
    try:
        data = json.loads((root / "webp_manifest.json").read_text(encoding="utf-8"))
        return root / "webp", data["images"]
    except (OSError, ValueError, KeyError, TypeError):
        return None, {}


@freshness_router.get("/images/{filename}", name="freshcheck_image")
async def get_freshcheck_image(filename: str) -> FileResponse:
    """Serve only filenames explicitly listed in the local media manifest."""
    root, images = _media()
    if (
        root is None
        or not re.fullmatch(r"[A-Za-z0-9_-]+\.webp", filename)
        or filename not in images.values()
        or not (root / filename).is_file()
    ):
        raise HTTPException(status_code=404)
    return FileResponse(root / filename, media_type="image/webp")


@freshness_router.get("/questions", response_model=FreshnessQuestionsResponseDTO)
async def get_freshness_questions(
    request: Request,
    master_ingredient_id: UUID,
    _user: Annotated[AuthenticatedUser, Depends(require_authentication)],
    service: Annotated[
        FreshnessQuestionService,
        Depends(get_freshness_questions_service),
    ],
) -> FreshnessQuestionsResponseDTO:
    """Return the active sensory rubric for one reviewed master ingredient mapping."""
    result = await service.questions(master_ingredient_id)
    root, images = _media()
    if root is None or not re.fullmatch(r"FOOD_\d+", result.archetype_id):
        return result
    code = result.archetype_id.removeprefix("FOOD_")
    questions = []
    for question in result.questions:
        options = []
        for option in question.options:
            filename = images.get(f"{code}/{question.axis}/{option.value}")
            if (
                isinstance(filename, str)
                and re.fullmatch(r"[A-Za-z0-9_-]+\.webp", filename)
                and (root / filename).is_file()
            ):
                option = option.model_copy(
                    update={
                        "image_url": str(
                            request.url_for("freshcheck_image", filename=filename)
                        )
                    }
                )
            options.append(option)
        questions.append(question.model_copy(update={"options": tuple(options)}))
    return result.model_copy(update={"questions": tuple(questions)})


@freshness_router.post("/previews", response_model=FreshnessPreviewResponseDTO)
async def post_freshness_preview(
    body: FreshnessPreviewRequestDTO,
    _user: Annotated[AuthenticatedUser, Depends(require_authentication)],
    service: Annotated[
        FreshnessQuestionService,
        Depends(get_freshness_questions_service),
    ],
) -> FreshnessPreviewResponseDTO:
    """Estimate an expiry for an unsaved ingredient; nothing is persisted."""
    return await service.preview(body)


@freshness_router.post(
    "/batches/{batch_id}/assessment",
    response_model=FreshnessAssessmentResponseDTO,
)
async def post_freshness_assessment(
    batch_id: UUID,
    body: FreshnessAssessmentRequestDTO,
    user: Annotated[AuthenticatedUser, Depends(require_authentication)],
    service: Annotated[
        FreshnessAssessmentService,
        Depends(get_freshness_assessment_service),
    ],
    idempotency_key: Annotated[
        str,
        Header(alias="Idempotency-Key", min_length=1, max_length=255),
    ],
) -> FreshnessAssessmentResponseDTO:
    """Persist one safe FreshCheck expiry decision and its idempotent audit."""
    return await service.assess_batch(user.user_id, batch_id, body, idempotency_key)
