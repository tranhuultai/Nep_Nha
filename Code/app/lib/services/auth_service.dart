import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:nepnha_core/nepnha_core.dart';

import 'firebase_bootstrap.dart';

/// Lỗi riêng của tài khoản, đi trong `Unknown(AuthProblem)` (ADR-006: không ném qua lớp).
/// Sai email hoặc mật khẩu dùng `WrongPassword` chung, không lộ email có tồn tại (1.4 AC4).
enum AuthProblem {
  emailInUse,
  weakPassword,
  invalidEmail,
  tooManyRequests,
  notSignedIn,
  unavailable,
}

final class AuthUser {
  const AuthUser({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.emailVerified,
  });

  final String uid;
  final String email;
  final String displayName;
  final bool emailVerified;
}

/// Tài khoản email + mật khẩu (ADR-004). Không lưu mật khẩu ở đâu cả.
abstract interface class AuthService {
  AuthUser? get currentUser;

  /// Phát người dùng hiện tại mỗi lần đăng nhập/đăng xuất.
  Stream<AuthUser?> changes();

  /// Tạo tài khoản, đặt họ tên, gửi thư xác minh (1.4 AC1).
  Future<Result<void>> signUp({
    required String name,
    required String email,
    required String password,
  });

  Future<Result<void>> signIn(String email, String password);

  /// Gửi thư đặt lại mật khẩu; email không có tài khoản cũng trả `Ok` (không lộ).
  Future<Result<void>> sendPasswordReset(String email);

  Future<Result<void>> sendVerification();

  /// Đọc lại trạng thái xác minh email từ máy chủ.
  Future<Result<AuthUser>> reload();

  Future<void> signOut();

  /// Hỏi lại mật khẩu rồi xóa tài khoản Auth (9.3). [beforeDelete] xóa dữ liệu
  /// Firestore sau khi xác thực lại và trước `user.delete()`.
  Future<Result<void>> deleteAccount(
    String password,
    Future<Result<void>> Function(String uid) beforeDelete,
  );
}

/// Ánh xạ mã lỗi Firebase Auth sang lỗi của app.
NepNhaFailure authFailure(Object e) {
  if (e is FirebaseAuthException) {
    return switch (e.code) {
      'email-already-in-use' => const Unknown(AuthProblem.emailInUse),
      'weak-password' => const Unknown(AuthProblem.weakPassword),
      'invalid-email' => const Unknown(AuthProblem.invalidEmail),
      'too-many-requests' => const Unknown(AuthProblem.tooManyRequests),
      'network-request-failed' => const NetworkUnavailable(),
      // Không tới được máy chủ (Emulator báo 'unknown' kèm lỗi kết nối).
      'unknown' when _noConnection(e.message) => const NetworkUnavailable(),
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' ||
      'INVALID_LOGIN_CREDENTIALS' ||
      'user-disabled' => const WrongPassword(),
      _ => Unknown(e.code),
    };
  }
  return Unknown(e.runtimeType);
}

bool _noConnection(String? m) =>
    m != null &&
    RegExp(
      'Failed to connect|Unable to resolve host|network',
      caseSensitive: false,
    ).hasMatch(m);

class FirebaseAuthService implements AuthService {
  FirebaseAuthService({FirebaseAuth? auth}) : _injected = auth;

  /// Ưu tiên bản được truyền vào (kiểm thử); nếu không, dùng Firebase thật khi đã sẵn sàng.
  final FirebaseAuth? _injected;

  FirebaseAuth? get _auth =>
      _injected ?? (firebaseReady ? FirebaseAuth.instance : null);

  /// true khi reload() thấy đã xác minh nhưng làm mới ID token lỗi: báo chưa
  /// xác minh để lần _ready sau gọi lại reload() (thử làm mới token lại).
  bool _claimStale = false;
  String? _staleUid;

  AuthUser? _map(User? u) => u == null
      ? null
      : AuthUser(
          uid: u.uid,
          email: u.email ?? '',
          displayName: u.displayName ?? '',
          emailVerified:
              u.emailVerified && !(_claimStale && _staleUid == u.uid),
        );

  Future<Result<T>> _guard<T>(Future<T> Function(FirebaseAuth a) body) async {
    final a = _auth;
    if (a == null) return const Err(Unknown(AuthProblem.unavailable));
    try {
      return Ok(await body(a));
    } catch (e) {
      // Chỉ in mã lỗi, không in email hay mật khẩu.
      debugPrint(
        'nepnha.auth: ${e is FirebaseException ? e.code : e.runtimeType}',
      );
      return Err(authFailure(e));
    }
  }

  @override
  AuthUser? get currentUser => _map(_auth?.currentUser);

  @override
  Stream<AuthUser?> changes() =>
      _auth?.userChanges().map(_map) ?? const Stream.empty();

  @override
  Future<Result<void>> signUp({
    required String name,
    required String email,
    required String password,
  }) => _guard((a) async {
    final c = await a.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    await c.user!.updateDisplayName(name.trim());
    await c.user!.sendEmailVerification();
  });

  @override
  Future<Result<void>> signIn(String email, String password) => _guard(
    (a) =>
        a.signInWithEmailAndPassword(email: email.trim(), password: password),
  );

  @override
  Future<Result<void>> sendPasswordReset(String email) async {
    final r = await _guard(
      (a) => a.sendPasswordResetEmail(email: email.trim()),
    );
    // Không lộ email có tài khoản hay không (1.4 AC4).
    if (r case Err(failure: WrongPassword())) return const Ok(null);
    return r;
  }

  @override
  Future<Result<void>> sendVerification() => _guard((a) async {
    final u = a.currentUser;
    if (u == null) throw StateError('not signed in');
    await u.sendEmailVerification();
  });

  @override
  Future<Result<AuthUser>> reload() async {
    final r = await _guard((a) async {
      final previous = a.currentUser;
      await previous?.reload();
      final u = a.currentUser;
      if (previous?.uid != u?.uid) return null;
      // Rules kiểm claim email_verified trong ID token: làm mới token.
      if (u != null && u.emailVerified) {
        try {
          await u.getIdToken(true);
          _claimStale = false;
          _staleUid = null;
        } catch (_) {
          _claimStale = true;
          _staleUid = u.uid;
          rethrow;
        }
      } else {
        _claimStale = false;
        _staleUid = null;
      }
      if (a.currentUser?.uid != u?.uid) return null;
      return _map(a.currentUser);
    });
    return switch (r) {
      Ok(value: final u?) => Ok(u),
      Ok() => const Err(Unknown(AuthProblem.notSignedIn)),
      Err(:final failure) => Err(failure),
    };
  }

  @override
  Future<void> signOut() async {
    _claimStale = false;
    _staleUid = null;
    await _auth?.signOut();
  }

  @override
  Future<Result<void>> deleteAccount(
    String password,
    Future<Result<void>> Function(String uid) beforeDelete,
  ) async {
    final a = _auth;
    final u = a?.currentUser;
    if (u == null) return const Err(Unknown(AuthProblem.notSignedIn));
    final re = await _guard(
      (_) => u.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: u.email ?? '', password: password),
      ),
    );
    if (re is Err) return re;
    final data = await beforeDelete(u.uid);
    if (data is Err) return data;
    return _guard((_) => u.delete());
  }
}
