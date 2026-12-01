# Kế hoạch triển khai backend: Chụp nguyên liệu (việc 1.3 và 1.4)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Bộ lọc ảnh nhận thêm loại `ingredients_photo`, và endpoint `POST /extractions/photo/ingredients` trả `line_items` đúng contract.

**Architecture:** Mở rộng `OpenAIImageGuard` với tập loại ảnh được nhận theo từng endpoint. Thêm recognizer mới (mẫu theo `OpenAIVisionOCR`) để gọi model thị giác, một hàm thuần để gộp, sắp xếp, cắt danh sách và tính warning/status, rồi nối qua `AIExtractionService` → `ExtractionService` → route như luồng hóa đơn.

**Tech Stack:** Python 3.11, FastAPI, Pydantic v2, httpx, pytest + anyio, uv.

**Spec:** `docs/designs/ingredient-photo-backend.md`; contract: `docs/api-contract.md` mục 8, phần `POST /extractions/photo/ingredients`. Đọc cả hai trước khi bắt đầu.

## Global Constraints

- Cập nhật checklist ngay khi từng bước được hoàn thành và kiểm chứng, để phản ánh đúng tiến độ.
- Mọi lệnh chạy trong `src/backend`. Test: `uv run pytest`. Lint: `uv run ruff check . && uv run ruff format --check .`. Kiểu: `uv run mypy --strict AI src`.
- Tuân thủ `src/backend/AGENT.md`: annotate kiểu đầy đủ, không `except Exception`, tránh `Any` trong code mới.
- Không test nào gọi mạng thật; dùng `httpx.MockTransport` hoặc stub.
- Không sửa `docs/api-contract.md`. Nếu buộc phải lệch contract, dừng lại và hỏi.
- `provider = "SWEEP_FOOD_AI"`, `raw_text = ""`, `confidence = {}`, `persisted = false`.
- Tiền tố `detail` khi bộ lọc chặn: `"Image is not an ingredients photo: "`.
- Tối đa `MAX_PHOTO_LINE_ITEMS = 30` dòng.
- Thứ tự warning cố định: `NO_ITEMS_EXTRACTED`, `ITEMS_IN_OPAQUE_CONTAINERS`, `LOW_CONFIDENCE_ITEMS`, `UNMATCHED_ITEMS`, `ITEMS_TRUNCATED`.
- Định dạng JSON đầu ra của prompt là cố định (việc 1.2 chỉ sửa câu chữ). Test kiểm tra phần parse, không kiểm tra câu chữ của prompt.
- Không commit `.env` hay API key.
- Ảnh thật để trong `image-evals/` ở gốc repo (đã bị git bỏ qua): `ingredient-photos/` (tủ lạnh, khay đồ) và `guard-negatives/` (`label_*`, `invoice_*`, `other_*`). Không viết cứng đường dẫn này trong code; không chép ảnh vào repo. Làm trong git worktree thì thư mục này không có, dùng đường dẫn tuyệt đối tới bản checkout chính.

## Review Focus

- **Tên trùng khác dạng Unicode hoặc hoa thường** ("Trứng gà" và "trứng gà", NFC và NFD): phải gộp thành một dòng. Test ở Task 5 (`test_merge_normalizes_unicode_and_case`).
- **Ảnh HEIC từ iPhone** không nằm trong `EXTRACTION_ALLOWED_IMAGE_TYPES`: phải trả 422 rõ ràng, không 500. Test ở Task 6 (`test_photo_ingredients_rejects_heic`).
- **Model trả `category` viết hoa hoặc có khoảng trắng** (`" INGREDIENTS_PHOTO "`): vẫn được nhận. Test ở Task 1 (`test_parse_verdict_normalizes_category`).
- **Gộp hai dòng cùng món nhưng khác đơn vị** (6 `PIECE` và 1 `PACK`): giữ số và đơn vị của dòng đầu, không cộng sai. Test ở Task 5 (`test_merge_keeps_first_quantity_when_units_differ`).
- **Model trả `items: []` kèm `has_opaque_containers: true`**: 200, `FAILED`, warnings `["NO_ITEMS_EXTRACTED", "ITEMS_IN_OPAQUE_CONTAINERS"]`. Test ở Task 5 (`test_empty_with_opaque_containers`).

---

### Task 1: Bộ lọc ảnh nhận `ingredients_photo` (việc 1.3)

**Files:**

- Modify: `AI/extraction/ocr/image_guard.py`
- Modify: `AI/extraction/service.py` (chỗ dùng `verdict.accepted`)
- Modify: `AI/errors.py` (docstring `ImageNotSupportedError`)
- Test: `src/test/test_extractions.py`

**Interfaces:**

- Produces:
  - `ImageCategory.INGREDIENTS_PHOTO = "ingredients_photo"`
  - `OCR_ACCEPTED: Final[frozenset[ImageCategory]] = frozenset({FOOD_LABEL, INVOICE})`
  - `INGREDIENTS_PHOTO_ACCEPTED: Final[frozenset[ImageCategory]] = frozenset({INGREDIENTS_PHOTO, FOOD_LABEL})`
  - `GuardVerdict.is_accepted_by(self, allowed: frozenset[ImageCategory]) -> bool`
  - Property `GuardVerdict.accepted` bị **xóa**.
  - Stub test `IngredientsPhotoGuard` (trả `GuardVerdict(ImageCategory.INGREDIENTS_PHOTO, 0.95, "")`) trong `test_extractions.py`.

- [X] **Step 1: Viết test hỏng**

Thay `test_image_guard_accepts_only_labels_and_invoices` bằng:

```python
@pytest.mark.anyio
@pytest.mark.parametrize(
    ("category", "ocr", "photo"),
    [
        ("food_label", True, True),
        ("invoice", True, False),
        ("ingredients_photo", False, True),
        ("other", False, False),
    ],
)
async def test_image_guard_acceptance_per_endpoint(category: str, ocr: bool, photo: bool) -> None:
    guard, client = _guard_with_reply(json.dumps({"category": category, "confidence": 0.9, "reason": "r"}))
    try:
        verdict = await guard.classify(_png_bytes())
    finally:
        await client.aclose()
    assert verdict.is_accepted_by(OCR_ACCEPTED) is ocr
    assert verdict.is_accepted_by(INGREDIENTS_PHOTO_ACCEPTED) is photo
```

Thêm:

- `test_guard_prompt_lists_ingredients_photo`: `assert '"ingredients_photo"' in GUARD_PROMPT`.
- `test_parse_verdict_normalizes_category`: reply `{"category": " INGREDIENTS_PHOTO ", ...}` → `verdict.category is ImageCategory.INGREDIENTS_PHOTO`.
- `test_ocr_routes_reject_ingredients_photo`: tham số hóa `path` ∈ `["label", "invoice"]`, dựng giống `test_rejected_image_returns_422_and_never_calls_ocr` nhưng dùng `IngredientsPhotoGuard`; kỳ vọng `status_code == 422` và `ocr_calls == []`.

- [X] **Step 2: Chạy để thấy hỏng**

Run: `uv run pytest src/test/test_extractions.py -k "guard or ingredients_photo" -v`
Expected: FAIL (`ImportError` cho `OCR_ACCEPTED`, hoặc `AttributeError: is_accepted_by`).

- [X] **Step 3: Cài đặt**

- Thêm enum, hai hằng, `is_accepted_by`; xóa `accepted`.
- Viết lại `GUARD_PROMPT` theo mục 4.1 ý 4 của spec: bốn loại, định nghĩa `ingredients_photo` (trong tủ lạnh/ngăn đá, khay/rổ/túi đồ chợ, nguyên liệu sống bày trên bàn hoặc bệ bếp); một gói thực phẩm chụp gần là `food_label`; món đã nấu, tủ trống là `other`; giữ "if in doubt choose other"; dòng JSON trả về liệt kê đủ bốn giá trị.
- `process_receipt_input`: `if not verdict.is_accepted_by(OCR_ACCEPTED):`.
- Grep `\.accepted\b` trong `AI` và `src`; không còn chỗ nào dùng.

- [X] **Step 4: Chạy lại test**

Run: `uv run pytest src/test/test_extractions.py -v`
Expected: PASS toàn bộ file (kể cả test cũ của label và invoice).

- [X] **Step 5: Commit**

```bash
git add AI/extraction/ocr/image_guard.py AI/extraction/service.py AI/errors.py src/test/test_extractions.py
git commit -m "feat(extraction): add ingredients_photo guard category with per-endpoint acceptance"
```

---

### Task 2: Script kiểm tra bộ lọc bằng ảnh thật (việc 1.3)

**Files:**

- Create: `scripts/check_image_guard.py`
- Test: `src/test/test_check_image_guard.py`

**Interfaces:**

- Consumes: `OpenAIImageGuard.classify(image_bytes) -> GuardVerdict` (Task 1).
- Produces:
  - `collect_image_paths(inputs: Sequence[Path]) -> list[Path]`: nhận file hoặc thư mục, chỉ giữ đuôi `.jpg`, `.jpeg`, `.png`, `.webp` (không phân biệt hoa thường), sắp xếp theo tên.
  - `format_verdict_table(rows: Sequence[tuple[str, GuardVerdict]]) -> str`: bảng Markdown `| file | category | confidence | reason |`, confidence 2 chữ số thập phân.
  - `main(argv: Sequence[str] | None = None) -> int`: `python -m scripts.check_image_guard <path>...`; thiếu `OPENAI_API_KEY` thì in lỗi và trả `2`.

- [X] **Step 1: Viết test hỏng**

- `test_collect_image_paths_filters_and_sorts`: tạo trong `tmp_path` các file `b.JPG`, `a.png`, `note.txt`, thư mục con `sub/c.webp`; truyền `[tmp_path]` → kết quả `[a.png, b.JPG, sub/c.webp]` (so tên tương đối). Không đệ quy cũng được, nhưng phải chốt một hành vi và test đúng hành vi đó.
- `test_format_verdict_table`: một dòng `("fridge.jpg", GuardVerdict(ImageCategory.INGREDIENTS_PHOTO, 0.9, "Tủ lạnh"))` → chuỗi chứa `| fridge.jpg | ingredients_photo | 0.90 | Tủ lạnh |`.

- [X] **Step 2: Chạy để thấy hỏng**

Run: `uv run pytest src/test/test_check_image_guard.py -v`
Expected: FAIL (`ModuleNotFoundError`).

- [X] **Step 3: Cài đặt** ba hàm trên; `main` gọi guard tuần tự bằng `asyncio.run`, đóng guard bằng `aclose()` trong `finally`.
- [X] **Step 4: Chạy lại test**

Run: `uv run pytest src/test/test_check_image_guard.py -v`
Expected: PASS.

- [X] **Step 5: Chạy thử bằng ảnh thật (thủ công, cần key)**

Người dùng chạy lại với bộ ảnh cập nhật: 46/46 ảnh được phân loại đúng theo nhóm tên tệp — `ingredients_photo` 33/33 (crowded 10/10, single 11/11, tidy 12/12), `food_label` 3/3, `invoice` 4/4, `other` 6/6. Lần chạy sau đã bao gồm `tidy_12.jpeg` và thay thế kết quả đối chứng trước đó.

Run: `uv run python -m scripts.check_image_guard ../../image-evals/ingredient-photos ../../image-evals/guard-negatives`
Expected: mọi ảnh trong `ingredient-photos/` (ít nhất 5) → `ingredients_photo`; trong `guard-negatives/`: `label_*` (ít nhất 3) → `food_label`, `invoice_*` (ít nhất 2) → `invoice`, `other_*` (ít nhất 3, người/cảnh/món đã nấu) → `other`. Dán bảng vào mô tả PR. Nếu ảnh nào sai, sửa `GUARD_PROMPT`, chạy lại Task 1 Step 4, rồi chạy lại bước này. Chưa có ảnh thì ghi rõ "chưa kiểm tra bằng ảnh thật" trong PR.

- [X] **Step 6: Commit** (script và test: `3b02d99`)

```bash
git add scripts/check_image_guard.py src/test/test_check_image_guard.py
git commit -m "feat(scripts): add manual image guard check script"
```

---

### Task 3: Cấu hình và recognizer ảnh nguyên liệu (việc 1.4)

**Files:**

- Modify: `src/core/setting.py`, `.env.example`
- Create: `AI/extraction/photo/__init__.py`, `AI/extraction/photo/ingredient_photo_recognizer.py`
- Test: `src/test/test_ingredient_photo_recognizer.py`

**Interfaces:**

- Produces:
  - Setting `OPENAI_INGREDIENT_PHOTO_MODEL: Final[str]` (mặc định = giá trị `OPENAI_OCR_MODEL`), `INGREDIENT_PHOTO_MAX_DIM: Final[int]` (mặc định `1280`, dùng `get_positive_int_env`). Thêm cả hai vào `.env.example` kèm chú thích "việc 1.2 sẽ chốt".
  - `class PhotoConfidence(str, Enum)`: `HIGH`, `MEDIUM`, `LOW`; thứ tự xếp hạng `HIGH < MEDIUM < LOW` qua hằng `CONFIDENCE_RANK: Final[dict[PhotoConfidence, int]] = {HIGH: 0, MEDIUM: 1, LOW: 2}`.
  - `class PhotoUnit(str, Enum)`: `PIECE`, `PACK`.
  - `@dataclass(frozen=True) class RecognizedItem: name: str; quantity: float | None; unit: PhotoUnit | None; confidence: PhotoConfidence; note: str | None`
  - `@dataclass(frozen=True) class RecognizedPhoto: items: list[RecognizedItem]; has_opaque_containers: bool`
  - `INGREDIENT_PHOTO_PROMPT: Final[str]`
  - `parse_recognized_photo(payload: object) -> RecognizedPhoto`
  - `class OpenAIIngredientPhotoRecognizer.__init__(*, api_key=None, base_url=None, model=None, timeout=None, max_dim: int | None = None, prompt: str | None = None, http_client=None, openai_client=None)`
  - `async def recognize(self, image_bytes: bytes) -> RecognizedPhoto`
  - `async def aclose(self) -> None`

- [X] **Step 1: Viết test hỏng cho phần parse**

- `test_parse_full_payload`: `{"items": [{"name": " Rau muống ", "quantity": None, "unit": None, "confidence": "high", "note": "ngăn dưới"}, {"name": "trứng gà", "quantity": 6, "unit": "PIECE", "confidence": "HIGH", "note": ""}], "has_opaque_containers": True}` → hai item; item 1 `name == "Rau muống"`, `confidence is PhotoConfidence.HIGH`; item 2 `quantity == 6`, `unit is PhotoUnit.PIECE`, `note is None`; `has_opaque_containers is True`.
- `test_parse_drops_invalid_items`: các phần tử `"x"`, `{"name": "a"}`, `{"name": "  "}` bị bỏ; còn lại 0 item.
- `test_parse_unknown_confidence_is_low`: `"confidence": "sure"` → `LOW`.
- `test_parse_quantity_requires_valid_unit`: `{"quantity": 3, "unit": "GRAM"}` → `quantity is None and unit is None`; `{"quantity": 0, "unit": "PIECE"}` → cả hai `None`; `{"quantity": 2.7, "unit": "PIECE"}` → `quantity == 2`; `{"quantity": float("inf"), "unit": "PACK"}` → cả hai `None`.
- `test_parse_note_truncated_to_120`: note dài 200 ký tự → `len(note) == 120`.
- `test_parse_non_object_raises`: `parse_recognized_photo([])` và `parse_recognized_photo({"items": "x"})` → `ExtractionBadResponseError`.
- `test_parse_non_bool_opaque_is_false`: `"has_opaque_containers": "yes"` → `False`.

- [X] **Step 2: Chạy để thấy hỏng**

Run: `uv run pytest src/test/test_ingredient_photo_recognizer.py -v`
Expected: FAIL (`ModuleNotFoundError`).

- [X] **Step 3: Cài đặt `parse_recognized_photo`, các enum, dataclass, và hai setting**
- [X] **Step 4: Viết test hỏng cho phần gọi model**

Dùng `httpx.MockTransport` ghi lại request:

- `test_recognize_sends_high_detail_and_json_format`: body request có `image_url.detail == "high"` và `response_format == {"type": "json_object"}`; kết quả parse đúng item trả về.
- `test_recognize_uses_configured_max_dim`: monkeypatch `encode_image_to_base64` trong module recognizer, ghi lại `max_dim`; dựng recognizer với `max_dim=720` → ghi nhận `720`; không truyền → bằng `INGREDIENT_PHOTO_MAX_DIM`.
- `test_recognize_uses_prompt_override`: `prompt="P"` → phần text trong message là `"P"`.
- `test_recognize_without_key_raises_unavailable`: `api_key=""` → `ExtractionUnavailableError`, transport không được gọi.

- [X] **Step 5: Cài đặt `OpenAIIngredientPhotoRecognizer`**

Theo mẫu `OpenAIVisionOCR.recognize_image_bytes`: encode bằng `asyncio.to_thread(encode_image_to_base64, image_bytes, max_dim=self.max_dim)`, `max_completion_tokens=2048`, `reasoning_effort=OPENAI_OCR_REASONING_EFFORT or None`. Dùng `create_raw_chat_completion` để lấy `usage`; log INFO một dòng `model, max_dim, prompt_tokens, completion_tokens, latency_ms, item_count` (không log ảnh hay tên món). Nội dung `INGREDIENT_PHOTO_PROMPT` theo mục 5.3 của spec (bản tạm), phải nêu đúng định dạng JSON `{"items": [{"name","quantity","unit","confidence","note"}], "has_opaque_containers": bool}`.

- [X] **Step 6: Chạy lại test**

Run: `uv run pytest src/test/test_ingredient_photo_recognizer.py -v`
Expected: PASS.

- [X] **Step 7: Commit** (`3d321f6`)

```bash
git add src/core/setting.py .env.example AI/extraction/photo src/test/test_ingredient_photo_recognizer.py
git commit -m "feat(extraction): add ingredient photo recognizer with configurable resolution"
```

---

### Task 4: `AIExtractionService.process_ingredients_photo` (việc 1.4)

**Files:**

- Modify: `AI/extraction/service.py`
- Test: `src/test/test_extractions.py`

**Interfaces:**

- Consumes: `INGREDIENTS_PHOTO_ACCEPTED` (Task 1); `OpenAIIngredientPhotoRecognizer`, `RecognizedPhoto`, `PhotoConfidence`, `PhotoUnit` (Task 3).
- Produces:
  - `@dataclass(frozen=True) class ProcessedPhotoItem: name: str; raw_name: str; code: str | None; quantity: float | None; unit: PhotoUnit | None; confidence: PhotoConfidence; note: str | None`
  - `@dataclass(frozen=True) class ProcessedPhoto: items: list[ProcessedPhotoItem]; has_opaque_containers: bool`
  - `AIExtractionService.__init__(..., ingredient_photo_recognizer: OpenAIIngredientPhotoRecognizer | None = None)`
  - `async def process_ingredients_photo(self, image_bytes: bytes) -> ProcessedPhoto`
  - `build_ai_extraction_service(..., ingredient_photo_recognizer=None)`; `close_ai_extraction_service()` đóng recognizer.

- [X] **Step 1: Viết test hỏng**

- `test_process_photo_rejected_never_calls_recognizer`: guard `RejectingGuard`; recognizer giả ghi số lần gọi → `ImageNotSupportedError`, số lần gọi `0`.
- `test_process_photo_rejects_invoice_category`: guard trả `INVOICE` → `ImageNotSupportedError`.
- `test_process_photo_accepts_food_label`: guard `AcceptingGuard` (trả `FOOD_LABEL`) → không lỗi.
- `test_process_photo_enriches_names`: recognizer giả trả item `"sữa tươi"`; `pantry_parser` giả với `enrich_item` trả `{"name": "Sữa tươi", "code": "10001"}` → item có `name == "Sữa tươi"`, `raw_name == "sữa tươi"`, `code == "10001"`, giữ nguyên `quantity`, `unit`, `confidence`, `note`; `has_opaque_containers` được chuyển tiếp.

- [X] **Step 2: Chạy để thấy hỏng**

Run: `uv run pytest src/test/test_extractions.py -k process_photo -v`
Expected: FAIL (`AttributeError: process_ingredients_photo`).

- [X] **Step 3: Cài đặt**

Guard → `ImageNotSupportedError(verdict.reason or "Image is not an ingredients photo.")` nếu không thuộc `INGREDIENTS_PHOTO_ACCEPTED`; recognizer; `enrich_item({"name": item.name})` cho từng món; `code` là `str(code)` nếu có, ngược lại `None`.

- [X] **Step 4: Chạy lại test**

Run: `uv run pytest src/test/test_extractions.py -v`
Expected: PASS.

- [X] **Step 5: Commit** (`ba34e53`)

```bash
git add AI/extraction/service.py src/test/test_extractions.py
git commit -m "feat(extraction): add guarded ingredient photo processing to AI service"
```

---

### Task 5: DTO và hậu xử lý danh sách món (việc 1.4)

**Files:**

- Modify: `src/module/extractions/extraction_dto.py`
- Create: `src/module/extractions/photo_line_items.py`
- Test: `src/test/test_photo_line_items.py`

**Interfaces:**

- Consumes: `ProcessedPhotoItem` (Task 4), `PhotoConfidence`, `PhotoUnit`, `CONFIDENCE_RANK` (Task 3).
- Produces:
  - DTO trong `extraction_dto.py` (đúng mục 5.6 của spec, dùng lại `PhotoConfidence`/`PhotoUnit` từ Task 3 thay vì khai báo enum mới): `IngredientPhotoLineItem`, `IngredientPhotoExtractionFields`, `IngredientPhotoExtractionResponse`. `IngredientPhotoLineItem` có `model_validator` bắt `quantity` và `unit` cùng có hoặc cùng `None`.
  - `MAX_PHOTO_LINE_ITEMS: Final = 30`
  - `@dataclass(frozen=True) class PhotoLineItemsResult: line_items: list[IngredientPhotoLineItem]; warnings: list[str]; status: ExtractionStatus`
  - `build_photo_line_items(items: Sequence[ProcessedPhotoItem], master_info: Mapping[str, tuple[UUID, str | None]], has_opaque_containers: bool) -> PhotoLineItemsResult`

Quy tắc của `build_photo_line_items` (theo mục 5.5 của spec): tra `master_info[code]` để lấy id và category → gộp (khóa: `master_ingredient_id` nếu có, ngược lại `unicodedata.normalize("NFC", name).casefold().strip()`) → sắp xếp ổn định theo `CONFIDENCE_RANK` → cắt 30 → warning theo thứ tự cố định → status.

- [X] **Step 1: Viết test hỏng**

Dựng helper `_item(name, code=None, qty=None, unit=None, conf=PhotoConfidence.HIGH, note=None)` trong file test.

- `test_matched_item_gets_id_and_category`: một item code `"10001"`, `master_info={"10001": (MILK_ID, "Sữa và sản phẩm chế biến")}` → dòng có id, category; `warnings == []`; `status is SUCCEEDED`.
- `test_unmatched_item_warns`: code `None` → `master_ingredient_id is None`, `warnings == ["UNMATCHED_ITEMS"]`, `status is PARTIAL`.
- `test_merge_same_master_sums_quantity_and_keeps_lowest_confidence`: "trứng gà" 6 `PIECE` `HIGH` và "trứng" 4 `PIECE` `LOW`, cùng code → 1 dòng, `quantity == 10`, `confidence is LOW`, `name` là của dòng đầu.
- `test_merge_keeps_first_quantity_when_units_differ`: 6 `PIECE` và 1 `PACK` cùng code → `quantity == 6`, `unit is PIECE`.
- `test_merge_normalizes_unicode_and_case`: `"Trứng gà"` (NFC) và `unicodedata.normalize("NFD", "trứng gà")`, cả hai không có code → 1 dòng.
- `test_merge_keeps_first_non_null_note`.
- `test_sorted_high_medium_low_stable`: đầu vào `LOW a, HIGH b, MEDIUM c, HIGH d` → thứ tự `b, d, c, a`.
- `test_truncates_to_30_keeps_high`: 35 món khác nhau, 5 `LOW` đứng đầu danh sách → còn 30 dòng, không còn dòng `LOW` nào bị giữ thay cho `HIGH`, warnings chứa `ITEMS_TRUNCATED`.
- `test_empty_with_opaque_containers`: `[]`, `True` → `status is FAILED`, `warnings == ["NO_ITEMS_EXTRACTED", "ITEMS_IN_OPAQUE_CONTAINERS"]`.
- `test_warning_order_is_fixed`: một dòng `LOW` không khớp, opaque, 31 món → `warnings == ["ITEMS_IN_OPAQUE_CONTAINERS", "LOW_CONFIDENCE_ITEMS", "UNMATCHED_ITEMS", "ITEMS_TRUNCATED"]`.
- `test_line_item_rejects_quantity_without_unit`: `IngredientPhotoLineItem(..., quantity=1, unit=None)` → `ValidationError`.
- `test_line_item_has_no_price_fields`: `"unit_price" not in IngredientPhotoLineItem.model_fields`.

- [X] **Step 2: Chạy để thấy hỏng**

Run: `uv run pytest src/test/test_photo_line_items.py -v`
Expected: FAIL (`ModuleNotFoundError`).

- [X] **Step 3: Cài đặt DTO và `build_photo_line_items`**
- [X] **Step 4: Chạy lại test**

Run: `uv run pytest src/test/test_photo_line_items.py -v`
Expected: PASS.

- [X] **Step 5: Commit**

```bash
git add src/module/extractions/extraction_dto.py src/module/extractions/photo_line_items.py src/test/test_photo_line_items.py
git commit -m "feat(extraction): add ingredient photo DTOs and line item post-processing"
```

---

### Task 6: `ExtractionService` và route `POST /extractions/photo/ingredients` (việc 1.4)

**Files:**

- Modify: `src/module/extractions/extraction_service.py`, `src/module/extractions/extraction_route.py`
- Test: `src/test/test_extractions.py`

**Interfaces:**

- Consumes: `process_ingredients_photo` (Task 4); `build_photo_line_items`, `IngredientPhotoExtractionResponse` (Task 5); `_validate_image`, `_master_info_by_code` có sẵn. `_master_info_by_code` nhận iterable dict có khóa `"code"`; truyền `[{"code": it.code} for it in processed.items]`.
- Produces:
  - `ExtractionService.extract_ingredients_photo(self, file: UploadFile) -> IngredientPhotoExtractionResponse`
  - Route `POST /extractions/photo/ingredients`, hàm `post_photo_ingredients`, `responses=EXTRACTION_VALIDATION_RESPONSES`, trường multipart `file`, bắt buộc `require_authentication`.

- [X] **Step 1: Viết test hỏng (qua `api_client`)**

Dựng AI service với `IngredientsPhotoGuard` và recognizer giả (hoặc `OpenAIIngredientPhotoRecognizer` với `MockTransport`), `make_extraction_service(...)`, override `require_authentication` như các test hiện có. Upload `("fridge.png", _png_bytes(), "image/png")`.

- `test_photo_ingredients_success_matches_contract`: model trả `"sữa tươi"` (khớp `FakeMasterSession` → `MILK_ID`) → 200; `body["provider"] == "SWEEP_FOOD_AI"`, `body["raw_text"] == ""`, `body["confidence"] == {}`, `body["persisted"] is False`; `body["fields"]["line_items"][0]["master_ingredient_id"] == str(MILK_ID)`; `set(line_item.keys()) == {"name","raw_name","master_ingredient_id","category","quantity","unit","confidence","note"}`.
- `test_photo_ingredients_rejected_image_returns_422`: guard `RejectingGuard` → 422; `detail.startswith("Image is not an ingredients photo: ")`; recognizer không được gọi.
- `test_photo_ingredients_empty_returns_failed_200`: model trả `items: []` → 200, `status == "FAILED"`, `warnings[0] == "NO_ITEMS_EXTRACTED"`.
- `test_photo_ingredients_rejects_heic`: upload content type `image/heic` → 422.
- `test_photo_ingredients_rejects_wrong_type`: `text/plain` → 422.
- `test_photo_ingredients_requires_auth`: không override auth → 401.

- [X] **Step 2: Chạy để thấy hỏng**

Run: `uv run pytest src/test/test_extractions.py -k photo_ingredients -v`
Expected: FAIL (404 vì chưa có route).

- [X] **Step 3: Cài đặt `extract_ingredients_photo` và route**

Bắt `ImageNotSupportedError` → `ExtractionValidationError("Image is not an ingredients photo: " + error.message)`. Không dùng `_process_image` (tiền tố của nó dành cho `ocr/*`). Log INFO `item_count` và `warnings`, không log tên món.

- [ ] **Step 4: Chạy toàn bộ kiểm tra**

Đã chạy: pytest 657 passed, 21 skipped; lint các tệp Task 6 đạt. Ruff toàn backend, format và mypy vẫn báo lỗi có sẵn ngoài phạm vi task, nên bước này chưa đạt đầy đủ.

Run: `uv run pytest -q && uv run ruff check . && uv run ruff format --check . && uv run mypy --strict AI src`
Expected: tất cả PASS, không lỗi lint hay kiểu.

- [ ] **Step 5: Gọi thử bằng ảnh thật (thủ công, cần key)**

Chưa chạy: người dùng sẽ tự kiểm tra ảnh thật; chưa có kết quả hoặc example để lưu.

Chạy server (`uv run main.py`), đăng nhập lấy token, rồi:

```bash
curl -X POST http://localhost:4000/api/extractions/photo/ingredients \
  -H "Authorization: Bearer <token>" -F "file=@../../image-evals/ingredient-photos/crowded_01.jpg;type=image/jpeg"
```

Expected: 200, JSON đúng contract. Thêm request này vào collection Postman của nhóm, lưu response làm example; nếu chưa có collection thì dán lệnh curl và response (đã bỏ dữ liệu nhạy cảm) vào mô tả PR.

- [X] **Step 6: Commit**

```bash
git add src/module/extractions/extraction_service.py src/module/extractions/extraction_route.py src/test/test_extractions.py
git commit -m "feat(extraction): add POST /extractions/photo/ingredients endpoint"
```

---

## Hoàn tất

- [ ] Rà lại checklist ở mục 7 của `docs/designs/ingredient-photo-backend.md`; mục nào chưa làm (ví dụ chưa kiểm tra bằng ảnh thật vì chưa có ảnh) ghi rõ trong mô tả PR.
- [ ] Không có thay đổi nào trong `docs/api-contract.md`.
