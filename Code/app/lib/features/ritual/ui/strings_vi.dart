/// Chuỗi giao diện tiếng Việt của tính năng Văn khấn (ADR-007).
abstract final class RitualStrings {
  static const title = 'Văn khấn';
  static const loading = 'Đang tải mẫu văn khấn…';
  static const none =
      'Chưa có mẫu văn khấn đã kiểm chứng nguồn. Mẫu đang được biên soạn và đối chiếu với sách.';
  static const templateLabel = 'Chọn mẫu';
  static const worshipperLabel = 'Người khấn (người còn sống)';
  static const deceasedLabel = 'Người được cúng (người đã khuất)';
  static const pick = 'Chọn người';
  static const pickAll =
      'Chọn mẫu, người khấn và người được cúng để soạn văn khấn.';
  static const noLiving = 'Gia phả chưa có người còn sống.';
  static const noDeceased = 'Gia phả chưa có người đã khuất.';
  static const blank = '……';
  static const fieldsHeading = 'Sửa các ô (ô tô màu do ứng dụng tự điền)';
  static const fillMissing =
      'Chưa có, xin điền tay · cần người am hiểu xác nhận';
  static const autoFilled = 'Ứng dụng tự điền, sửa được';
  static const sourceHeading = 'Nguồn của mẫu';
  static const copy = 'Sao chép';
  static const share = 'Chia sẻ';
  static const copied = 'Đã chép văn khấn';
  static const unknownName = '(chưa rõ tên)';
  static String sourceLine(
    String tier,
    String title,
    String publisher,
    int? year,
    String locator,
  ) =>
      'Nguồn bậc $tier: $title, $publisher${year == null ? '' : ', $year'}, $locator';

  /// Nhãn ô theo khóa chỗ trống của RitualService.
  static String fieldLabel(String key) => switch (key) {
    'ngay_am' => 'Ngày âm lịch',
    'can_chi' => 'Năm can chi',
    'tin_chu' => 'Tín chủ (người khấn)',
    'noi_o' => 'Nơi ở',
    'danh_xung' => 'Danh xưng người được cúng',
    'ho_ten_nguoi_duoc_cung' => 'Họ tên người được cúng',
    _ => key,
  };
}
