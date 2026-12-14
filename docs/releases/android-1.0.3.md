# SweepFood 1.0.3

- Đồng bộ toàn diện 3 luồng nhập liệu (Hóa đơn OCR, Tem nhãn OCR, Giọng nói ASR) theo chuẩn luồng Tủ lạnh: dùng chung thẻ nguyên liệu gọn, bottom sheet chỉnh sửa có tìm danh mục nguyên liệu, lưới chọn tầng bảo quản 2×2 có icon, định dạng số nguyên sạch và thêm nguyên liệu thiếu bằng tay trả thẳng về danh sách duyệt.
- Thiết kế lại màn hình Thực đơn đề xuất (nhóm món theo từng ngày với pill màu Sáng/Trưa/Tối, thẻ ghi chú gọn, nút xác nhận cố định không cắt chữ) và sửa lỗi race khiến nút Đề xuất thực đơn tuần bị kẹt "Thử lại".
- Sửa lỗi thêm món vào thực đơn mẫu báo lỗi sai dù đã lưu thành công (giữ trạng thái `keepAlive` khi cập nhật), đổi bộ lọc Chống lãng phí sang thanh pill 2 nút `Tuần này | Tháng này` kèm quy đổi `≈ X bữa cơm nhà`, và nâng cấp trái tim yêu thích tô đặc có hiệu ứng nảy + tia sáng.
- Nâng cấp micro-interactions và trải nghiệm bếp: huy hiệu nhóm thực phẩm duotone 2 tông màu, mở rộng nhiều lô mượt kèm nhãn FEFO `Dùng trước`, nút `Mua lại` 1 chạm khi vuốt dùng hết trong Kho, tick vẽ nét `Xem Kho` ở Mua sắm, tích chuẩn bị từng dòng nguyên liệu ở Chi tiết món, cùng vòng đếm ngược tròn + `+1 phút` + thanh hẹn giờ mini nổi khi vuốt bước trong Nấu từng bước.
- Gồm các bản sửa từ `dev`: giữ danh sách gợi ý hiển thị khi cuộn ở Nhập tay, đơn giản hóa tiêu đề nhóm nhiều lô trong Kho và sửa lỗi backend gợi ý khi khối lượng `quantity_g` null.
