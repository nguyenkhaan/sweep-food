# SweepFood Frontend

Ứng dụng Flutter (mobile + web) cho **SweepFood** — trợ lý quản lý nguyên liệu và gợi ý bữa ăn thông minh (team Phantoms, AISC 2026).

> **Trạng thái:** Ứng dụng đã hoàn thiện các tính năng cốt lõi và kết nối với Backend API theo [`../../docs/api-contract.md`](../../docs/api-contract.md). Hỗ trợ cả chế độ `live` và `mock` qua cấu hình environment.

Các màn hình có từ [PR #69](https://github.com/nguyenkhaan/sweep-food/pull/69) dùng bố cục của phiên bản đó. Luồng nhập cá nhân hóa và lưu hồ sơ, kiểm tra kho, đồng bộ dị ứng và xác nhận thực đơn vẫn dùng hợp đồng API hiện tại.

Khi vào app, nếu kho còn lô đã đến hạn sử dụng, app nhắc một lần trong phiên đăng nhập. **Xem lô quá hạn** chỉ lọc danh sách; **Để sau** không đổi kho. Việc bỏ lô vẫn cần xác nhận riêng.

## Tài liệu

| File                                                      | Nội dung                                                                                       |
| --------------------------------------------------------- | ----------------------------------------------------------------------------------------------- |
| [`../../docs/api-contract.md`](../../docs/api-contract.md)| Hợp đồng API chuẩn giữa Frontend và Backend                                                     |
| [Yêu cầu sản phẩm](../backend/docs/prd.md) | Phạm vi và mục tiêu của MVP |
| Design canvas (Claude Design)                             | 80 artboard sáng + tối, mỗi artboard ứng 1 screen                                              |

## Công nghệ

| Nhóm                 | Thư viện                                                                                            |
| --------------------- | ----------------------------------------------------------------------------------------------------- |
| Framework             | Flutter / Dart (`sdk: ^3.8.0`)                                                                      |
| State management + DI | **Riverpod 3** (`flutter_riverpod`, `riverpod_annotation` + `riverpod_generator` codegen) |
| Model                 | `freezed` + `json_serializable` (codegen)                                                         |
| Functional            | `fpdart` — `Either<Failure, T>` cho repository                                                   |
| Điều hướng        | `go_router` (`StatefulShellRoute` cho bottom nav)                                                 |
| HTTP                  | `dio` — bọc sau `ApiClient` abstract → `DioApiClient` \| `MockApiClient`                   |
| Lưu trữ             | `shared_preferences` (prefs), `flutter_secure_storage` (token)                                    |
| Media                 | `camera`, `image_picker`, `image_cropper`, `permission_handler`, `record`                       |
| UI / chart            | `flutter_svg`, `cached_network_image`, `fl_chart`, `intl`                                     |
| Thông báo           | `flutter_local_notifications`, `firebase_core`, `firebase_messaging`; FCM bật qua `FCM_ENABLED` |
| Lint / test           | `flutter_lints`, `custom_lint`, `riverpod_lint` · `mocktail`                                 |

Một số dependency dùng version `any`; `pubspec.lock` chốt bộ phiên bản đã resolve.

Nền tảng bật: **Android, iOS, Web** (macOS/Linux/Windows có sẵn nhưng không ưu tiên). Ưu tiên test trên **Android emulator + Chrome**.

## Chạy local

```powershell
cd src/frontend
flutter pub get
dart run build_runner build            # sinh *.g.dart / *.freezed.dart (đã commit sẵn, chạy lại khi cần)
flutter run -d chrome --dart-define-from-file=config/dev.json
# hoặc:  flutter run -d <emulator-id> --dart-define-from-file=config/dev.json
```

**Luôn truyền `--dart-define-from-file=config/dev.json`** — nếu không, `AppConfig` dùng giá trị mặc định (`mock`, `10.0.2.2:8000`).
Khi code, chạy song song codegen ở chế độ watch:

```powershell
dart run build_runner watch -d
```

Lần đầu build Android có thể cần: `flutter doctor --android-licenses`.

## Cấu hình (`config/*.json`)

Chạy qua `--dart-define-from-file`; `lib/core/config/app_config.dart` đọc các khóa:

| Khóa                | dev.json                        | Ý nghĩa                                                                 |
| -------------------- | ------------------------------- | ------------------------------------------------------------------------- |
| `BACKEND`          | `mock`                        | `mock` = đọc `assets/mock/*.json`; `live` = gọi Dio thật        |
| `API_BASE_URL`     | `http://10.0.2.2:4000/api` | base URL khi `BACKEND=live` (10.0.2.2 = localhost cho Android emulator) |
| `PREMIUM_ENABLED`  | `false`                       | MVP mở hết tính năng, không gating                                   |
| `NEAR_EXPIRY_DAYS` | `3`                           | ngưỡng "cận hạn" cho xếp hạng gợi ý + đếm chống lãng phí     |
| `FLAVOR`           | `dev`                         | dev / prod                                                                |
| `FCM_ENABLED`      | `false`                       | bật FCM khi có cấu hình Firebase phù hợp nền tảng |

Không commit token, khóa API, keystore, `.env`. Token đăng nhập lưu bằng `flutter_secure_storage` (không dùng `shared_preferences`).

## Kiến trúc

Clean architecture, **feature-first**. Mỗi feature: `data/{datasources,models,repositories}` · `domain/{entities,repositories,usecases}` · `presentation/{controllers,screens,widgets}`.

```text
lib/
├── main.dart                     # → bootstrap()
├── bootstrap.dart                # guarded zone, preload prefs, ProviderScope
├── app/
│   ├── app.dart                  # MaterialApp.router + theme + locale
│   ├── router/                   # cấu hình GoRouter và điều kiện chuyển hướng
│   ├── shell/app_shell.dart      # khung bottom nav 5 tab
│   └── theme/                    # app_colors (+ SweepColors ext) · app_typography · app_spacing · app_theme · theme_mode_controller
├── core/
│   ├── config/                   # AppConfig (từ --dart-define), flavor, constants
│   ├── network/                  # ApiClient (abstract) | DioApiClient | MockApiClient · api_paths · api_result (guard()) · interceptors
│   ├── error/                    # Failure (sealed) · error_mapper
│   ├── storage/                  # secure_storage · prefs
│   ├── entitlements/             # kPremiumEnabled · entitlementsProvider (allUnlocked) · Gated
│   ├── utils/                    # result (Either typedef) · logger · formatters · extensions
│   └── widgets/                  # ~26 component tái dùng (ExpiryBadge, TierChip, MacroRing, PantryItemCard…)
├── shared/domain/                # StorageTier · MeasurementUnit · NutritionInfo · Expiry · DietaryPreference · Paginated
└── features/                     # auth · onboarding · home · pantry · catalog · ingest · suggestions · dishes ·
                                  # cooking · nutrition · meal_plan · shopping_list · notifications · reports ·
                                  # subscription · settings
assets/mock/                      # fixture JSON cho MockApiClient
config/                           # dev.json · live.json · prod.json
```

Quy tắc:

- Screen/widget nói chuyện với **controller Riverpod** (`@riverpod`), không gọi Dio / prefs trực tiếp.
- Feature chỉ chạm API qua **repository**; repository trả `Either<Failure, T>` (dùng helper `guard()`), controller đổi thành `AsyncValue` cho UI.
- Khi controller chỉ cần giá trị thành công hoặc ném lại `Failure`, dùng `result.valueOrThrow`. Giữ `fold` cho các nhánh cần xử lý riêng.
- DTO (`*_dto.dart`, freezed + json) không đi thẳng vào UI — map về entity.
- Chuỗi text: qua **`context.l10n.<key>`** — key ở `lib/l10n/app_vi.arb` (nguồn) + `app_en.arb` (dịch), chạy `flutter gen-l10n`. Default `vi`; đổi English trong Cài đặt → Tùy chọn → Ngôn ngữ.
- Màu ngữ nghĩa (hạn dùng, tầng bảo quản) đọc qua `Theme.of(context).extension<SweepColors>()` (hoặc `context.sweep`).

### Trang chủ

Trang chủ đếm **nguyên liệu**, không đếm lô: nếu hai lô cùng nguyên liệu có hạn khác nhau, nguyên liệu thuộc nhóm ưu tiên dùng trước. Banner chỉ nêu những lô chưa quá hạn. Các liên kết `Kho?health=…` và `Gợi ý?filter=…` mở đúng danh sách đang được thống kê.

Với bữa chưa nấu, “Đủ X% nguyên liệu chính” là tỷ lệ dòng nguyên liệu chính có **đủ lượng cho số phần đã lên lịch**, dựa trên cùng phép đối chiếu kho như màn chi tiết. Không dùng điểm xếp hạng để tính tỷ lệ này. Nếu thiếu dữ liệu thì ẩn tỷ lệ; bữa đã nấu chỉ hiện trạng thái.

Ở tab Gợi ý, thẻ món và bảng giải thích cũng dùng phép đối chiếu này, cho khẩu phần của công thức. Bộ lọc cận hạn chỉ tính nguyên liệu thực sự được phân bổ từ lô còn dùng được trong hôm nay hoặc hai ngày tới. Hai lô cùng nguyên liệu chỉ tính một lần; thiếu dữ liệu phân bổ không có nghĩa là không dùng đồ cận hạn.

Thông tin ba bữa trong ngày được chuẩn bị trước khi đổi tab. Nhật ký lấy báo cáo tháng, dùng gam dưới 1 kg; `—` nghĩa là thiếu dữ liệu, không phải 0%. Tỷ lệ kịp hạn tính theo khối lượng, không theo số lần sử dụng.

## Kiểm tra trước khi tạo PR

```powershell
cd src/frontend
dart format .
flutter analyze          # phải "No issues found!"
flutter test
```

Chạy bộ kiểm thử tự động với `flutter test`. Giữ `flutter analyze` luôn **sạch** trước khi commit.

## Build phát hành

```powershell
flutter build apk --release --dart-define-from-file=config/prod.json
flutter build appbundle --release --dart-define-from-file=config/prod.json
flutter build web --release --dart-define-from-file=config/prod.json
```

Artifact nằm trong `build/` (không commit). Trước khi phát hành, kiểm tra `applicationId`, nhãn app và cấu hình ký release trong `android/app/build.gradle.kts`, cùng metadata trong `web/manifest.json`.
