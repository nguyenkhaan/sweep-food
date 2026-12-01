# Kế hoạch triển khai frontend: Chụp nguyên liệu (việc 1.5 và 1.6)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Người dùng chọn "Chụp nguyên liệu", chụp tủ lạnh hoặc khay đồ, duyệt danh sách món trên màn duyệt hóa đơn hiện có (nhãn "AI chưa chắc", số lượng để trống được, không hiện giá) và lưu 6–8 món vào kho trong một lần.

**Architecture:** Thêm `ScanType.ingredientsPhoto` và đi xuyên qua các lớp ingest có sẵn (data source → repository → controller → camera → màn duyệt). Màn duyệt hóa đơn được phân nhánh theo `job.type`, không tạo màn mới. Luồng tem và hóa đơn giữ nguyên hành vi.

**Tech Stack:** Flutter/Dart, Riverpod (`riverpod_annotation`), freezed, go_router, mocktail, flutter_test.

**Spec:** `docs/designs/ingredient-photo-frontend.md`; contract: `docs/api-contract.md` mục 8, phần `POST /extractions/photo/ingredients`. Đọc cả hai trước khi bắt đầu.

## Global Constraints

- Mọi đường dẫn tính từ `src/frontend/`; mọi lệnh chạy trong `src/frontend`.
- Sau khi sửa model freezed hoặc provider: `dart run build_runner build --delete-conflicting-outputs`. Sau khi sửa `.arb`: `flutter gen-l10n`. Commit cả file sinh ra.
- Kiểm tra mỗi task: `flutter analyze` sạch và các test liên quan qua.
- Endpoint: `'/extractions/photo/ingredients'`. Wire của `ScanType` mới: `'ingredients_photo'`. Wire của `PantrySource` mới: `'photo_scan'`.
- Mọi chuỗi hiển thị đi qua l10n (`app_vi.arb` là template, kèm `app_en.arb`); key và nội dung đúng bảng ở mục 6 của spec.
- Không đổi hành vi luồng `ScanType.label` và `ScanType.receipt`. Riêng nhánh hóa đơn trong `ScanJobDto` vẫn tự điền `quantity = 1.0` và `unit = 'g'` khi thiếu.
- Không tạo màn duyệt mới; không viết cứng mã màu (dùng theme).
- Làm với mock API trước; không cần backend 1.4.
- Không sửa `docs/api-contract.md`.

## Review Focus

- **Người dùng xóa số lượng về trống (hoặc nhập 0) sau khi đã nhập**: dòng đó phải quay lại trạng thái "thiếu số lượng" và chặn lưu. Test ở Task 6 (`missing quantity reappears when user clears it`).
- **Dòng thiếu số lượng nhưng không được chọn**: không được chặn lưu. Test ở Task 6 (`unselected rows with missing quantity do not block save`).
- **Lưu lỗi ở dòng thứ 5 trong 8 dòng**: 4 dòng đã lưu phải bị bỏ chọn, bấm lưu lần nữa không tạo bản sao. Test ở Task 6 (`partial failure unticks saved rows`).
- **Màn hẹp 360dp với ba chế độ camera**: thanh chuyển chế độ không tràn. Test ở Task 4 (`mode switcher fits at 360dp`).
- **Response có `confidence` hoặc `unit` lạ** (`"unsure"`, `"BOX"`): không crash; `aiConfidence = null`, `unit` theo `MeasurementUnit.fromWire`. Test ở Task 2 (`tolerates unknown confidence and unit`).

---

### Task 1: Kiểu mới, đường dẫn API và chuỗi l10n (việc 1.5)

**Files:**
- Modify: `lib/features/ingest/domain/entities/scan_type.dart`
- Modify: `lib/features/pantry/domain/entities/pantry_item.dart` (`PantrySource`)
- Modify: `lib/core/network/api_paths.dart`
- Create: `lib/features/ingest/domain/entities/ai_confidence.dart`
- Modify: `lib/l10n/app_vi.arb`, `lib/l10n/app_en.arb` (+ file sinh ra)
- Modify: `lib/features/ingest/presentation/screens/scan_failed_screen.dart` và mọi `switch` mà `flutter analyze` báo thiếu nhánh
- Test: `test/unit/ingest/scan_type_test.dart` (tạo mới nếu chưa có)

**Interfaces:**
- Produces:
  - `ScanType.ingredientsPhoto('ingredients_photo')`; `.endpoint == ApiPaths.extractionPhotoIngredients`; `.pantrySource == PantrySource.photoScan`.
  - `PantrySource.photoScan('photo_scan')`, nhãn `l10n.pantrySourcePhotoScan`.
  - `ApiPaths.extractionPhotoIngredients = '/extractions/photo/ingredients'`.
  - `enum AiConfidence { high, medium, low }` với `static AiConfidence? fromWire(String? value)` (không phân biệt hoa thường, giá trị lạ hoặc `null` → `null`).
  - Toàn bộ 10 key l10n ở mục 6 của spec (`reviewMissingQuantityCount` có placeholder `count` kiểu `int`).

- [ ] **Step 1: Viết test hỏng**

```dart
test('ingredientsPhoto wiring', () {
  expect(ScanType.ingredientsPhoto.wire, 'ingredients_photo');
  expect(ScanType.ingredientsPhoto.endpoint, '/extractions/photo/ingredients');
  expect(ScanType.ingredientsPhoto.pantrySource, PantrySource.photoScan);
  expect(ScanType.fromWire('ingredients_photo'), ScanType.ingredientsPhoto);
});
test('AiConfidence.fromWire', () {
  expect(AiConfidence.fromWire('HIGH'), AiConfidence.high);
  expect(AiConfidence.fromWire('low'), AiConfidence.low);
  expect(AiConfidence.fromWire('unsure'), isNull);
  expect(AiConfidence.fromWire(null), isNull);
});
```

- [ ] **Step 2: Chạy để thấy hỏng**

Run: `flutter test test/unit/ingest/scan_type_test.dart`
Expected: FAIL (lỗi biên dịch: `ingredientsPhoto` chưa có).

- [ ] **Step 3: Cài đặt** các enum, hằng, key l10n; chạy `flutter gen-l10n`.

- [ ] **Step 4: Sửa các `switch`**

Run: `flutter analyze`
Sửa mọi lỗi thiếu nhánh. Rà tay các `switch` có `_` trên `ScanType`/`PantrySource` (khoảng 34 chỗ dùng `ScanType.`). `ScanFailedScreen._title`: thêm nhánh `ScanType.ingredientsPhoto => l10n.scanFailIngredientsTitle`; `_reasons` dùng lý do của ảnh như hiện có.
Expected: `flutter analyze` sạch.

- [ ] **Step 5: Chạy test**

Run: `flutter test test/unit/ingest/ test/widget/ingest/scan_failed_screen_test.dart`
Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add lib test
git commit -m "feat(ingest): add ingredientsPhoto scan type, photoScan source and l10n keys"
```

---

### Task 2: Đọc response chụp nguyên liệu (việc 1.6)

**Files:**
- Modify: `lib/features/ingest/data/models/scan_job_dto.dart` (+ `.freezed.dart`, `.g.dart`)
- Modify: `lib/features/ingest/domain/entities/parsed_item_draft.dart` (+ `.freezed.dart`)
- Modify: `lib/features/ingest/domain/entities/scan_job.dart` (+ `.freezed.dart`)
- Create: `assets/mock/scan_ingredients_photo.json`
- Modify: `lib/core/network/mock_api_client.dart`
- Modify: `test/helpers/ingest_fixtures.dart`
- Test: `test/unit/ingest/scan_job_dto_ingredients_test.dart`

**Interfaces:**
- Consumes: `AiConfidence` (Task 1).
- Produces:
  - `ParsedItemDraftDto` thêm `@JsonKey(name: 'confidence') String? confidence`, `@JsonKey(name: 'note') String? note`; `toDraft()` map sang `ParsedItemDraft`.
  - `ParsedItemDraft` thêm `AiConfidence? aiConfidence`, `String? aiNote`, getter `bool get isLowConfidence => aiConfidence == AiConfidence.low`.
  - `ScanJob` thêm `@Default(<String>[]) List<String> warnings`; `ScanJobDto` mang `warnings` và `toEntity()` chuyển sang.
  - `ScanJob ingredientsPhotoScanJob()` trong `test/helpers/ingest_fixtures.dart`, dữ liệu giống fixture JSON.
  - Mock: `ApiPaths.extractionPhotoIngredients: 'scan_ingredients_photo'`.

Fixture JSON đúng contract, `status: "PARTIAL"`, 8 món: ít nhất 1 `LOW`, 1 `master_ingredient_id: null`, 1 `quantity: 6, unit: "PIECE"`, 1 `quantity: 2, unit: "PACK"`, còn lại `quantity: null`; `warnings: ["ITEMS_IN_OPAQUE_CONTAINERS", "LOW_CONFIDENCE_ITEMS", "UNMATCHED_ITEMS"]`; `category` dùng tên nhóm thật (`"Rau, quả, củ dùng làm rau"`, `"Trứng và sản phẩm chế biến"`, `"Thịt và sản phẩm chế biến"`).

- [ ] **Step 1: Viết test hỏng**

Đọc fixture bằng `File('assets/mock/scan_ingredients_photo.json')`, gọi `ScanJobDto.fromJson(json, fallbackType: ScanType.ingredientsPhoto).toEntity()`:
- `type is ingredientsPhoto`: `job.type == ScanType.ingredientsPhoto`.
- `null quantity becomes 0 with piece unit`: món `quantity: null` → `quantity == 0`, `unit == MeasurementUnit.piece`, `isValid == false`.
- `PACK maps to pack`: món `PACK` → `unit == MeasurementUnit.pack`, `quantity == 2`.
- `reads confidence and note`: món `LOW` → `isLowConfidence == true`; món có note → `aiNote == note`.
- `carries warnings`: `job.warnings` chứa `'ITEMS_IN_OPAQUE_CONTAINERS'`.
- `tolerates unknown confidence and unit`: sửa một món thành `confidence: "unsure"`, `unit: "BOX"` → không ném lỗi, `aiConfidence == null`.
- `receipt parsing unchanged`: một payload hóa đơn có `quantity: null`, `unit: null`, `fallbackType: ScanType.receipt` → `quantity == 1.0`, `unit == MeasurementUnit.gram`, `type == ScanType.receipt`.

- [ ] **Step 2: Chạy để thấy hỏng**

Run: `flutter test test/unit/ingest/scan_job_dto_ingredients_test.dart`
Expected: FAIL.

- [ ] **Step 3: Cài đặt**

Nhánh `line_items` trong `ScanJobDto.fromJson`: `type = (fallbackType ?? ScanType.receipt).wire`; chỉ khi `fallbackType == ScanType.ingredientsPhoto` thì thiếu `quantity` → `0`, thiếu `unit` → `'PIECE'`, và đọc `confidence`/`note`. Đọc `warnings` của envelope cho mọi nhánh. Chạy `dart run build_runner build --delete-conflicting-outputs`. Thêm fixture, mapping mock, `ingredientsPhotoScanJob()`.

- [ ] **Step 4: Chạy test**

Run: `flutter test test/unit/ingest/ && flutter analyze`
Expected: PASS, analyze sạch.

- [ ] **Step 5: Commit**

```bash
git add lib assets/mock/scan_ingredients_photo.json test
git commit -m "feat(ingest): parse ingredient photo extraction response with confidence and warnings"
```

---

### Task 3: Repository và controller gọi endpoint (việc 1.5)

**Files:**
- Modify: `lib/features/ingest/domain/repositories/scan_repository.dart`
- Modify: `lib/features/ingest/data/repositories/scan_repository_impl.dart` (+ `.g.dart` nếu đổi)
- Modify: `lib/features/ingest/presentation/controllers/scan_controller.dart` (+ `.g.dart`)
- Modify: mọi fake `ScanRepository` trong `test/` (nếu có lớp implement trực tiếp)
- Test: `test/unit/ingest/scan_repository_impl_test.dart`, `test/unit/ingest/scan_controller_test.dart`

**Interfaces:**
- Consumes: `ScanType.ingredientsPhoto` (Task 1); parse ở Task 2.
- Produces:
  - `ScanRepository.scanIngredientsPhoto(String imagePath) -> Future<Result<ScanJob>>`
  - `ScanController.scanIngredientsPhoto(String imagePath) -> Future<ScanJob>`

- [ ] **Step 1: Viết test hỏng**

- Trong `scan_repository_impl_test.dart`, theo mẫu test `scanLabel`: stub `api.postMultipart(ApiPaths.extractionPhotoIngredients, ...)` trả JSON của fixture → `job.type == ScanType.ingredientsPhoto`, `job.items.length == 8`, `job.sourcePath == imagePath`; `verify` gọi đúng endpoint với `receiveTimeout: AppConstants.aiUploadReceiveTimeout`.
- Trong `scan_controller_test.dart`, theo mẫu test sẵn có: `scanIngredientsPhoto` gọi `repo.scanIngredientsPhoto` và trả `ScanJob`.

- [ ] **Step 2: Chạy để thấy hỏng**

Run: `flutter test test/unit/ingest/scan_repository_impl_test.dart test/unit/ingest/scan_controller_test.dart`
Expected: FAIL.

- [ ] **Step 3: Cài đặt** (`_submit(ScanType.ingredientsPhoto, mediaPath: imagePath)`; controller dùng `_run` như hai hàm hiện có), rồi chạy build_runner.

- [ ] **Step 4: Chạy test**

Run: `flutter test test/unit/ingest/ && flutter analyze`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib test
git commit -m "feat(ingest): add scanIngredientsPhoto to repository and controller"
```

---

### Task 4: Chế độ camera "Nguyên liệu" và route (việc 1.5)

**Files:**
- Modify: `lib/features/ingest/presentation/screens/camera_capture_screen.dart`
- Modify: `lib/features/ingest/presentation/widgets/viewfinder_overlay.dart`
- Modify: `lib/app/router/app_router.dart`
- Test: `test/widget/ingest/camera_capture_screen_test.dart`

**Interfaces:**
- Consumes: `ScanController.scanIngredientsPhoto` (Task 3); `ingredientsPhotoScanJob()` (Task 2).
- Produces:
  - `CameraScanMode.ingredients(ScanType.ingredientsPhoto)`, tiêu đề `l10n.camModeIngredients`.
  - Route `scanCamera` nhận `mode=ingredients`; giá trị khác `receipt`/`ingredients` vẫn là `label`.
  - Viewfinder có tham số kích thước khung (tên do agent chọn), chế độ `ingredients` dùng khung gần toàn màn hình.

Quy tắc điều hướng sau khi chụp ở chế độ `ingredients`: có món → `${Routes.pantry}/${Routes.scanReceiptReview}` với `extra: job`; `FAILED` hoặc không có món → `scanFailed` với `extra: ScanType.ingredientsPhoto`; ngoại lệ → `scanFailed` (nhánh `catch` sẵn có). Không áp dụng ngoại lệ "PARTIAL không có món vẫn mở review" của hóa đơn.

- [ ] **Step 1: Viết test hỏng** (theo cách `camera_capture_screen_test.dart` đang dựng camera giả và `MockScanRepository`)

- `ingredients mode with items opens receipt review`: `initialMode: CameraScanMode.ingredients`, repo trả `ingredientsPhotoScanJob()` → router ghi nhận đường dẫn receipt review.
- `ingredients mode with no items opens scanFailed`: repo trả job `status: failed`, `items: []` → `scanFailed`, `extra == ScanType.ingredientsPhoto`.
- `ingredients mode error opens scanFailed`: repo trả `Left(ServerFailure())` → `scanFailed`.
- `mode switcher fits at 360dp`: `tester.view.physicalSize = const Size(360, 800)`, `devicePixelRatio = 1` → hiện đủ ba tiêu đề chế độ, `tester.takeException()` là `null` (không overflow).
- Route: `/pantry/scan/camera?mode=ingredients` dựng `CameraCaptureScreen` với `initialMode == CameraScanMode.ingredients`.

- [ ] **Step 2: Chạy để thấy hỏng**

Run: `flutter test test/widget/ingest/camera_capture_screen_test.dart`
Expected: FAIL.

- [ ] **Step 3: Cài đặt** chế độ, nhánh điều hướng, tham số khung ngắm, route (đổi phép so sánh `mode` sang `switch`).

- [ ] **Step 4: Chạy test**

Run: `flutter test test/widget/ingest/ && flutter analyze`
Expected: PASS (kể cả test cũ của label và receipt).

- [ ] **Step 5: Commit**

```bash
git add lib test
git commit -m "feat(ingest): add ingredients camera mode and route"
```

---

### Task 5: Thẻ "Chụp nguyên liệu" trong bảng chọn (việc 1.5)

**Files:**
- Modify: `lib/features/ingest/presentation/screens/add_entry_chooser_sheet.dart`
- Test: `test/widget/ingest/add_entry_chooser_sheet_test.dart`

**Interfaces:**
- Consumes: route `mode=ingredients` (Task 4); key l10n `chooserIngredientsPhoto`, `chooserIngredientsPhotoSub` (Task 1).

Vị trí: một `_BentoOptionCard` rộng hết hàng, giữa `_HeroScanCard` và hàng giọng nói/nhập tay, cách nhau `Gap.sm`. Icon lấy từ `AppIcons` (camera hoặc ảnh).

- [ ] **Step 1: Viết test hỏng**

- `shows ingredient photo option`: thấy text `'Chụp nguyên liệu'` và phụ đề `'Chụp tủ lạnh hoặc khay đồ, AI liệt kê giúp'`.
- `tapping ingredient photo opens camera in ingredients mode`: theo cách test hiện có kiểm tra điều hướng → đường dẫn `'/pantry/scan/camera?mode=ingredients'`.

- [ ] **Step 2: Chạy để thấy hỏng**

Run: `flutter test test/widget/ingest/add_entry_chooser_sheet_test.dart`
Expected: FAIL.

- [ ] **Step 3: Cài đặt** thẻ (`context.pop()` rồi `context.push('${Routes.pantry}/${Routes.scanCamera}?mode=ingredients')`).

- [ ] **Step 4: Chạy test**

Run: `flutter test test/widget/ingest/add_entry_chooser_sheet_test.dart && flutter analyze`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib test
git commit -m "feat(ingest): add ingredient photo option to add entry chooser"
```

---

### Task 6: Lưu kho từ màn duyệt: nguồn đúng, chặn khi thiếu số lượng (việc 1.6)

**Files:**
- Modify: `lib/features/ingest/presentation/controllers/receipt_review_controller.dart` (+ `.g.dart`)
- Modify: `lib/core/error/failure.dart`
- Test: `test/unit/ingest/receipt_review_controller_test.dart` (tạo mới)

**Interfaces:**
- Consumes: `ingredientsPhotoScanJob()`, `ParsedItemDraft.isValid` (Task 2); `ScanType.pantrySource` (Task 1).
- Produces:
  - `ReceiptReviewState` thêm `ScanType type` (lấy từ `job.type` trong `build`), getter `bool get isIngredientsPhoto`, `bool get hasSelectedMissingQuantity` (dòng đang chọn có `quantity <= 0`), `List<int> get selectedMissingQuantityIndices`.
  - `class MissingQuantityFailure extends Failure` với `final int count;`, message tiếng Việt `'Còn $count món chưa nhập số lượng'`.
  - `saveSelectedToPantry()`: kiểm tra món không hỗ trợ (giữ nguyên) → kiểm tra thiếu số lượng → lưu tuần tự với `source: state.type.pantrySource`; dòng lưu thành công được bỏ khỏi `selectedIndices` ngay sau khi lưu, để lỗi giữa chừng không gây lưu trùng ở lần bấm sau.

- [ ] **Step 1: Viết test hỏng**

Dùng `ProviderContainer` với override `pantryRepositoryProvider` (hoặc provider tương đương mà `pantryListControllerProvider` dùng) bằng `MockPantryRepository`, seed bằng `ingredientsPhotoScanJob()`.

- `saves with photoScan source`: điền số lượng cho mọi dòng được chọn, lưu → mọi `PantryItemDraft` gửi đi có `source == PantrySource.photoScan`.
- `receipt job still saves with receiptScan source`: seed `receiptScanJob()` → `source == PantrySource.receiptScan`.
- `missing quantity blocks the whole save`: để 2 dòng chọn có `quantity == 0` → ném `MissingQuantityFailure` với `count == 2`; `verifyNever` lệnh thêm vào kho.
- `missing quantity reappears when user clears it`: sửa dòng thành `quantity: 3` rồi `quantity: 0` → `hasSelectedMissingQuantity == true`.
- `unselected rows with missing quantity do not block save`: bỏ chọn các dòng thiếu → lưu thành công.
- `saves 8 valid rows in one call`: 8 dòng hợp lệ, đều được hỗ trợ → lệnh thêm vào kho được gọi 8 lần, trả 8 `PantryItem`.
- `partial failure unticks saved rows`: lệnh thêm vào kho lỗi ở lần gọi thứ 5 → ném lỗi; `selectedIndices` không còn 4 dòng đã lưu; bấm lưu lại chỉ gọi cho các dòng còn lại.

- [ ] **Step 2: Chạy để thấy hỏng**

Run: `flutter test test/unit/ingest/receipt_review_controller_test.dart`
Expected: FAIL.

- [ ] **Step 3: Cài đặt**, rồi chạy build_runner.

- [ ] **Step 4: Chạy test**

Run: `flutter test test/unit/ingest/ test/widget/ingest/receipt_review_screen_test.dart && flutter analyze`
Expected: PASS (test widget cũ của hóa đơn vẫn qua).

- [ ] **Step 5: Commit**

```bash
git add lib test
git commit -m "feat(ingest): save reviewed items with scan source and block missing quantities"
```

---

### Task 7: Giao diện màn duyệt cho chụp nguyên liệu (việc 1.6)

**Files:**
- Modify: `lib/features/ingest/presentation/screens/receipt_review_screen.dart`
- Modify: `lib/features/ingest/presentation/widgets/parsed_item_row.dart`
- Test: `test/widget/ingest/receipt_review_screen_test.dart`

**Interfaces:**
- Consumes: `ReceiptReviewState.isIngredientsPhoto`, `selectedMissingQuantityIndices`, `MissingQuantityFailure` (Task 6); `ParsedItemDraft.isLowConfidence`, `aiNote`, `ScanJob.warnings` (Task 2); key l10n (Task 1).
- Produces: `ParsedItemRow` thêm tham số `bool missingQuantity = false` (viền cảnh báo); nhãn "AI chưa chắc" đọc từ `item.isLowConfidence`.

Hành vi theo mục 5.3 và 5.4 của spec:

| Phần tử | Chụp nguyên liệu |
| :-- | :-- |
| Tiêu đề | `l10n.reviewIngredientsTitle` |
| Tên cửa hàng, ngày mua, giá | Ẩn (kể cả trong sheet sửa dòng nếu có hiển thị `priceVnd`) |
| Banner | Khi `job.warnings` chứa `ITEMS_IN_OPAQUE_CONTAINERS`: `l10n.reviewOpaqueContainersHint` kèm nút mở nhập tay (dùng lại hành động `chooserManual` có sẵn) |
| Dòng `LOW` | Nhãn `l10n.reviewAiUnsure`, cùng kiểu với nhãn `isExpiryWarn`, màu cảnh báo từ theme |
| `aiNote` | Một dòng chữ nhỏ màu `textSecondary`, `maxLines: 1`, `overflow: ellipsis` |
| `quantity == 0` | Hiện `l10n.reviewQuantityMissing` thay cho `"0 cái"` |
| Bấm lưu khi thiếu số lượng | Bắt `MissingQuantityFailure` → snackbar `l10n.reviewMissingQuantityCount(count)`, cuộn tới dòng đầu tiên thiếu, đánh dấu các dòng thiếu |

- [ ] **Step 1: Viết test hỏng** (seed `ingredientsPhotoScanJob()`)

- `ingredients review shows its own title and hides receipt fields`: thấy `'Duyệt nguyên liệu'`; không thấy tên cửa hàng hay ngày mua; không thấy ký hiệu `'₫'` hay `'đ'` của giá.
- `low confidence row shows AI unsure tag`: đúng một (hoặc đúng số dòng `LOW` trong fixture) `find.text('AI chưa chắc')`; dòng `HIGH` không có.
- `note is shown`: thấy text note của fixture.
- `missing quantity row shows placeholder`: thấy `'Chưa có số lượng'`.
- `save with missing quantity shows count snackbar`: bấm nút lưu → thấy `'Còn N món chưa nhập số lượng'` với N đúng theo fixture.
- `opaque containers banner`: thấy `'Có đồ trong hộp kín AI không nhận ra. Hãy thêm tay nếu cần.'`; job không có warning đó thì không thấy.
- `receipt review unchanged`: các test sẵn có trong file vẫn qua mà không sửa kỳ vọng.

- [ ] **Step 2: Chạy để thấy hỏng**

Run: `flutter test test/widget/ingest/receipt_review_screen_test.dart`
Expected: FAIL.

- [ ] **Step 3: Cài đặt**

- [ ] **Step 4: Chạy toàn bộ kiểm tra**

Run: `dart format --set-exit-if-changed lib test && flutter analyze && flutter test`
Expected: tất cả PASS.

- [ ] **Step 5: Chạy thử thủ công với mock API**

Bật mock API theo `src/frontend/README.md`. Bảng chọn → "Chụp nguyên liệu" → chọn ảnh từ thư viện → màn duyệt hiện 8 món → nhập số lượng cho dòng trống → bỏ dòng không hỗ trợ → lưu → kho có đủ món. Nếu backend 1.4 đã chạy, lặp lại với API thật bằng vài ảnh trong `image-evals/ingredient-photos/` ở gốc repo (chép vào thư viện ảnh của máy ảo hoặc điện thoại; không chép vào `assets/`). Đính ảnh chụp màn hình hoặc GIF vào PR.

- [ ] **Step 6: Commit**

```bash
git add lib test
git commit -m "feat(ingest): adapt receipt review screen for ingredient photos"
```

---

## Hoàn tất

- [ ] Rà lại checklist ở mục 9 của `docs/designs/ingredient-photo-frontend.md`; mục nào chưa làm ghi rõ trong mô tả PR.
- [ ] Ghi trong PR: mặc định `1.0 g` của luồng hóa đơn được giữ nguyên có chủ đích, để xử lý ở việc riêng.
- [ ] Không có thay đổi nào trong `docs/api-contract.md`.
