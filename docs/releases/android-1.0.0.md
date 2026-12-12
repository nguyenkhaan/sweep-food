# SweepFood 1.0.0

Bản phát hành Android đầu tiên, kết nối backend SweepFood trên Render.

- Trang chủ ưu tiên bữa đã lên lịch và giữ số gợi ý của toàn kho khi tìm theo nguyên liệu.
- FreshCheck hỗ trợ xem ảnh lớn và phóng to độc lập hai ảnh trên nền sáng.
- Hồ sơ ăn uống có trang tổng hợp và lối tắt chỉnh từng nhóm thông tin.
- Món thừa được giới hạn theo số phần đã nấu và có bộ lọc Đã nấu trong kho.
- Bộ lọc Nhiệt độ phòng được tách biệt với nguồn thức ăn đã nấu.

- Thiết lập hồ sơ ăn uống sau lần đăng nhập/đăng ký đầu tiên, có thể chỉnh lại sau.
- Cải thiện lựa chọn nguyên liệu, lịch ăn, icon và hiệu ứng hoàn tất hồ sơ.
- Banner dị ứng gọn hơn, có bảng xem nội dung lưu ý đầy đủ.
- Chuyển thông báo xung đột đồng bộ vào Hồ sơ ăn uống, không chiếm đầu các màn hình khác.
- Hiển thị riêng trạng thái đang tải, lỗi và không có món phù hợp trên Trang chủ.
- Giữ các cập nhật gợi ý món, điều chỉnh khi nấu và định lượng nguyên liệu của team.

## Cài đặt

Tải file APK, kiểm tra SHA256SUMS và cho phép cài từ nguồn tải khi Android hỏi.
Nếu máy đang dùng bản debug trước đây, chữ ký khác sẽ chặn cập nhật trực tiếp;
cần bảo toàn dữ liệu trước khi gỡ bản debug và chuyển sang bản chính thức.

Gợi ý món và bộ lọc dị ứng chỉ tham khảo thông tin hiện có. Người dùng cần kiểm tra
nhãn, thành phần và nguy cơ tiếp xúc chéo trước khi mua hoặc sử dụng.

## Trạng thái xác minh

API kho Render tại lần kiểm tra ngày 12/12/2026 vẫn chỉ khai báo các đơn vị chuẩn.
Các lựa chọn đơn vị mới như quả/củ/muỗng cần backend tương ứng được triển khai;
trong lúc chờ, chọn đơn vị chuẩn như g, kg, ml hoặc lít khi nhập kho.

Đây là bản nháp cho đến khi APK đính kèm được kiểm tra trên máy thật. Không coi
việc build/test thành công là đã kiểm tra camera, microphone hoặc đường nâng cấp.

Trước khi công bố, người phụ trách bổ sung ngày kiểm tra, thiết bị, fingerprint
APK, dung lượng, thời gian khởi động nguội và kết quả các luồng chính tại đây.
