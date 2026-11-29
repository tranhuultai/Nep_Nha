# Lịch âm (calendar)

Bộ đổi dương lịch <-> âm lịch có tham số múi giờ `CalendarTz` (UTC+7 hoặc UTC+8), phạm vi 1/1/1900-31/12/2100.

## Thuật toán

- `astro.dart`: số ngày Julian, thời điểm sóc (trăng mới) và kinh độ Mặt Trời theo công thức của Jean Meeus, *Astronomical Algorithms* (chương 7, 25, 49), kèm hiệu chỉnh ΔT dạng đa thức.
- `lunar_converter.dart`: tháng âm bắt đầu từ ngày chứa điểm sóc theo múi giờ; tháng 11 là tháng chứa Đông chí; khi giữa hai tháng 11 có 13 tháng thì tháng nhuận là tháng đầu tiên sau tháng 11 không chứa trung khí.
- Bảng tháng được tính một lần cho mỗi múi giờ rồi lưu đệm.

## Ghi công và bản quyền

Phương pháp (sóc, Đông chí, tháng nhuận, ảnh hưởng của múi giờ) dựa trên mô tả thuật toán của Hồ Ngọc Đức và các công thức của Jean Meeus. Mã trong thư mục này được viết lại từ mô tả, không chép mã nguồn của Hồ Ngọc Đức hay của bất kỳ thư viện lịch nào (ADR-009).

## Giới hạn

Kết quả trước năm 1945 và quy tắc nhóm trước năm 1976 chưa được đối chiếu độc lập (`verified: false`). Xem fixture `test/calendar/fixtures/reference_dates.yaml`.
