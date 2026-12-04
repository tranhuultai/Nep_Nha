/// Chuỗi giao diện tiếng Việt của màn Nếp nhà (ADR-007).
abstract final class FamilyRulesStrings {
  static const title = 'Nếp nhà';
  static const tienThuong = 'Lễ tiên thường';
  static const day30 = 'Mất ngày 30 khi tháng thiếu';
  static const leapMonth = 'Mất trong tháng nhuận';
  static const notChosen = 'Chưa chọn';
  static const holidaysHeading = 'Lễ tết nhà làm';
  static const reminderHour = 'Giờ nhắc';
  static const customHeading = 'Quy tắc riêng';
  static const customAdd = 'Thêm quy tắc riêng';
  static const customTitle = 'Tiêu đề';
  static const customBody = 'Nội dung';
  static const customTitleRequired = 'Cần nhập tiêu đề';
  static const delete = 'Xóa';
  static const save = 'Lưu';
  static const later = 'Để sau';
  static const cancel = 'Hủy';

  static const lastDayOfMonth = 'Ngày cuối tháng';
  static const firstDayOfNextMonth = 'Mùng 1 tháng sau';
  static const regularMonth = 'Tháng thường';
  static const leapMonthWhenPresent = 'Tháng nhuận';

  static String day29OfMonth(int m) => 'Ngày 29 tháng $m';
  static String day30Question(int y, int m) =>
      'Năm âm $y, tháng $m chỉ có 29 ngày.';
  static String leapQuestion(int y, int m) => 'Năm âm $y có tháng $m nhuận.';
  static String hour(int h) => '${h.toString().padLeft(2, '0')}:00';

  /// Lễ tết hiện trên màn theo thứ tự; id khớp `FamilyRules.holidaysEnabled`.
  static const holidays = [
    ('tet-nguyen-dan', 'Tết Nguyên đán'),
    ('thanh-minh', 'Thanh minh'),
    ('ong-cong-ong-tao', 'Ông Công ông Táo'),
    ('tat-nien', 'Tất niên'),
    ('mung-1', 'Mùng 1 hằng tháng'),
    ('ram', 'Rằm hằng tháng'),
  ];
}
