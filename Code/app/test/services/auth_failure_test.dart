// Story 1.4: mã lỗi Firebase Auth → lỗi của app (ADR-006).
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/services/auth_service.dart';
import 'package:nepnha_core/nepnha_core.dart';

void main() {
  NepNhaFailure map(String code, [String? message]) =>
      authFailure(FirebaseAuthException(code: code, message: message));

  test('email đã dùng', () {
    expect(map('email-already-in-use'), const Unknown(AuthProblem.emailInUse));
  });

  test('AC4 sai email hoặc mật khẩu đều là WrongPassword', () {
    for (final c in [
      'user-not-found',
      'wrong-password',
      'invalid-credential',
    ]) {
      expect(map(c), isA<WrongPassword>(), reason: c);
    }
  });

  test(
    'TC21 mất mạng là NetworkUnavailable, kể cả khi Emulator báo unknown',
    () {
      expect(map('network-request-failed'), isA<NetworkUnavailable>());
      expect(
        map(
          'unknown',
          'An internal error has occurred. [ Failed to connect to /10.0.2.2:9099 ]',
        ),
        isA<NetworkUnavailable>(),
      );
      expect(
        map('unknown', 'something else'),
        isNot(isA<NetworkUnavailable>()),
      );
    },
  );
}
