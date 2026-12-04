/// Chuỗi màn Xuất, nhập tệp .nepnha (story 8.3).
abstract final class NepnhaStrings {
  static const title = 'Tệp gia phả .nepnha';

  static const backupHeading = 'Sao lưu của tôi';
  static const backupIntro =
      'Bản đầy đủ, kèm ảnh và ghi âm, để bạn tự giữ. Bắt buộc đặt mật khẩu; '
      'quên mật khẩu thì không mở lại được.';
  static const backupButton = 'Tạo bản sao lưu';

  static const relativesHeading = 'Gửi họ hàng';
  static const relativesIntro =
      'Người còn sống chỉ giữ họ tên, giới tính và quan hệ. Mật khẩu không bắt buộc.';
  static const livingMedia = 'Kèm ảnh, ghi âm của người còn sống';
  static const relativesButton = 'Tạo tệp gửi họ hàng';

  static const importHeading = 'Nhập tệp .nepnha';
  static const importIntro = 'Mở tệp sao lưu của bạn hoặc tệp họ hàng gửi.';
  static const importButton = 'Chọn tệp để nhập';

  static const busy = 'Đang xử lý…';
  static const shared = 'Đã tạo tệp.';

  static const passwordTitle = 'Đặt mật khẩu';
  static const passwordOptionalTitle = 'Mật khẩu (không bắt buộc)';
  static const openPasswordTitle = 'Nhập mật khẩu của tệp';
  static const password = 'Mật khẩu';
  static const passwordAgain = 'Nhập lại mật khẩu';
  static const passwordEmpty = 'Hãy nhập mật khẩu';
  static const passwordShort = 'Mật khẩu cần ít nhất 6 ký tự';
  static const passwordMismatch = 'Hai lần nhập không giống nhau';
  static const cancel = 'Hủy';
  static const ok = 'Tiếp tục';

  static const replaceTitle = 'Khôi phục bản sao lưu?';
  static const replaceBody =
      'Toàn bộ gia phả trên máy sẽ được thay bằng bản sao lưu này.';
  static const replace = 'Khôi phục';

  static const mergeTitle = 'Người có thể trùng';
  static const mergeBody =
      'Chọn những người trong tệp là cùng một người với người trên máy. '
      'Bỏ chọn thì giữ thành hai người riêng.';
  static const merge = 'Nhập';
  static String mergePair(String incoming, String local) =>
      '$incoming (trong tệp) là $local (trên máy)';

  static String imported(int n) => 'Đã nhập $n người.';
  static const wrongFile =
      'Tệp không đọc được. Hãy kiểm tra đó là tệp .nepnha.';
}
