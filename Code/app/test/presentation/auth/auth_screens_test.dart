// Story 1.4: đăng ký, đăng nhập, quên mật khẩu (TC01, TC02).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/paths.dart';
import 'package:nepnha/presentation/auth/ui/strings_vi.dart';

import '../../features/today/today_harness.dart';
import '../../support/fake_auth.dart';

void main() {
  Future<void> fill(WidgetTester tester, String key, String text) async {
    await tester.enterText(find.byKey(Key(key)), text);
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  Future<void> signUpWith(WidgetTester tester, String email) async {
    await fill(tester, 'auth-name', 'Nguyễn Thị Bình');
    await fill(tester, 'auth-email', email);
    await fill(tester, 'auth-password', 'matkhau456');
    await fill(tester, 'auth-confirm', 'matkhau456');
    await tapKey(tester, 'auth-agree');
    await tapKey(tester, 'auth-sign-up');
  }

  testWidgets('chưa đăng nhập thì mọi màn chuyển về màn mở đầu', (
    tester,
  ) async {
    await pumpNepNha(tester, location: AppPaths.today, auth: FakeAuthService());
    expect(find.byKey(const Key('stub-auth-start')), findsOneWidget);
    expect(find.byKey(const Key('stub-today')), findsNothing);
  });

  testWidgets('TC01 đăng ký bằng email đã dùng thì báo "email đã được dùng"', (
    tester,
  ) async {
    final auth = FakeAuthService.signedIn();
    await auth.signOut();
    await pumpNepNha(tester, location: AppPaths.signUp, auth: auth);
    await signUpWith(tester, 'an@example.com');
    expect(find.byKey(const Key('auth-error')), findsOneWidget);
    expect(find.text(AuthStrings.emailInUse), findsOneWidget);
    expect(auth.currentUser, isNull);
  });

  testWidgets('AC1 đăng ký email mới: tạo tài khoản rồi vào Hôm nay', (
    tester,
  ) async {
    final auth = FakeAuthService();
    await pumpNepNha(tester, location: AppPaths.signUp, auth: auth);
    await signUpWith(tester, 'binh@example.com');
    expect(find.byKey(const Key('stub-today')), findsOneWidget);
    expect(auth.currentUser?.email, 'binh@example.com');
    expect(auth.currentUser?.emailVerified, isFalse);
  });

  testWidgets('đăng ký kiểm tra dữ liệu trước khi gửi', (tester) async {
    final auth = FakeAuthService();
    await pumpNepNha(tester, location: AppPaths.signUp, auth: auth);
    await fill(tester, 'auth-email', 'khongphaiemail');
    await fill(tester, 'auth-password', 'ngan');
    await fill(tester, 'auth-confirm', 'khac');
    await tapKey(tester, 'auth-sign-up');
    expect(find.text(AuthStrings.nameRequired), findsOneWidget);
    expect(find.text(AuthStrings.emailInvalid), findsOneWidget);
    expect(find.text(AuthStrings.passwordShort), findsOneWidget);
    expect(find.text(AuthStrings.confirmMismatch), findsOneWidget);
    expect(auth.passwords, isEmpty);
  });

  testWidgets(
    'TC02 quên mật khẩu: gửi thư, đổi xong thì mật khẩu cũ bị từ chối',
    (tester) async {
      final auth = FakeAuthService.signedIn();
      await auth.signOut();
      await pumpNepNha(tester, location: AppPaths.signIn, auth: auth);

      await tapKey(tester, 'auth-forgot');
      await fill(tester, 'auth-reset-email', 'an@example.com');
      await tapKey(tester, 'auth-reset-send');
      expect(auth.resetSent, ['an@example.com']);
      expect(find.text(AuthStrings.resetSent), findsOneWidget);

      auth.completeReset('an@example.com', 'matkhaumoi789');
      await fill(tester, 'auth-email', 'an@example.com');
      await fill(tester, 'auth-password', 'matkhau123');
      await tapKey(tester, 'auth-sign-in');
      expect(find.text(AuthStrings.wrongCredentials), findsOneWidget);
      expect(auth.currentUser, isNull);

      await fill(tester, 'auth-password', 'matkhaumoi789');
      await tapKey(tester, 'auth-sign-in');
      expect(find.byKey(const Key('stub-today')), findsOneWidget);
    },
  );

  testWidgets('AC4 email không có tài khoản cũng báo chung "chưa đúng"', (
    tester,
  ) async {
    await pumpNepNha(
      tester,
      location: AppPaths.signIn,
      auth: FakeAuthService(),
    );
    await fill(tester, 'auth-email', 'ai@example.com');
    await fill(tester, 'auth-password', 'matkhau123');
    await tapKey(tester, 'auth-sign-in');
    expect(find.text(AuthStrings.wrongCredentials), findsOneWidget);
  });

  testWidgets('TC21 không có mạng: màn đăng nhập báo cần mạng', (tester) async {
    await pumpNepNha(
      tester,
      location: AppPaths.signIn,
      auth: FakeAuthService(offline: true),
    );
    await fill(tester, 'auth-email', 'an@example.com');
    await fill(tester, 'auth-password', 'matkhau123');
    await tapKey(tester, 'auth-sign-in');
    expect(find.text(AuthStrings.needNetwork), findsOneWidget);
  });

  testWidgets('lỗi ở màn Đăng nhập không còn khi sang màn Tạo tài khoản', (
    tester,
  ) async {
    await pumpNepNha(
      tester,
      location: AppPaths.signIn,
      auth: FakeAuthService(),
    );
    await fill(tester, 'auth-email', 'ai@example.com');
    await fill(tester, 'auth-password', 'matkhau123');
    await tapKey(tester, 'auth-sign-in');
    expect(find.byKey(const Key('auth-error')), findsOneWidget);
    await tester.tap(find.text(AuthStrings.noAccount));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('stub-auth-sign-up')), findsOneWidget);
    expect(find.byKey(const Key('auth-error')), findsNothing);
  });
}
