// Story 9.1 (màn Sao lưu), 9.3 (màn Tài khoản), TC21 (không mạng báo cần mạng).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/app/paths.dart';
import 'package:nepnha/app/router.dart';
import 'package:nepnha/presentation/account/ui/strings_vi.dart';
import 'package:nepnha/presentation/backup/controller/backup_controller.dart';
import 'package:nepnha/presentation/backup/ui/strings_vi.dart';
import 'package:nepnha_core/nepnha_core.dart';

import '../../features/today/today_harness.dart';
import '../../support/fake_auth.dart';
import '../../support/fake_backup_store.dart';

void main() {
  late FakeBackupStore store;
  late FakeAuthService auth;

  setUp(() {
    store = FakeBackupStore();
    auth = FakeAuthService.signedIn();
  });

  Future<ProviderContainer> open(WidgetTester tester, String location) =>
      pumpNepNha(
        tester,
        location: location,
        auth: auth,
        overrides: [backupStoreProvider.overrideWithValue(store)],
      );

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(Key(key)).first);
    await tester.tap(find.byKey(Key(key)).first);
    await tester.pumpAndSettle();
  }

  Future<FamilySnapshot> local(ProviderContainer c) =>
      c.read(familyRepositoryProvider).exportSnapshot();

  testWidgets('9.1 AC5 màn Sao lưu nhắc ảnh, ghi âm dùng .nepnha', (
    tester,
  ) async {
    await open(tester, AppPaths.backup);
    expect(find.text(BackupStrings.noMedia), findsOneWidget);
    expect(find.byKey(const Key('backup-empty')), findsOneWidget);
  });

  testWidgets('9.1 AC2 AC4 sao lưu, sửa dữ liệu, khôi phục lại bản cũ', (
    tester,
  ) async {
    final c = await open(tester, AppPaths.backup);
    final before = await local(c);
    await tapKey(tester, 'backup-now');
    expect(find.text(BackupStrings.backupDone), findsOneWidget);
    final id = (await store.list('u1')).single.id;
    expect(find.byKey(Key('backup-item-$id')), findsOneWidget);

    final emptied = FamilySnapshot(
      household: before.household,
      persons: const [],
      marriages: const [],
      deathDates: const [],
      dateSources: const [],
      recordings: const [],
      familyRules: before.familyRules,
      customRules: const [],
    );
    expect(
      await c.read(familyRepositoryProvider).replaceAll(emptied),
      isA<Ok>(),
    );
    expect((await local(c)).persons, isEmpty);

    await tapKey(tester, 'backup-restore-$id');
    await tapKey(tester, 'backup-restore-confirm');
    expect(find.text(BackupStrings.restoreDone), findsOneWidget);
    expect(await local(c), before);
  });

  testWidgets('9.1 AC1 email chưa xác minh thì báo lý do', (tester) async {
    auth = FakeAuthService.signedIn(verified: false);
    await open(tester, AppPaths.backup);
    await tapKey(tester, 'backup-now');
    expect(find.byKey(const Key('backup-error')), findsOneWidget);
    expect(store.docs, isEmpty);
  });

  testWidgets('TC21 không mạng: màn Sao lưu báo cần mạng, không lỗi', (
    tester,
  ) async {
    store.offline = true;
    await open(tester, AppPaths.backup);
    expect(find.text(BackupStrings.needNetwork), findsOneWidget);
    await tapKey(tester, 'backup-now');
    expect(find.text(BackupStrings.needNetwork), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TC21 không mạng: màn Tài khoản vẫn mở, thao tác báo cần mạng', (
    tester,
  ) async {
    auth = FakeAuthService.signedIn(verified: false, offline: true);
    await open(tester, AppPaths.account);
    expect(find.text('an@example.com'), findsOneWidget);
    await tapKey(tester, 'account-resend');
    expect(find.text(AccountStrings.needNetwork), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('9.3 mở Tài khoản từ menu Hôm nay, đi tới Sao lưu', (
    tester,
  ) async {
    await open(tester, AppPaths.today);
    await tapKey(tester, 'today-menu');
    await tapKey(tester, 'today-menu-account');
    expect(find.byKey(const Key('stub-account')), findsOneWidget);
    await tapKey(tester, 'account-backup');
    expect(find.byKey(const Key('stub-backup')), findsOneWidget);
  });

  testWidgets('9.3 AC1 sai mật khẩu thì không xóa gì', (tester) async {
    await open(tester, AppPaths.account);
    await store.markPending('u1', 'x', name: 'An');
    await tapKey(tester, 'account-delete');
    await tapKey(tester, 'account-delete-next');
    await tester.enterText(
      find.byKey(const Key('account-delete-password')),
      'sai',
    );
    await tapKey(tester, 'account-delete-confirm');
    expect(find.byKey(const Key('account-error')), findsOneWidget);
    expect(auth.deleted, 0);
    expect(store.under('u1'), isNotEmpty);
  });

  testWidgets(
    '9.3 AC2 AC3 AC4 TC06 xóa tài khoản: hết dữ liệu dưới users/{uid}, '
    'không đăng nhập lại được, xóa luôn dữ liệu máy',
    (tester) async {
      final c = await open(tester, AppPaths.backup);
      await tapKey(tester, 'backup-now');
      expect(store.under('u1'), isNotEmpty);

      c.read(routerProvider).go(AppPaths.account);
      await tester.pumpAndSettle();
      await tapKey(tester, 'account-delete');
      await tapKey(tester, 'account-delete-next');
      await tester.enterText(
        find.byKey(const Key('account-delete-password')),
        'matkhau123',
      );
      await tapKey(tester, 'account-delete-local');
      await tapKey(tester, 'account-delete-confirm');

      expect(store.under('u1'), isEmpty);
      expect(auth.deleted, 1);
      expect(await auth.signIn('an@example.com', 'matkhau123'), isA<Err>());
      expect((await local(c)).persons, isEmpty);
      expect(find.byKey(const Key('stub-auth-start')), findsOneWidget);
    },
  );
}
