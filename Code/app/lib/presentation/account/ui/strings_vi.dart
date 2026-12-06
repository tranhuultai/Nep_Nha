/// Chuỗi màn Tài khoản (story 9.3, ADR-007).
abstract final class AccountStrings {
  static const title = 'Tài khoản';
  static const verified = 'Email đã xác minh';
  static const notVerified =
      'Email chưa xác minh. Mở hộp thư và bấm liên kết xác minh để dùng sao lưu.';
  static const resend = 'Gửi lại thư xác minh';
  static const resent = 'Đã gửi lại thư xác minh.';
  static const reload = 'Tôi đã xác minh';
  static const backup = 'Sao lưu và khôi phục';
  static const signOut = 'Đăng xuất';
  static const delete = 'Xóa tài khoản';
  static const deleteTitle = 'Xóa tài khoản?';
  static const deleteWarn =
      'Tài khoản và mọi bản sao lưu trên máy chủ sẽ bị xóa hẳn, không lấy lại được.';
  static const next = 'Tiếp tục';
  static const cancel = 'Hủy';
  static const passwordTitle = 'Nhập mật khẩu để xác nhận';
  static const password = 'Mật khẩu';
  static const wipeLocal = 'Xóa luôn gia phả, ngày giỗ trên máy này';
  static const confirmDelete = 'Xóa vĩnh viễn';
  static const deleted = 'Đã xóa tài khoản.';
  static const deletedLocalKept =
      'Tài khoản và bản sao lưu trên máy chủ đã được xóa. Nhưng gia phả và ngày '
      'giỗ trên máy này chưa xóa được, vẫn còn nguyên. Muốn xóa hẳn, hãy vào '
      'Cài đặt của điện thoại, chọn Ứng dụng, Nếp Nhà, rồi Xóa dữ liệu; hoặc '
      'gỡ cài đặt ứng dụng.';
  static const deletedMediaKept =
      'Tài khoản và bản sao lưu trên máy chủ đã được xóa. Gia phả và ngày giỗ '
      'trên máy này cũng đã xóa. Nhưng ảnh và ghi âm chưa xóa hết, còn lại trên '
      'máy. Muốn xóa hẳn, hãy vào Cài đặt của điện thoại, chọn Ứng dụng, Nếp '
      'Nhà, rồi Xóa dữ liệu; hoặc gỡ cài đặt ứng dụng.';
  static const needNetwork =
      'Cần có mạng để dùng tài khoản. Hãy kết nối mạng rồi thử lại.';
}
