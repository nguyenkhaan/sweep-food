# Thiết kế backend: Chụp nguyên liệu (việc 1.3 và 1.4)

> Tài liệu giao việc cho agent thực hiện. Đọc hết trước khi sửa code.
> Contract là nguồn sự thật: `docs/api-contract.md`, mục 8, phần `POST /extractions/photo/ingredients`. Nếu thấy contract và tài liệu này lệch nhau, làm theo contract và báo lại.

## 1. Mục tiêu

Người dùng chụp tủ lạnh, khay đồ hoặc nguyên liệu bày trên bàn. Backend:

1. Lọc ảnh rẻ tiền trước (việc 1.3): chỉ cho qua ảnh nguyên liệu; ảnh người, cảnh, món đã nấu bị chặn.
2. Gọi model thị giác để liệt kê các món nhìn rõ, đưa từng tên qua smart parser để khớp catalog, trả `line_items` đúng contract (việc 1.4).

Không ghi kho. FE duyệt rồi gọi `POST /inventory/batches` từng dòng.

## 2. Phạm vi

**Trong phạm vi:** `image_guard.py`, recognizer mới cho ảnh nguyên liệu, `AIExtractionService`, `ExtractionService`, DTO, route, cấu hình, unit test, `.env.example`.

**Ngoài phạm vi:**

- Chọn độ phân giải cuối cùng và prompt cuối cùng: thuộc việc 1.2. Ở đây viết prompt tạm và để độ phân giải là cấu hình.
- Đổi hành vi của `ocr/label` và `ocr/invoice`, ngoài việc chặn ảnh `ingredients_photo`.
- Frontend (xem `docs/designs/ingredient-photo-frontend.md`).

## 2.5. Thứ tự thực hiện và liên hệ với việc 1.2

```text
Song song:  Khả An chụp bộ ảnh và ghi đáp án   ← bắt đầu ngay, không phụ thuộc code
            1.3 → 1.4 (backend)                 1.5 → 1.6 (frontend)
                       ↓
            1.2  chạy bộ ảnh ở 720px và 1280px → điền docs/eval/ingredient-photo-resolution.md
                       ↓
            cập nhật INGREDIENT_PHOTO_MAX_DIM và INGREDIENT_PHOTO_PROMPT trong code 1.4
                       ↓
            1.7  đo lại qua app bằng cùng bộ ảnh
```

- Việc 1.2 làm **sau** 1.4 và chỉ cần backend: script của 1.2 gọi thẳng `OpenAIIngredientPhotoRecognizer`, không cần chờ frontend. Thiết kế của 1.2: `docs/designs/ingredient-photo-prompt-eval.md`.
- Vì vậy ở 1.4, prompt là **bản tạm** và độ phân giải là **cấu hình**. Khi 1.2 xong, chỉ đổi giá trị `INGREDIENT_PHOTO_MAX_DIM` và hằng `INGREDIENT_PHOTO_PROMPT`; không đổi code khác.
- **Định dạng JSON đầu ra của prompt (mục 5.3) là cố định.** Việc 1.2 chỉ được sửa phần hướng dẫn cho model. Vì vậy test của 1.4 phải kiểm tra phần parse dựa trên định dạng này, không dựa trên câu chữ của prompt.
- Recognizer nên nhận `max_dim` và `prompt` qua tham số tùy chọn của constructor (mặc định lấy từ cấu hình), để script 1.2 dùng lại được mà không phải chép logic.

## 3. Hiện trạng code (đã kiểm tra)

| File | Vai trò hiện tại |
| :-- | :-- |
| `src/backend/AI/extraction/ocr/image_guard.py` | `OpenAIImageGuard.classify()` gửi ảnh 720px, `detail: low` tới `OPENAI_OCR_GUARD_MODEL` (mặc định `gpt-4o-mini`), trả `GuardVerdict(category, confidence, reason)`. `ImageCategory` có `food_label`, `invoice`, `other`. `GuardVerdict.accepted` = mọi loại khác `other`. |
| `src/backend/AI/extraction/service.py` | `AIExtractionService.process_receipt_input()` gọi guard, nếu `not verdict.accepted` thì ném `ImageNotSupportedError`, sau đó gọi `OpenAIVisionOCR` và `pantry_parser.enrich_item()`. Có singleton `get_ai_extraction_service()` và `close_ai_extraction_service()`. |
| `src/backend/AI/extraction/ocr/openai_vision_ocr.py` | Mẫu để viết recognizer mới: encode ảnh qua `encode_image_to_base64(max_dim=...)`, gọi `openai_client.create_chat_completion(... response_format={"type": "json_object"})`, parse JSON. `OCR_MAX_DIM = 720`. |
| `src/backend/AI/smart_parser/enrichment.py` | `enrich_item({"name": ...})` trả dict có `name` (tên chuẩn nếu khớp, nếu không thì `raw_name.capitalize()`), `code` (mã catalog hoặc `None`), `category`. |
| `src/backend/src/module/extractions/extraction_service.py` | `ExtractionService`: `_validate_image()` (loại và dung lượng file), `_process_image()` đổi `ImageNotSupportedError` thành `ExtractionValidationError` (→ 422), `_master_info_by_code()` đổi `code` thành `(master_ingredient_id, category_name)` bằng một query. `extract_ocr_invoice()` là mẫu gần nhất cho việc map `line_items`. |
| `src/backend/src/module/extractions/extraction_dto.py` | DTO Pydantic, mọi model có `extra="forbid"`. |
| `src/backend/src/module/extractions/extraction_route.py` | Route dưới prefix `/extractions`, dùng `EXTRACTION_VALIDATION_RESPONSES`, bắt `ExtractionValidationError` thành 422. |
| `src/backend/src/core/exceptions.py` | Map `ExtractionUnavailableError` → 503, `ExtractionTimeoutError` → 504, `ExtractionBadResponseError` → 502. |
| `src/backend/src/test/test_extractions.py` | Test hiện có cho guard, route, service; có stub `AcceptingGuard`, `RejectingGuard`, helper `_guard_with_reply()`, `_png_bytes()`, `make_extraction_service()`. |

Quy tắc code backend: `src/backend/AGENT.md` (ruff, mypy `--strict`, pylint, không dùng `Any` nếu tránh được, không `except Exception`).

## 4. Việc 1.3: bộ lọc ảnh

### 4.1. Thay đổi trong `image_guard.py`

1. Thêm `INGREDIENTS_PHOTO = "ingredients_photo"` vào `ImageCategory`.

2. Thêm các tập loại được nhận, đặt cạnh `ImageCategory`:

   ```python
   OCR_ACCEPTED: Final = frozenset({ImageCategory.FOOD_LABEL, ImageCategory.INVOICE})
   INGREDIENTS_PHOTO_ACCEPTED: Final = frozenset(
       {ImageCategory.INGREDIENTS_PHOTO, ImageCategory.FOOD_LABEL}
   )
   ```

3. Bỏ property `GuardVerdict.accepted`, thay bằng:

   ```python
   def is_accepted_by(self, allowed: frozenset[ImageCategory]) -> bool:
       return self.category in allowed
   ```

   Lý do: nếu giữ `accepted` như cũ, ảnh tủ lạnh sẽ lọt vào `ocr/label` và `ocr/invoice`. Grep toàn bộ `src/backend` để sửa mọi chỗ gọi `.accepted` (hiện chỉ có `AI/extraction/service.py` và test).

4. Sửa `GUARD_PROMPT`: vẫn chọn đúng **một** loại, thêm mô tả `ingredients_photo`, giữ nguyên ý "nếu nghi ngờ thì chọn other". Nội dung cần có:

   - `"food_label"`: giữ như cũ. Thêm ý: một gói/hộp thực phẩm chụp gần, thấy rõ nhãn, thì là `food_label`.
   - `"invoice"`: giữ như cũ.
   - `"ingredients_photo"` (mới): ảnh chụp **nguyên liệu sống hoặc thực phẩm chưa chế biến** để nấu ăn. Gồm: bên trong tủ lạnh hoặc ngăn đá, khay/rổ/túi đồ đi chợ, rau củ thịt cá trứng bày trên bàn hoặc bệ bếp. Có thể có nhiều món, có bao bì hoặc không.
   - `"other"`: giữ như cũ (người, phong cảnh, **món đã nấu**, màn hình, tài liệu, đồ không phải thực phẩm, ảnh mờ/trống). Thêm ý: tủ lạnh trống hoặc chỉ thấy đồ không phải thực phẩm cũng là `other`.
   - Định dạng trả về: `{"category": "food_label|invoice|ingredients_photo|other", "confidence": ..., "reason": "..."}`.

   Không đổi `GUARD_MAX_DIM`, model hay `detail: low`; guard phải rẻ.

5. `_parse_verdict()` không cần đổi logic: enum mới tự được nhận, loại lạ vẫn ném `ExtractionBadResponseError`.

### 4.2. Thay đổi ở nơi gọi guard

- `AIExtractionService.process_receipt_input()`: đổi `if not verdict.accepted` thành `if not verdict.is_accepted_by(OCR_ACCEPTED)`. Hành vi của `ocr/*` giữ nguyên, trừ việc giờ ảnh `ingredients_photo` bị chặn.
- Docstring của `ImageNotSupportedError` trong `AI/errors.py`: sửa cho đúng nghĩa chung ("ảnh không thuộc loại endpoint nhận").

### 4.3. Test cho 1.3 (`src/test/test_extractions.py`)

- Sửa `test_image_guard_accepts_only_labels_and_invoices` thành test tham số hóa trên cả bốn loại và hai tập:

  | category | `OCR_ACCEPTED` | `INGREDIENTS_PHOTO_ACCEPTED` |
  | :-- | :-- | :-- |
  | `food_label` | True | True |
  | `invoice` | True | False |
  | `ingredients_photo` | False | True |
  | `other` | False | False |

- Test `GUARD_PROMPT` có chứa chuỗi `ingredients_photo` (chặn việc quên sửa prompt).
- Test route: guard stub trả `INGREDIENTS_PHOTO` → `POST /api/extractions/ocr/label` và `/ocr/invoice` trả 422 và không gọi OCR (dựa theo `test_rejected_image_returns_422_and_never_calls_ocr`).
- Stub `AcceptingGuard` hiện trả `FOOD_LABEL`; giữ nguyên, thêm stub `IngredientsPhotoGuard` trả `INGREDIENTS_PHOTO`.

### 4.4. Kiểm tra bằng ảnh thật (tiêu chí "Xong khi" của 1.3)

Unit test không chứng minh được prompt hoạt động. Viết thêm script `src/backend/scripts/check_image_guard.py`:

- Nhận danh sách đường dẫn ảnh hoặc thư mục, gọi `OpenAIImageGuard.classify()` cho từng ảnh, in bảng `file | category | confidence | reason`.
- Cần `OPENAI_API_KEY` thật; script không chạy trong CI.

Chạy với ít nhất: 5 ảnh tủ lạnh/khay đồ (phải ra `ingredients_photo`), 3 ảnh tem nhãn, 2 ảnh hóa đơn, 3 ảnh người/cảnh/món đã nấu (phải ra `other`). Dán kết quả vào mô tả PR. Script này cũng dùng lại được cho việc 1.2 và 1.7.

**Nơi để ảnh thật** (dùng chung cho 1.2, 1.3, 1.4, 1.7):

```text
image-evals/                 # ở gốc repo, đã nằm trong .gitignore — không bao giờ commit
├── ingredient-photos/       # 30–36 ảnh tủ lạnh, khay đồ: tidy_01.jpg, crowded_01.jpg, single_01.jpg, ...
├── guard-negatives/         # ảnh để kiểm tra bộ lọc chặn đúng: label_01.jpg, invoice_01.jpg, other_01.jpg, ...
└── answers.yaml             # đáp án cho việc 1.2
```

- Ảnh dạng `.jpg`, `.png` hoặc `.webp` (ảnh HEIC đổi sang JPG trước).
- Script nhận đường dẫn qua tham số, không viết cứng `image-evals/` trong code. Các lệnh mẫu chạy trong `src/backend`, nên đường dẫn là `../../image-evals/...`.
- Thư mục bị git bỏ qua nên **không có trong git worktree**. Nếu agent làm việc trong worktree, dùng đường dẫn tuyệt đối tới `image-evals/` của bản checkout chính.
- Không chép ảnh vào `src/`, `docs/` hay thư mục test; unit test tự sinh ảnh trong code.

Lệnh mẫu:

```bash
uv run python -m scripts.check_image_guard ../../image-evals/ingredient-photos ../../image-evals/guard-negatives
```

Kỳ vọng: ảnh trong `ingredient-photos/` ra `ingredients_photo`; trong `guard-negatives/`, ảnh `label_*` ra `food_label`, `invoice_*` ra `invoice`, `other_*` ra `other`.

## 5. Việc 1.4: endpoint `POST /extractions/photo/ingredients`

### 5.1. Luồng xử lý

```text
route → ExtractionService.extract_ingredients_photo(file)
          ├─ _validate_image(file, content)                     # 422 nếu sai loại/dung lượng
          ├─ AIExtractionService.process_ingredients_photo(bytes)
          │     ├─ image_guard.classify()  → không thuộc INGREDIENTS_PHOTO_ACCEPTED → ImageNotSupportedError
          │     ├─ ingredient_photo_recognizer.recognize(bytes)  → danh sách món thô
          │     └─ pantry_parser.enrich_item({"name": raw_name}) cho từng món → name, code
          ├─ _master_info_by_code(items)                         # code → (master_id, category)
          ├─ gộp dòng trùng, sắp xếp, cắt 30 dòng
          └─ tính warnings + status → IngredientPhotoExtractionResponse
```

### 5.2. Cấu hình mới (`src/core/setting.py` và `.env.example`)

| Biến | Mặc định | Ghi chú |
| :-- | :-- | :-- |
| `OPENAI_INGREDIENT_PHOTO_MODEL` | giá trị của `OPENAI_OCR_MODEL` | Để đổi model riêng khi đo ở 1.2/1.7. |
| `INGREDIENT_PHOTO_MAX_DIM` | `1280` | Cạnh dài tối đa khi encode ảnh. Việc 1.2 sẽ chốt lại (720 hoặc 1280–1600). Dùng helper `get_positive_int_env` có sẵn. |

Dùng chung `OPENAI_API_KEY`, `OPENAI_BASE_URL`, `OPENAI_TIMEOUT_SECONDS`, `OPENAI_OCR_REASONING_EFFORT`.

### 5.3. Recognizer mới

File mới: `src/backend/AI/extraction/photo/ingredient_photo_recognizer.py` (thêm `__init__.py`). Viết theo mẫu `OpenAIVisionOCR`: constructor nhận `api_key`, `base_url`, `model`, `timeout`, `http_client`, `openai_client` để test bơm `httpx.MockTransport`; có `aclose()`; thiếu key thì ném `ExtractionUnavailableError`.

**Prompt tạm** (`INGREDIENT_PHOTO_PROMPT`, viết tiếng Anh như các prompt khác, yêu cầu tên món tiếng Việt). Việc 1.2 sẽ thay. Prompt phải nói rõ:

- Liệt kê từng **loại** nguyên liệu/thực phẩm **nhìn thấy rõ** trong ảnh, mỗi loại một lần.
- Không đoán đồ trong hộp kín, túi đục, chai/hũ không đọc được nhãn; nếu có những vật như vậy thì đặt `has_opaque_containers = true`.
- Bỏ qua món đã nấu, đồ không phải thực phẩm.
- `name`: tên tiếng Việt thông dụng, chữ thường, không kèm số lượng (ví dụ `"rau muống"`, `"trứng gà"`, `"thịt ba chỉ"`).
- `quantity`: chỉ điền khi đếm được rõ số đơn vị nhìn thấy, kèm `unit` là `"PIECE"` hoặc `"PACK"`; còn lại `null`. Không bao giờ ước lượng khối lượng.
- `confidence`: `"HIGH"` (chắc chắn món gì), `"MEDIUM"`, `"LOW"` (thấy vật nhưng không chắc là món gì).
- `note`: tối đa khoảng 60 ký tự tiếng Việt về vị trí hoặc bao bì, hoặc `null`.
- Trả **chỉ** JSON:

  ```json
  {
    "items": [
      { "name": "string", "quantity": 0, "unit": "PIECE|PACK|null", "confidence": "HIGH|MEDIUM|LOW", "note": "string|null" }
    ],
    "has_opaque_containers": false
  }
  ```

**Gọi model:** ảnh encode với `max_dim=INGREDIENT_PHOTO_MAX_DIM`, `image_url.detail = "high"`, `response_format={"type": "json_object"}`, `max_completion_tokens` khoảng 2048.

**Đo chi phí cho việc 1.7:** nên dùng `openai_client.create_raw_chat_completion()` để lấy được `usage`, rồi log ở mức INFO: `model`, `max_dim`, `prompt_tokens`, `completion_tokens`, `latency_ms`, `item_count`. Không log ảnh hay nội dung base64.

**Parse và làm sạch** (hàm thuần, dễ test). Trả dataclass `RecognizedPhoto(items: list[RecognizedItem], has_opaque_containers: bool)`, trong đó `RecognizedItem(name, quantity, unit, confidence, note)`:

- Payload không phải object, hoặc `items` không phải list → `ExtractionBadResponseError`.
- Bỏ phần tử không phải dict, hoặc có `name` sau khi strip ngắn hơn 2 ký tự.
- `confidence` không thuộc `HIGH|MEDIUM|LOW` (không phân biệt hoa thường) → `LOW`.
- `quantity` phải là số dương hữu hạn **và** `unit` thuộc `PIECE|PACK`; nếu không thì cả hai là `None`. Số lẻ với `PIECE` làm tròn xuống, nếu ra 0 thì `None`.
- `note` rỗng → `None`; cắt tối đa 120 ký tự.
- `has_opaque_containers` không phải bool → `False`.

### 5.4. `AIExtractionService.process_ingredients_photo(image_bytes) -> ProcessedPhoto`

- Thêm tham số constructor `ingredient_photo_recognizer: OpenAIIngredientPhotoRecognizer | None = None`.
- Guard với `INGREDIENTS_PHOTO_ACCEPTED`. Bị từ chối thì ném `ImageNotSupportedError(verdict.reason or "...")` **trước** khi gọi recognizer.
- Mỗi món gọi `self.pantry_parser.enrich_item({"name": item.name})`, lấy `name` và `code` từ kết quả, giữ `raw_name = item.name`.
- Trả một dataclass có kiểu rõ ràng (tránh `dict[str, Any]`): danh sách `(name, raw_name, code, quantity, unit, confidence, note)` cùng `has_opaque_containers`.
- Thêm recognizer vào `build_ai_extraction_service()` và đóng nó trong `close_ai_extraction_service()`.

### 5.5. `ExtractionService.extract_ingredients_photo(file)`

1. `content = await file.read()`, `_validate_image(file, content)`.
2. Gọi `process_ingredients_photo`. Bắt `ImageNotSupportedError` → `ExtractionValidationError("Image is not an ingredients photo: " + error.message)`. Tiền tố này nằm trong contract; `_process_image()` hiện có dùng tiền tố khác cho `ocr/*`, giữ nguyên.
3. `_master_info_by_code(items)` → `master_ingredient_id`, `category`.
4. **Gộp dòng trùng:** khóa là `master_ingredient_id` nếu có, ngược lại là `name.casefold()`. Khi gộp: cộng `quantity` nếu hai dòng cùng `unit` và đều có số; nếu một dòng thiếu số hoặc khác `unit` thì giữ số và đơn vị của dòng đầu tiên. `confidence` lấy mức thấp nhất. `note` lấy cái đầu tiên khác `None`. Giữ vị trí của dòng xuất hiện trước.
5. **Sắp xếp** ổn định theo `HIGH` → `MEDIUM` → `LOW`.
6. **Cắt** còn 30 dòng (hằng `MAX_PHOTO_LINE_ITEMS = 30`). Vì đã sắp xếp nên dòng `HIGH` được giữ trước.
7. **Warnings** (thứ tự cố định để test dễ):
   1. `NO_ITEMS_EXTRACTED` nếu danh sách rỗng.
   2. `ITEMS_IN_OPAQUE_CONTAINERS` nếu `has_opaque_containers`.
   3. `LOW_CONFIDENCE_ITEMS` nếu có dòng `LOW`.
   4. `UNMATCHED_ITEMS` nếu có dòng `master_ingredient_id is None`.
   5. `ITEMS_TRUNCATED` nếu đã cắt.
8. **Status:** rỗng → `FAILED`; có món, `warnings` rỗng → `SUCCEEDED`; còn lại → `PARTIAL`.
9. Trả `IngredientPhotoExtractionResponse(request_id=uuid4(), provider="SWEEP_FOOD_AI", raw_text="", confidence={}, persisted=False, ...)`.
10. Log INFO: `item_count`, `warnings`, không log tên món.

### 5.6. DTO (`extraction_dto.py`)

```python
class IngredientConfidence(str, Enum):
    HIGH = "HIGH"
    MEDIUM = "MEDIUM"
    LOW = "LOW"

class PhotoQuantityUnit(str, Enum):
    PIECE = "PIECE"
    PACK = "PACK"

class IngredientPhotoLineItem(BaseModel):
    model_config = ConfigDict(extra="forbid")
    name: str
    raw_name: str
    master_ingredient_id: UUID | None = None
    category: str | None = None
    quantity: float | None = None
    unit: PhotoQuantityUnit | None = None
    confidence: IngredientConfidence
    note: str | None = None

class IngredientPhotoExtractionFields(BaseModel):
    model_config = ConfigDict(extra="forbid")
    line_items: list[IngredientPhotoLineItem]

class IngredientPhotoExtractionResponse(BaseModel):
    model_config = ConfigDict(extra="forbid")
    request_id: UUID
    status: ExtractionStatus
    provider: str
    raw_text: str
    fields: IngredientPhotoExtractionFields
    confidence: dict[str, float]
    warnings: list[str]
    persisted: bool = False
```

Thêm validator: `quantity` và `unit` phải cùng có hoặc cùng `None`.

Không thêm `unit_price` hay `total_price` (contract đã bỏ).

### 5.7. Route (`extraction_route.py`)

```python
@extraction_router.post(
    "/photo/ingredients",
    response_model=IngredientPhotoExtractionResponse,
    summary="Recognize ingredients in a fridge or tray photo",
    description="Accept a photo of a fridge, tray or ingredients and return the visible items. No inventory records are created.",
    responses=EXTRACTION_VALIDATION_RESPONSES,
)
async def post_photo_ingredients(file, _user, service) -> IngredientPhotoExtractionResponse:
    # giống post_ocr_invoice: bắt ExtractionValidationError → 422
```

Trường multipart tên `file`, bắt buộc xác thực (`require_authentication`).

### 5.8. Test cho 1.4

Không gọi mạng thật trong test nào. Dùng `httpx.MockTransport` cho recognizer và stub cho guard, như các test hiện có.

**Recognizer:**

- Parse đúng một payload đầy đủ.
- Bỏ phần tử không hợp lệ (tên rỗng, không phải dict).
- `confidence` lạ → `LOW`.
- `quantity` có mà `unit` không hợp lệ → cả hai `None`; `quantity` bằng 0 hoặc âm → `None`.
- Payload không phải object → `ExtractionBadResponseError`.
- Thiếu API key → `ExtractionUnavailableError`.
- Request gửi đi có `detail: "high"`, và ảnh được encode với `max_dim` lấy từ cấu hình (dùng monkeypatch hoặc truyền tham số).

**Service và route** (`POST /api/extractions/photo/ingredients`, dùng `make_extraction_service` và `FakeMasterSession`; bổ sung fake session nếu cần nhiều mã):

- Thành công: trả 200, đúng shape contract, `master_ingredient_id` và `category` được điền cho món khớp, `status = SUCCEEDED`.
- Món không khớp catalog → `master_ingredient_id = null`, có `UNMATCHED_ITEMS`, `status = PARTIAL`.
- Gộp trùng: hai dòng "trứng gà" 6 và 4 `PIECE` → một dòng 10; hai mức `HIGH` và `LOW` → `LOW`.
- Sắp xếp `HIGH` → `MEDIUM` → `LOW`.
- 35 món → còn 30 dòng, có `ITEMS_TRUNCATED`, các dòng `HIGH` còn đủ.
- `has_opaque_containers` → có `ITEMS_IN_OPAQUE_CONTAINERS`.
- Không có món → 200, `status = FAILED`, `warnings` bắt đầu bằng `NO_ITEMS_EXTRACTED`.
- Guard trả `OTHER` hoặc `INVOICE` → 422, `detail` bắt đầu bằng `"Image is not an ingredients photo: "`, recognizer **không** được gọi.
- Guard trả `FOOD_LABEL` → được nhận.
- File sai loại (ví dụ `text/plain`) → 422.
- Thiếu xác thực → 401.
- Response không có khóa `unit_price` hay `total_price`.

### 5.9. Postman (tiêu chí "Xong khi" của 1.4)

Thêm request `POST {{baseUrl}}/extractions/photo/ingredients` (form-data `file`, header Bearer) vào collection Postman của nhóm. Gọi bằng một ảnh thật trong `image-evals/ingredient-photos/`, lưu một response mẫu làm example (bỏ dữ liệu nhạy cảm). Nếu repo chưa có collection, ghi lại lệnh `curl` tương đương trong mô tả PR.

## 6. Kiểm tra trước khi bàn giao

Chạy trong `src/backend`:

```bash
uv run ruff check . && uv run ruff format --check .
uv run mypy --strict AI src
uv run pytest src/test/test_extractions.py -q
uv run pytest -q   # toàn bộ, đảm bảo không vỡ test khác
```

Nếu repo dùng lệnh khác (xem `src/backend/README.md` và `pyproject.toml`), làm theo repo.

## 7. Checklist bàn giao

- [ ] `ImageCategory.INGREDIENTS_PHOTO`, `OCR_ACCEPTED`, `INGREDIENTS_PHOTO_ACCEPTED`, `GuardVerdict.is_accepted_by()`; không còn chỗ nào dùng `.accepted`.
- [ ] `GUARD_PROMPT` có loại mới; `ocr/*` chặn ảnh `ingredients_photo`.
- [ ] `scripts/check_image_guard.py` chạy được; kết quả ảnh thật có trong PR.
- [ ] Recognizer, cấu hình `OPENAI_INGREDIENT_PHOTO_MODEL` và `INGREDIENT_PHOTO_MAX_DIM`, `.env.example`.
- [ ] `process_ingredients_photo`, `extract_ingredients_photo`, DTO, route.
- [ ] Log `usage` và thời gian xử lý.
- [ ] Toàn bộ test trong mục 4.3 và 5.8 qua; lint và mypy sạch.
- [ ] Request Postman (hoặc lệnh curl) có response mẫu.
- [ ] Không sửa `docs/api-contract.md`. Nếu buộc phải lệch contract, dừng lại và hỏi.
