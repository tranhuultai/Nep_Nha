// Story 9.1 (màn Sao lưu), 9.3 (màn Tài khoản), TC21 (không mạng báo cần mạng).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/app/dependency_injection/media_storage_providers.dart';
import 'package:nepnha/app/paths.dart';
import 'package:nepnha/app/router.dart';
import 'package:nepnha/domain/repositories/media_storage.dart';
import 'package:nepnha/infrastructure/storage/in_memory_media_storage.dart';
import 'package:nepnha/presentation/account/controller/account_controller.dart';
import 'package:nepnha/presentation/account/ui/strings_vi.dart';
import 'package:nepnha/presentation/auth/controller/auth_providers.dart';
import 'package:nepnha/presentation/backup/controller/backup_controller.dart';
import 'package:nepnha/presentation/backup/ui/strings_vi.dart';
import 'package:nepnha_core/nepnha_core.dart';

import '../../features/today/today_harness.dart';
import '../../support/failing_family_repository.dart';
import '../../support/fake_auth.dart';
import '../../support/fake_backup_store.dart';

void main() {
  late FakeBackupStore store;
  late FakeAuthService auth;

  setUp(() {
    store = FakeBackupStore();
    auth = FakeAuthService.signedIn();
  });

  Future<ProviderContainer> open(
    WidgetTester tester,
    String location, {
    List<Override> extra = const [],
  }) => pumpNepNha(
    tester,
    location: location,
    auth: auth,
    overrides: [backupStoreProvider.overrideWithValue(store), ...extra],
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

  // ---------------------------------------------------------------------
  // 9.3 fix PR #58: deleteAccount phải kiểm tra kết quả xóa dữ liệu máy.
  // Hợp đồng: deleted | deletedLocalKept | failed (DeleteAccountOutcome).
  // ---------------------------------------------------------------------

  /// Dữ liệu máy thật (không qua exportSnapshot vì có thể đang bị cho ném).
  FamilySnapshot real(ProviderContainer c, FailingFamilyRepository f) {
    c.read(familyRepositoryProvider); // bảo đảm f.inner đã được gán
    return f.inner.snapshot();
  }

  /// Mở Tài khoản, xóa theo luồng UI thật: Tiếp tục → mật khẩu → (tick) → Xóa.
  Future<void> deleteFlow(
    WidgetTester tester, {
    required String password,
    required bool wipe,
  }) async {
    await tapKey(tester, 'account-delete');
    await tapKey(tester, 'account-delete-next');
    await tester.enterText(
      find.byKey(const Key('account-delete-password')),
      password,
    );
    if (wipe) await tapKey(tester, 'account-delete-local');
    await tapKey(tester, 'account-delete-confirm');
  }

  // Mỗi ca: tài khoản server ĐÃ xóa nhưng xóa dữ liệu máy hỏng ở 1 trong 3 cách.
  final localWipeFailures =
      <({String name, FailingFamilyRepository Function() make, int calls})>[
        (
          name: 'replaceAll trả Err',
          make: () => FailingFamilyRepository(
            replaceAllMode: ReplaceAllMode.returnsErr,
          ),
          calls: 1,
        ),
        (
          name: 'replaceAll ném exception',
          make: () => FailingFamilyRepository(
            replaceAllMode: ReplaceAllMode.throwsError,
          ),
          calls: 1,
        ),
        (
          name: 'exportSnapshot ném exception khi xóa máy',
          make: () => FailingFamilyRepository(exportThrows: true),
          calls: 0,
        ),
      ];

  for (final f in localWipeFailures) {
    testWidgets(
      '9.3 fix PR #58 AC4 ${f.name}: tài khoản đã xóa, dữ liệu máy còn, '
      'báo deletedLocalKept, không báo "Đã xóa tài khoản."',
      (tester) async {
        final repo = f.make();
        final c = await open(
          tester,
          AppPaths.account,
          extra: [repo.providerOverride],
        );
        await store.markPending('u1', 'x', name: 'An');
        final before = real(c, repo);
        expect(before.persons, isNotEmpty);

        await deleteFlow(tester, password: 'matkhau123', wipe: true);

        // Phía server: tài khoản và dữ liệu đã xóa thật.
        expect(auth.deleted, 1);
        expect(store.under('u1'), isEmpty);
        // Phía máy: KHÔNG được mất dữ liệu khi xóa máy thất bại.
        expect(repo.replaceAllCalls, f.calls);
        expect(real(c, repo).persons, isNotEmpty);
        expect(real(c, repo), before);
        // UI: thông báo trung thực qua SnackBar gốc, vẫn thấy ở màn đăng nhập.
        expect(find.byKey(const Key('stub-auth-start')), findsOneWidget);
        expect(find.text(AccountStrings.deletedLocalKept), findsOneWidget);
        expect(find.text(AccountStrings.deleted), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('9.3 fix PR #58 AC4 xóa máy thành công: báo "Đã xóa tài khoản.", '
      'dữ liệu máy trống, không báo deletedLocalKept', (tester) async {
    final repo = FailingFamilyRepository(); // passThrough = kho thật
    final c = await open(
      tester,
      AppPaths.account,
      extra: [repo.providerOverride],
    );
    expect(real(c, repo).persons, isNotEmpty);

    await deleteFlow(tester, password: 'matkhau123', wipe: true);

    expect(auth.deleted, 1);
    expect(repo.replaceAllCalls, 1);
    expect(real(c, repo).persons, isEmpty);
    expect(find.byKey(const Key('stub-auth-start')), findsOneWidget);
    expect(find.text(AccountStrings.deleted), findsOneWidget);
    expect(find.text(AccountStrings.deletedLocalKept), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('9.3 fix PR #58 AC4 không tick xóa máy: không gọi replaceAll, '
      'báo "Đã xóa tài khoản.", dữ liệu máy còn nguyên có chủ đích', (
    tester,
  ) async {
    final repo = FailingFamilyRepository();
    final c = await open(
      tester,
      AppPaths.account,
      extra: [repo.providerOverride],
    );
    final before = real(c, repo);
    expect(before.persons, isNotEmpty);

    await deleteFlow(tester, password: 'matkhau123', wipe: false);

    expect(auth.deleted, 1);
    expect(repo.replaceAllCalls, 0);
    expect(real(c, repo), before);
    expect(find.byKey(const Key('stub-auth-start')), findsOneWidget);
    expect(find.text(AccountStrings.deleted), findsOneWidget);
    expect(find.text(AccountStrings.deletedLocalKept), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    '9.3 fix PR #58 AC1 sai mật khẩu dù đã tick xóa máy: không xóa gì, '
    'không đụng dữ liệu máy, không thông báo xóa',
    (tester) async {
      final repo = FailingFamilyRepository();
      final c = await open(
        tester,
        AppPaths.account,
        extra: [repo.providerOverride],
      );
      await store.markPending('u1', 'x', name: 'An');
      final before = real(c, repo);

      await deleteFlow(tester, password: 'sai', wipe: true);

      expect(auth.deleted, 0);
      expect(repo.replaceAllCalls, 0);
      expect(real(c, repo), before);
      expect(real(c, repo).persons, isNotEmpty);
      expect(store.under('u1'), isNotEmpty);
      expect(find.byKey(const Key('account-error')), findsOneWidget);
      expect(find.byKey(const Key('stub-account')), findsOneWidget);
      expect(find.text(AccountStrings.deleted), findsNothing);
      expect(find.text(AccountStrings.deletedLocalKept), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  // ---- Mức controller (không qua UI): giá trị DeleteAccountOutcome ----

  ProviderContainer controllerEnv(
    FailingFamilyRepository repo, {
    MediaStorage? media,
  }) {
    final c = makeFamilyContainer(
      clock: defaultClock(),
      extra: [
        authServiceProvider.overrideWithValue(auth),
        backupStoreProvider.overrideWithValue(store),
        repo.providerOverride,
        if (media != null) mediaStorageProvider.overrideWithValue(media),
      ],
    );
    // Giữ controller autoDispose sống suốt lời gọi.
    c.listen(accountControllerProvider, (_, _) {});
    return c;
  }

  test(
    '9.3 fix PR #58 controller: sai mật khẩu → failed, không động máy',
    () async {
      final repo = FailingFamilyRepository();
      final c = controllerEnv(repo);
      final before = real(c, repo);

      final out = await c
          .read(accountControllerProvider.notifier)
          .deleteAccount('sai', wipeLocal: true);

      expect(out, DeleteAccountOutcome.failed);
      expect(auth.deleted, 0);
      expect(repo.replaceAllCalls, 0);
      expect(real(c, repo), before);
      expect(c.read(accountControllerProvider).error, isA<WrongPassword>());
    },
  );

  test('9.3 fix PR #58 controller: xóa máy Ok → deleted, máy trống', () async {
    final repo = FailingFamilyRepository();
    final c = controllerEnv(repo);

    final out = await c
        .read(accountControllerProvider.notifier)
        .deleteAccount('matkhau123', wipeLocal: true);

    expect(out, DeleteAccountOutcome.deleted);
    expect(auth.deleted, 1);
    expect(repo.replaceAllCalls, 1);
    expect(real(c, repo).persons, isEmpty);
  });

  test(
    '9.3 fix PR #58 controller: không xóa máy → deleted, 0 lần replaceAll',
    () async {
      final repo = FailingFamilyRepository();
      final c = controllerEnv(repo);
      final before = real(c, repo);

      final out = await c
          .read(accountControllerProvider.notifier)
          .deleteAccount('matkhau123', wipeLocal: false);

      expect(out, DeleteAccountOutcome.deleted);
      expect(auth.deleted, 1);
      expect(repo.replaceAllCalls, 0);
      expect(real(c, repo), before);
    },
  );

  for (final f in localWipeFailures) {
    test(
      '9.3 fix PR #58 controller: ${f.name} → deletedLocalKept, máy còn',
      () async {
        final repo = f.make();
        final c = controllerEnv(repo);
        final before = real(c, repo);

        final out = await c
            .read(accountControllerProvider.notifier)
            .deleteAccount('matkhau123', wipeLocal: true);

        expect(out, DeleteAccountOutcome.deletedLocalKept);
        expect(auth.deleted, 1);
        expect(repo.replaceAllCalls, f.calls);
        expect(real(c, repo), before);
      },
    );
  }

  /// Gắn một ảnh và một bản ghi âm thật vào gia phả; trả hai đường dẫn media.
  Future<List<String>> attachMedia(
    ProviderContainer c,
    InMemoryMediaStorage media, [
    FailingFamilyRepository? failing,
  ]) async {
    final photo = switch (await media.saveBytes([1], extension: 'jpg')) {
      Ok(:final value) => value,
      Err() => fail('không lưu được ảnh'),
    };
    final audio = switch (await media.saveBytes([2], extension: 'm4a')) {
      Ok(:final value) => value,
      Err() => fail('không lưu được ghi âm'),
    };
    final repo = c.read(familyRepositoryProvider);
    // Gắn media khi kho đang passThrough, rồi trả lại chế độ lỗi + đếm lại.
    final mode = failing?.replaceAllMode;
    failing?.replaceAllMode = ReplaceAllMode.passThrough;
    final s = repo.snapshot();
    final p = s.persons.first;
    final saved = await repo.replaceAll(
      s.copyWith(
        persons: [
          p.copyWith(photoPath: photo),
          ...s.persons.skip(1),
        ],
        recordings: [
          ...s.recordings,
          Recording(
            id: 'rec-xoa',
            tellerId: p.id,
            subjectId: p.id,
            filePath: audio,
            consentRecorded: true,
            durationSeconds: 3,
            createdAt: DateTime.utc(2026, 12, 5),
          ),
        ],
      ),
    );
    if (failing != null) {
      failing.replaceAllMode = mode!;
      failing.replaceAllCalls = 0;
    }
    expect(saved, isA<Ok<void>>());
    return [photo, audio];
  }

  test(
    '9.3 controller: xóa máy Ok → xóa luôn ảnh, ghi âm trong media/',
    () async {
      final media = InMemoryMediaStorage();
      final c = controllerEnv(FailingFamilyRepository(), media: media);
      final paths = await attachMedia(c, media);
      for (final p in paths) {
        expect(await media.exists(p), isTrue);
      }

      final out = await c
          .read(accountControllerProvider.notifier)
          .deleteAccount('matkhau123', wipeLocal: true);

      expect(out, DeleteAccountOutcome.deleted);
      for (final p in paths) {
        expect(await media.exists(p), isFalse, reason: p);
      }
    },
  );

  test('9.3 controller: không tick xóa máy → giữ nguyên tệp media', () async {
    final media = InMemoryMediaStorage();
    final c = controllerEnv(FailingFamilyRepository(), media: media);
    final paths = await attachMedia(c, media);

    await c
        .read(accountControllerProvider.notifier)
        .deleteAccount('matkhau123', wipeLocal: false);

    for (final p in paths) {
      expect(await media.exists(p), isTrue, reason: p);
    }
  });

  for (final throws in [false, true]) {
    test('9.3 fix F1 controller: xóa một tệp media ${throws ? 'ném lỗi' : 'trả Err'} '
        '→ deletedMediaKept, vẫn xóa các tệp còn lại', () async {
      final inner = InMemoryMediaStorage();
      final media = _DeleteFailsOnce(inner, throws: throws);
      final repo = FailingFamilyRepository();
      final c = controllerEnv(repo, media: media);
      final paths = await attachMedia(c, inner);
      media.failOn = paths.first;

      final out = await c
          .read(accountControllerProvider.notifier)
          .deleteAccount('matkhau123', wipeLocal: true);

      expect(out, DeleteAccountOutcome.deletedMediaKept);
      expect(auth.deleted, 1, reason: 'tài khoản trên mạng đã xóa');
      expect(real(c, repo).persons, isEmpty);
      expect(media.attempted, containsAll(paths));
      expect(await inner.exists(paths.first), isTrue);
      expect(await inner.exists(paths.last), isFalse);
    });
  }

  test('9.3 fix F1 controller: replaceAll trả Err (có media) → '
      'deletedLocalKept, DB và tệp media còn nguyên (chống hồi quy)', () async {
    final inner = InMemoryMediaStorage();
    final repo = FailingFamilyRepository(
      replaceAllMode: ReplaceAllMode.returnsErr,
    );
    final c = controllerEnv(repo, media: inner);
    final paths = await attachMedia(c, inner, repo);
    final before = real(c, repo);

    final out = await c
        .read(accountControllerProvider.notifier)
        .deleteAccount('matkhau123', wipeLocal: true);

    expect(out, DeleteAccountOutcome.deletedLocalKept);
    expect(out, isNot(DeleteAccountOutcome.deletedMediaKept));
    expect(real(c, repo), before);
    for (final p in paths) {
      expect(await inner.exists(p), isTrue, reason: p);
    }
  });

  test('9.3 explicit wipe deletes orphan media after restore', () async {
    final media = InMemoryMediaStorage();
    final c = controllerEnv(FailingFamilyRepository(), media: media);
    final paths = await attachMedia(c, media);
    final orphan = (await media.saveBytes([9], extension: 'jpg')
        as Ok<String>).value;
    expect(await media.exists(orphan), isTrue);
    final out = await c.read(accountControllerProvider.notifier)
        .deleteAccount('matkhau123', wipeLocal: true);
    expect(out, DeleteAccountOutcome.deleted);
    for (final p in [...paths, orphan]) {
      expect(await media.exists(p), isFalse);
    }
  });

  test('9.3 no wipe retains orphan media', () async {
    final media = InMemoryMediaStorage();
    final c = controllerEnv(FailingFamilyRepository(), media: media);
    final orphan = (await media.saveBytes([9], extension: 'jpg')
        as Ok<String>).value;
    final out = await c.read(accountControllerProvider.notifier)
        .deleteAccount('matkhau123', wipeLocal: false);
    expect(out, DeleteAccountOutcome.deleted);
    expect(await media.exists(orphan), isTrue);
  });

  test('9.3 orphan delete failure is reported, other files still removed', () async {
    final inner = InMemoryMediaStorage();
    final media = _DeleteFailsOnce(inner, throws: false);
    final c = controllerEnv(FailingFamilyRepository(), media: media);
    final paths = await attachMedia(c, inner);
    final orphan = (await inner.saveBytes([9], extension: 'jpg')
        as Ok<String>).value;
    media.failOn = orphan;
    final out = await c.read(accountControllerProvider.notifier)
        .deleteAccount('matkhau123', wipeLocal: true);
    expect(out, DeleteAccountOutcome.deletedMediaKept);
    expect(await inner.exists(orphan), isTrue);
    for (final p in paths) {
      expect(await inner.exists(p), isFalse);
    }
  });

  // Widget: nhánh (b) DB đã xóa, chỉ media lỗi -> chuỗi KHÔNG được nói
  // "vẫn còn nguyên" (sai sự thật vì gia phả/ngày giỗ đã xóa).
  testWidgets('9.3 fix F1 widget: media xóa lỗi → snackbar deletedMediaKept, '
      'không chứa "vẫn còn nguyên", không deletedLocalKept', (tester) async {
    final inner = InMemoryMediaStorage();
    final media = _DeleteFailsOnce(inner, throws: false);
    final repo = FailingFamilyRepository();
    final c = await open(
      tester,
      AppPaths.account,
      extra: [
        repo.providerOverride,
        mediaStorageProvider.overrideWithValue(media),
      ],
    );
    final paths = await attachMedia(c, inner);
    media.failOn = paths.first;

    await deleteFlow(tester, password: 'matkhau123', wipe: true);

    expect(auth.deleted, 1);
    expect(real(c, repo).persons, isEmpty);
    expect(find.byKey(const Key('stub-auth-start')), findsOneWidget);
    expect(find.text(AccountStrings.deletedMediaKept), findsOneWidget);
    expect(find.textContaining('vẫn còn nguyên'), findsNothing);
    expect(find.text(AccountStrings.deletedLocalKept), findsNothing);
    expect(find.text(AccountStrings.deleted), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('9.3 fix F1 widget: replaceAll lỗi (có media) → snackbar '
      'deletedLocalKept, không deletedMediaKept', (tester) async {
    final inner = InMemoryMediaStorage();
    final repo = FailingFamilyRepository(
      replaceAllMode: ReplaceAllMode.returnsErr,
    );
    final c = await open(
      tester,
      AppPaths.account,
      extra: [
        repo.providerOverride,
        mediaStorageProvider.overrideWithValue(inner),
      ],
    );
    await attachMedia(c, inner, repo);

    await deleteFlow(tester, password: 'matkhau123', wipe: true);

    expect(auth.deleted, 1);
    expect(find.byKey(const Key('stub-auth-start')), findsOneWidget);
    expect(find.text(AccountStrings.deletedLocalKept), findsOneWidget);
    expect(find.text(AccountStrings.deletedMediaKept), findsNothing);
    expect(find.text(AccountStrings.deleted), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

/// Kho media mà xóa đúng một đường dẫn thì lỗi (trả Err hoặc ném).
final class _DeleteFailsOnce implements MediaInventory {
  _DeleteFailsOnce(this.inner, {required this.throws});

  final InMemoryMediaStorage inner;
  final bool throws;
  String? failOn;
  final attempted = <String>{};

  @override
  Future<Result<List<String>>> listStoredMediaPaths() =>
      inner.listStoredMediaPaths();

  @override
  Future<Result<void>> delete(String p) async {
    attempted.add(p);
    if (p != failOn) return inner.delete(p);
    if (throws) throw StateError('đĩa hỏng');
    return const Err(Unknown('đĩa hỏng'));
  }

  @override
  Future<Result<String>> importFile(String p) => inner.importFile(p);

  @override
  Future<Result<String>> saveBytes(List<int> b, {required String extension}) =>
      inner.saveBytes(b, extension: extension);

  @override
  Future<Result<String>> absolutePath(String p) => inner.absolutePath(p);

  @override
  Future<bool> exists(String p) => inner.exists(p);
}
