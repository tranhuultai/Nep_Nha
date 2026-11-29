/// Chuỗi giao diện dùng chung toàn app (ADR-007). Chuỗi riêng của từng tính năng
/// đặt trong `features/<f>/ui/strings_vi.dart`.
abstract final class CommonStrings {
  static const appName = 'Nếp Nhà';

  // Thanh điều hướng 5 thẻ (AC #3).
  static const tabToday = 'Hôm nay';
  static const tabCalendar = 'Lịch';
  static const tabFamilyTree = 'Gia phả';
  static const tabCustoms = 'Phong tục';
  static const tabFamilyRules = 'Nếp nhà';

  // Thông điệp lỗi hiển thị cho người dùng (ADR-006), dùng trong failure_messages.dart.
  static const failureLeapMonthNotInYear =
      'Năm âm lịch này không có tháng nhuận đã chọn. Vui lòng chọn lại tháng.';
  static const failureDayNotInMonth =
      'Tháng âm lịch này không có ngày đã chọn. Vui lòng chọn lại ngày.';
  static const failureOutOfSupportedRange =
      'Ngày này nằm ngoài khoảng năm ứng dụng hỗ trợ. Vui lòng chọn ngày khác.';
  static const failureAmbiguousConversion =
      'Ngày này có thể ứng với nhiều ngày khác nhau. '
      'Vui lòng chọn đúng ngày gia đình vẫn dùng.';
  static const failureOutOfScopeKinship =
      'Ứng dụng chưa xác định được cách xưng hô cho mối quan hệ này.';
  static const failureNoSourcedAnswer =
      'Chưa có câu trả lời có nguồn rõ ràng cho câu hỏi này. '
      'Gia đình có thể hỏi thêm người lớn trong họ.';
  static const failureRefusedTopic =
      'Nội dung này nằm ngoài phạm vi của Nếp Nhà nên ứng dụng không trả lời.';
  static const failureNetworkUnavailable =
      'Không có kết nối mạng. Vui lòng kiểm tra Wi-Fi hoặc dữ liệu di động '
      'rồi thử lại.';
  static const failureEmailNotVerified =
      'Email chưa được xác nhận. Vui lòng mở hộp thư và bấm vào đường liên kết '
      'xác nhận.';
  static const failureBackupIncomplete =
      'Bản sao lưu chưa đầy đủ nên chưa dùng được. Vui lòng thử lại sau.';
  static const failureSchemaTooNew =
      'Dữ liệu này được tạo từ phiên bản Nếp Nhà mới hơn. '
      'Vui lòng cập nhật ứng dụng rồi thử lại.';
  static const failureWrongPassword = 'Mật khẩu chưa đúng. Vui lòng nhập lại.';
  static const failureUnknown =
      'Đã có trục trặc ngoài dự kiến. Vui lòng thử lại sau.';
}
