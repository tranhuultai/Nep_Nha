// Tài khoản giả trong bộ nhớ cho test (thay Firebase Auth).
import 'dart:async';

import 'package:nepnha/services/auth_service.dart';
import 'package:nepnha_core/nepnha_core.dart';

class FakeAuthService implements AuthService {
  FakeAuthService({this.offline = false});

  /// Đã đăng nhập sẵn, email đã xác minh.
  FakeAuthService.signedIn({bool verified = true, this.offline = false})
    : _user = AuthUser(
        uid: 'u1',
        email: 'an@example.com',
        displayName: 'Trần Văn An',
        emailVerified: verified,
      ) {
    passwords['an@example.com'] = 'matkhau123';
  }

  AuthUser? _user;
  bool offline;

  /// email → mật khẩu.
  final passwords = <String, String>{};
  final resetSent = <String>[];
  final _ctrl = StreamController<AuthUser?>.broadcast();
  int deleted = 0;

  void _set(AuthUser? u) {
    _user = u;
    _ctrl.add(u);
  }

  /// Đổi mật khẩu như khi người dùng bấm liên kết trong thư đặt lại.
  void completeReset(String email, String newPassword) =>
      passwords[email] = newPassword;

  void markVerified() => _user = AuthUser(
    uid: _user!.uid,
    email: _user!.email,
    displayName: _user!.displayName,
    emailVerified: true,
  );

  @override
  AuthUser? get currentUser => _user;

  @override
  Stream<AuthUser?> changes() => _ctrl.stream;

  @override
  Future<Result<void>> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    if (offline) return const Err(NetworkUnavailable());
    if (passwords.containsKey(email)) {
      return const Err(Unknown(AuthProblem.emailInUse));
    }
    passwords[email] = password;
    _set(
      AuthUser(
        uid: 'u${passwords.length}',
        email: email,
        displayName: name,
        emailVerified: false,
      ),
    );
    return const Ok(null);
  }

  @override
  Future<Result<void>> signIn(String email, String password) async {
    if (offline) return const Err(NetworkUnavailable());
    if (passwords[email] != password) return const Err(WrongPassword());
    _set(
      AuthUser(
        uid: 'u-$email',
        email: email,
        displayName: '',
        emailVerified: true,
      ),
    );
    return const Ok(null);
  }

  @override
  Future<Result<void>> sendPasswordReset(String email) async {
    if (offline) return const Err(NetworkUnavailable());
    resetSent.add(email);
    return const Ok(null);
  }

  @override
  Future<Result<void>> sendVerification() async =>
      offline ? const Err(NetworkUnavailable()) : const Ok(null);

  @override
  Future<Result<AuthUser>> reload() async {
    if (offline) return const Err(NetworkUnavailable());
    final u = _user;
    return u == null ? const Err(Unknown(AuthProblem.notSignedIn)) : Ok(u);
  }

  @override
  Future<void> signOut() async => _set(null);

  @override
  Future<Result<void>> deleteAccount(
    String password,
    Future<Result<void>> Function(String uid) beforeDelete,
  ) async {
    final u = _user;
    if (u == null) return const Err(Unknown(AuthProblem.notSignedIn));
    if (offline) return const Err(NetworkUnavailable());
    if (passwords[u.email] != password) return const Err(WrongPassword());
    final r = await beforeDelete(u.uid);
    if (r is Err) return r;
    passwords.remove(u.email);
    deleted++;
    _set(null);
    return const Ok(null);
  }
}
