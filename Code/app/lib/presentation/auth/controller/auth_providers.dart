import 'package:nepnha/services/auth_service.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'auth_providers.g.dart';

/// Dịch vụ tài khoản; test thay bằng bản giả.
@Riverpod(keepAlive: true)
AuthService authService(Ref ref) => FirebaseAuthService();

/// Người dùng hiện tại, cập nhật khi đăng nhập/đăng xuất.
@riverpod
Stream<AuthUser?> authUser(Ref ref) async* {
  final s = ref.watch(authServiceProvider);
  yield s.currentUser;
  yield* s.changes();
}

/// Trạng thái form tài khoản: đang gửi và lỗi gần nhất.
typedef AuthFormState = ({bool busy, NepNhaFailure? error, String? notice});

/// Controller dùng chung cho màn Đăng nhập, Tạo tài khoản (ADR-005).
@riverpod
class AuthController extends _$AuthController {
  @override
  AuthFormState build() => (busy: false, error: null, notice: null);

  AuthService get _s => ref.read(authServiceProvider);

  Future<bool> _run(Future<Result<void>> Function() f, {String? notice}) async {
    state = (busy: true, error: null, notice: null);
    final r = await f();
    final ok = r is Ok;
    state = (
      busy: false,
      error: ok ? null : (r as Err).failure,
      notice: ok ? notice : null,
    );
    return ok;
  }

  Future<bool> signUp(String name, String email, String password) =>
      _run(() => _s.signUp(name: name, email: email, password: password));

  Future<bool> signIn(String email, String password) =>
      _run(() => _s.signIn(email, password));

  Future<bool> resetPassword(String email, String notice) =>
      _run(() => _s.sendPasswordReset(email), notice: notice);
}
