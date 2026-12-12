# Phát hành Android trên GitHub

Ứng dụng dùng `config/prod.json`, kết nối backend Render chính thức. GitHub
Release phát hành APK để tải và cài trực tiếp; quy trình này không đưa app lên
Google Play và không deploy backend.

## Phiên bản và khóa ký

- `src/frontend/pubspec.yaml` là nguồn duy nhất của versionName/versionCode.
  Tăng số sau dấu `+` cho mỗi bản phát hành; không tái sử dụng số đã phát hành.
- Giữ nguyên `applicationId`: `com.example.sweepfood`.
- Dùng cùng một keystore cho tất cả bản cập nhật. Máy đã tạo khóa đầu tiên tại
  `src/frontend/android/release-key/sweepfood-release.jks`; thông tin mở khóa nằm
  trong `src/frontend/android/key.properties`. Cả hai bị Git bỏ qua.
- Người phụ trách phát hành cần sao lưu riêng **keystore và thông tin mở khóa**
  trong kho bảo mật của team. Không lưu chúng vào commit, issue, release asset hoặc
  tin nhắn. GitHub Secrets không cho tải lại giá trị để khôi phục khóa đã mất.
- `android/release-certificate.sha256` chỉ chứa fingerprint công khai. Build sẽ
  kiểm tra APK được ký đúng chứng thư này.
- Bản debug đang cài trên điện thoại có chữ ký khác. Android không cho cập nhật
  trực tiếp từ debug sang release; cần bảo toàn dữ liệu trước khi gỡ bản debug.
  Không gỡ app hoặc xóa dữ liệu tự động trong workflow.

## GitHub Actions Secrets

Cấu hình này chỉ cần khi muốn build/ký tự động trên GitHub. Có thể giữ khóa ở
máy local, build và kiểm tra bằng `tool/android_release.py`, rồi tải APK đã ký,
symbol và checksum lên draft release. Không tải keystore hoặc `key.properties`
lên release asset.

Cấu hình tại Settings → Secrets and variables → Actions, sau khi người phụ trách
đồng ý đưa các dữ liệu ký lên GitHub:

| Secret | Nội dung |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | Nội dung keystore mã hóa base64 |
| `ANDROID_STORE_PASSWORD` | Mật khẩu keystore |
| `ANDROID_KEY_ALIAS` | Alias khóa (`sweepfood`) |
| `ANDROID_KEY_PASSWORD` | Mật khẩu khóa |
| `ANDROID_GOOGLE_SERVICES_BASE64` | Cấu hình Firebase Android, mã hóa base64 |

Base64 không phải mã hóa bảo mật. Các giá trị phải được lưu bằng cơ chế encrypted
secrets của GitHub; không đưa chúng vào workflow YAML. Người có quyền sửa workflow
có thể sử dụng khóa ký, nên chỉ cấp quyền đó cho thành viên được tin cậy.

## Tạo bản nháp

1. Commit thay đổi, tăng `version` trong một commit riêng và đợi job `verify`
   của workflow **Android release** đạt trên đúng commit.
2. Tạo/cập nhật ghi chú `docs/releases/android-<versionName>.md`.
3. Vào Actions → Android release → Run workflow, chọn nhánh `dev`.
4. Workflow chạy toàn bộ Flutter test, build APK release với obfuscation, kiểm tra
   chữ ký và toàn bộ permission trong manifest đã merge. Permission thay đổi sẽ
   làm job lỗi để được rà soát qua `android/release-permissions.json`.
5. APK, SHA256SUMS, metadata, Dart symbols và R8 mapping được lưu trước dưới
   Actions artifact, sau đó đính kèm vào một **draft release**.

Nhánh dùng cho backend deploy vẫn giữ nguyên. Push code thông thường chỉ chạy
kiểm tra; không tạo release và không tự công bố bản chính thức.

## Kiểm tra rồi công bố

Tải đúng APK trong bản nháp, kiểm tra SHA256 và chứng thư, sau đó cài trên máy thật.
Kiểm tra đăng nhập, kho, gợi ý, OCR/ASR và khởi động lại. Lưu dung lượng APK và thời
gian khởi động nguội vào biên bản kiểm tra. Metadata do CI tạo có
`on_device_verified: false`; chỉ đổi trạng thái sau khi kiểm tra đúng APK đó.

Chỉ Publish release khi artifact đã được kiểm tra, không còn lỗi chặn trong các
CI liên quan và release notes đã được rà. Draft không phải bản đã phát hành. Tag
`android-v<versionName>+<versionCode>` phải trỏ đến đúng commit đã build.

Nếu phát hiện lỗi sau phát hành: dừng chia sẻ link, ghi rõ tình trạng trong release
notes, chuẩn bị bản vá với build number mới. Không thay APK bằng một bản build khác
dưới cùng phiên bản; giữ symbol của từng bản để đọc crash.

## Build ở local

Chuẩn bị `android/key.properties` theo file `.example`, giữ cấu hình Firebase đúng
package, rồi chạy từ `src/frontend`:

```powershell
python tool/android_release.py check
flutter pub get --enforce-lockfile
flutter test --concurrency=2
flutter build apk --release --dart-define-from-file=config/prod.json --obfuscate --split-debug-info=build/symbols/<versionName>+<versionCode>
```

File APK ở `build/app/outputs/flutter-apk/app-release.apk`. Dùng lệnh `package` trong
`tool/android_release.py` với manifest release đã merge và Android SDK `apksigner`
để kiểm tra và đóng gói cùng symbol. APK universal gồm các kiến trúc Android được
Flutter hỗ trợ để người tải chỉ cần chọn một file.
