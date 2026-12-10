# Cá nhân hoá dinh dưỡng: kiểm chứng tích hợp còn mở

Hành vi mong đợi và các mã wire được mô tả trong [hợp đồng API](../docs/api-contract.md). Các mục dưới đây chưa có kết quả xác nhận trong checklist:

- [ ] Đối chiếu mã `allergies`, `health_conditions` và `scenario_types` giữa backend và AI engine.
- [ ] Chạy các kiểm tra backend (`ruff`, `mypy --strict`, `pylint`, `pytest`) trong môi trường phát triển.
- [ ] Với `BACKEND=live` và tài khoản thử nghiệm, đổi chế độ ăn sang `vegetarian`, mở lại hồ sơ và kiểm tra gợi ý không còn món chứa thịt.
