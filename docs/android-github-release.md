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

## Phát hành tự động bằng tag

1. Tăng phiên bản trong `src/frontend/pubspec.yaml` và cập nhật ghi chú
   `docs/releases/android-<versionName>.md`. Kiểm tra bản prod trên máy thật.
2. Đẩy lên `dev`, chờ kiểm thử rồi hợp nhất commit đã duyệt vào `master`.
3. Tại commit đó, tạo tag `android-v<versionName>+<versionCode>` và chỉ đẩy tag này.
   Ví dụ cho bản 1.0.0 build 7, dùng `git tag android-v1.0.0+7` rồi
   `git push origin refs/tags/android-v1.0.0+7`.
4. Workflow Android release kiểm tra tag, lịch sử master, bản dịch, phiên bản,
   cấu hình và Flutter tests. Job ký dùng Actions Secrets, build APK universal
   từ config prod, kiểm tra chứng thư, phiên bản, quyền và lưu artifact 90 ngày.
5. Job publish kiểm tra SHA-256 và commit rồi công bố APK cùng SHA256SUMS.txt
   trên GitHub Release. Tải lại và kiểm tra bản do CI ký trên thiết bị.
   Lưu trữ Dart symbols và R8 mapping từ artifact trước khi hết thời hạn.

Push nhánh và chạy workflow thủ công chỉ kiểm tra mã. Không đẩy lại tag
đã công bố. Nếu job lỗi, kiểm tra log trước khi chạy lại. Khi phải sửa mã,
dùng số build mới. Không sửa tag đã phát hành hoặc thay khóa ký.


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
