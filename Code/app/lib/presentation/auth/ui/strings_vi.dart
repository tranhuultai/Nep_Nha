import 'package:nepnha/app/failure_messages.dart';
import 'package:nepnha/services/auth_service.dart';
import 'package:nepnha_core/nepnha_core.dart';

/// Chuỗi màn tài khoản (story 1.4, ADR-007).
abstract final class AuthStrings {
  static const appName = 'Nếp Nhà';
  static const tagline = 'Giữ ngày giỗ, gia phả và lời dặn của ông bà';
  static const start = 'Bắt đầu';
  static const createAccount = 'Tạo tài khoản mới';
  static const signInTitle = 'Đăng nhập';
  static const signUpTitle = 'Tạo tài khoản';
  static const name = 'Họ tên';
  static const email = 'Email';
  static const password = 'Mật khẩu';
  static const confirm = 'Nhập lại mật khẩu';
  static const agree =
      'Tôi đồng ý với điều khoản sử dụng và chính sách quyền riêng tư';
  static const signIn = 'Đăng nhập';
  static const signUp = 'Tạo tài khoản';
  static const forgot = 'Quên mật khẩu?';
  static const forgotTitle = 'Đặt lại mật khẩu';
  static const send = 'Gửi thư';
  static const cancel = 'Hủy';
  static const resetSent =
      'Nếu email này có tài khoản, thư đặt lại mật khẩu đã được gửi. Mở thư và làm theo hướng dẫn.';
  static const verifySent =
      'Đã tạo tài khoản. Thư xác minh đã gửi tới email của bạn.';
  static const nameRequired = 'Nhập họ tên';
  static const emailInvalid = 'Email chưa đúng dạng';
  static const passwordShort = 'Mật khẩu cần ít nhất 8 ký tự';
  static const confirmMismatch = 'Hai mật khẩu chưa khớp';
  static const mustAgree = 'Cần đồng ý điều khoản để tạo tài khoản';
  static const noAccount = 'Chưa có tài khoản? Tạo tài khoản mới';
  static const emailInUse =
      'Email đã được dùng. Hãy đăng nhập hoặc dùng email khác.';
  static const weakPassword = 'Mật khẩu quá yếu, hãy chọn mật khẩu khác.';
  static const wrongCredentials = 'Email hoặc mật khẩu chưa đúng.';
  static const tooMany = 'Thử quá nhiều lần. Vui lòng đợi một lúc rồi thử lại.';
  static const unavailable =
      'Chưa kết nối được dịch vụ tài khoản. Kiểm tra mạng rồi thử lại.';
  static const needNetwork =
      'Cần có mạng để dùng tài khoản. Hãy kết nối mạng rồi thử lại.';

  static bool validEmail(String v) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim());
}

/// Thông điệp cho lỗi tài khoản; lỗi khác dùng [failureMessage].
String authMessage(NepNhaFailure f) => switch (f) {
  Unknown(cause: 'firestore-permission-denied') =>
    'Không có quyền truy cập dữ liệu sao lưu. Hãy kiểm tra tài khoản và thử lại.',
  Unknown(cause: AuthProblem.emailInUse) => AuthStrings.emailInUse,
  Unknown(cause: AuthProblem.weakPassword) => AuthStrings.weakPassword,
  Unknown(cause: AuthProblem.invalidEmail) => AuthStrings.emailInvalid,
  Unknown(cause: AuthProblem.tooManyRequests) => AuthStrings.tooMany,
  Unknown(cause: AuthProblem.unavailable) => AuthStrings.unavailable,
  WrongPassword() => AuthStrings.wrongCredentials,
  NetworkUnavailable() => AuthStrings.needNetwork,
  _ => failureMessage(f),
};
