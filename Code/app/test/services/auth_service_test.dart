// Story 9.2 follow-up (L8): cờ _claimStale của FirebaseAuthService.reload().
// Cần `FirebaseAuthService({FirebaseAuth? auth})` (inject, ưu tiên hơn firebaseReady).
// Dùng mocktail vì firebase_auth_mocks không mô phỏng được getIdToken ném lỗi.
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nepnha/services/auth_service.dart';
import 'package:nepnha_core/nepnha_core.dart';

class _MockAuth extends Mock implements FirebaseAuth {}

class _MockUser extends Mock implements User {}

_MockUser _user(String uid, {required bool verified}) {
  final u = _MockUser();
  when(() => u.uid).thenReturn(uid);
  when(() => u.email).thenReturn('$uid@example.com');
  when(() => u.displayName).thenReturn('Tên $uid');
  when(() => u.emailVerified).thenReturn(verified);
  when(() => u.reload()).thenAnswer((_) async {});
  when(() => u.getIdToken(true)).thenAnswer((_) async => 'token-moi');
  return u;
}

void main() {
  late _MockAuth auth;
  late FirebaseAuthService svc;

  setUp(() {
    auth = _MockAuth();
    when(() => auth.signOut()).thenAnswer((_) async {});
    svc = FirebaseAuthService(auth: auth);
  });

  void failToken(_MockUser u) => when(
    () => u.getIdToken(true),
  ).thenThrow(FirebaseAuthException(code: 'network-request-failed'));

  test('L8 reload refreshes the new User object', () async {
    final old = _user('A', verified: false);
    final fresh = _user('A', verified: true);
    when(() => auth.currentUser).thenReturn(old);
    when(() => old.reload()).thenAnswer((_) async {
      when(() => auth.currentUser).thenReturn(fresh);
    });

    final r = await svc.reload();

    expect((r as Ok<AuthUser>).value.emailVerified, isTrue);
    verify(() => fresh.getIdToken(true)).called(1);
    verifyNever(() => old.getIdToken(true));
  });

  test('L8 (1) đã xác minh và làm mới token được: reload Ok, emailVerified true', () async {
    final u = _user('A', verified: true);
    when(() => auth.currentUser).thenReturn(u);

    final r = await svc.reload();

    expect(r, isA<Ok<AuthUser>>());
    expect((r as Ok<AuthUser>).value.emailVerified, isTrue);
    expect(svc.currentUser!.emailVerified, isTrue);
    verify(() => u.getIdToken(true)).called(1);
  });

  test('L8 (2) getIdToken(true) ném: reload Err và currentUser.emailVerified false (claim cũ)', () async {
    final u = _user('A', verified: true);
    failToken(u);
    when(() => auth.currentUser).thenReturn(u);

    final r = await svc.reload();

    expect((r as Err).failure, isA<NetworkUnavailable>());
    expect(svc.currentUser!.emailVerified, isFalse);
  });

  test('L8 (3) thử lại thành công sau thất bại: emailVerified true trở lại', () async {
    final u = _user('A', verified: true);
    failToken(u);
    when(() => auth.currentUser).thenReturn(u);
    expect(await svc.reload(), isA<Err<AuthUser>>());
    expect(svc.currentUser!.emailVerified, isFalse);

    when(() => u.getIdToken(true)).thenAnswer((_) async => 'token-moi');
    final r = await svc.reload();

    expect(r, isA<Ok<AuthUser>>());
    expect((r as Ok<AuthUser>).value.emailVerified, isTrue);
    expect(svc.currentUser!.emailVerified, isTrue);
  });

  test('L8 (4) signOut reset cờ claim cũ', () async {
    final u = _user('A', verified: true);
    failToken(u);
    when(() => auth.currentUser).thenReturn(u);
    await svc.reload();
    expect(svc.currentUser!.emailVerified, isFalse);

    await svc.signOut();

    // Đăng nhập lại cùng uid (mock vẫn trả cùng User): không còn cờ cũ.
    expect(svc.currentUser!.emailVerified, isTrue);
  });

  test('L8 (5) chuyển sang tài khoản khác không thừa hưởng cờ stale của uid trước', () async {
    final a = _user('A', verified: true);
    failToken(a);
    when(() => auth.currentUser).thenReturn(a);
    await svc.reload();
    expect(svc.currentUser!.emailVerified, isFalse);

    final b = _user('B', verified: true);
    when(() => auth.currentUser).thenReturn(b);

    expect(svc.currentUser!.uid, 'B');
    expect(svc.currentUser!.emailVerified, isTrue);
  });

  test('L8 (6) user chưa xác minh: reload không gọi getIdToken(true), emailVerified false', () async {
    final u = _user('A', verified: false);
    when(() => auth.currentUser).thenReturn(u);

    final r = await svc.reload();

    expect(r, isA<Ok<AuthUser>>());
    expect((r as Ok<AuthUser>).value.emailVerified, isFalse);
    verifyNever(() => u.getIdToken(any()));
    verify(() => u.reload()).called(1);
  });

  test('L8 (7) cờ stale bị xóa khi sau đó reload thấy chưa xác minh', () async {
    final u = _user('A', verified: true);
    failToken(u);
    when(() => auth.currentUser).thenReturn(u);
    await svc.reload();
    // Tài khoản bị đổi trạng thái (mock), reload lần nữa không còn xác minh.
    when(() => u.emailVerified).thenReturn(false);
    await svc.reload();
    when(() => u.emailVerified).thenReturn(true);

    expect(svc.currentUser!.emailVerified, isTrue, reason: 'cờ cũ đã được xóa');
  });
}
