// Story 8.3 · màn Xuất, nhập .nepnha: mật khẩu, chia sẻ, khôi phục, hỏi gộp. Dữ liệu hư cấu.
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/app/dependency_injection/media_storage_providers.dart';
import 'package:nepnha/app/strings_common_vi.dart';
import 'package:nepnha/app/theme.dart';
import 'package:nepnha/data/stores/family_integrity.dart';
import 'package:nepnha/features/export/nepnha/nepnha_controller.dart';
import 'package:nepnha/features/export/nepnha/nepnha_screen.dart';
import 'package:nepnha/features/export/nepnha/strings_vi.dart';
import 'package:nepnha/features/family_rules/controller/family_rules_controller.dart';
import 'package:nepnha/infrastructure/storage/in_memory_media_storage.dart';
import 'package:nepnha/services/nepnha_archive_service.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/fakes.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import '../../family_rules/family_rules_harness.dart';

const recordingPath = 'media/ghi-am/16fa222f.m4a';
final service = NepnhaArchiveService(iterations: 1000);
final clock = FixedClock(DateTime.utc(2027, 1, 5, 17, 30)); // 06/01 giờ VN

class Harness {
  final shared = <({Uint8List bytes, String name})>[];
  Uint8List? pickBytes;
  final media = InMemoryMediaStorage();
  late ProviderContainer container;

  FamilySnapshot get stored =>
      container.read(inMemoryFamilyStoreProvider).snapshot;

  Future<void> pump(WidgetTester tester, {FamilySnapshot? snapshot}) async {
    tester.view.physicalSize = const Size(480, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storeOverride(snapshot ?? sampleFamily()),
          familyClockProvider.overrideWithValue(clock),
          nepnhaArchiveServiceProvider.overrideWithValue(service),
          nepnhaSharerProvider.overrideWithValue(
            (bytes, name) async => shared.add((bytes: bytes, name: name)),
          ),
          nepnhaPickerProvider.overrideWithValue(() async => pickBytes),
          mediaStorageProvider.overrideWithValue(media),
          mediaReaderProvider.overrideWithValue(
            (p) async => p == recordingPath ? [1, 2, 3] : null,
          ),
        ],
        child: MaterialApp(
          theme: buildNepNhaTheme(),
          locale: const Locale('vi'),
          supportedLocales: const [Locale('vi')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const NepnhaScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    container = ProviderScope.containerOf(
      tester.element(find.byType(NepnhaScreen)),
    );
  }
}

/// Mã hóa, dẫn khóa chạy ngoài vùng thời gian giả: chờ thật rồi dựng lại.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pumpAndSettle();
  }
}

Future<void> enterPassword(
  WidgetTester tester,
  String pw, {
  String? again,
}) async {
  await tester.enterText(find.byKey(const Key('nepnha-password')), pw);
  if (again != null) {
    await tester.enterText(
      find.byKey(const Key('nepnha-password-again')),
      again,
    );
  }
  await tester.tap(find.byKey(const Key('nepnha-password-ok')));
  await tester.pumpAndSettle();
}

Future<NepnhaContent> unpack(Uint8List bytes, {String? password}) async =>
    ((await service.unpack(
      bytes,
      password: password,
    )) as Ok<NepnhaContent>).value;

void main() {
  testWidgets(
    'AC2: Sao lưu bắt buộc mật khẩu đủ dài, nhập lại khớp; tệp mã hóa được chia sẻ',
    (tester) async {
      final h = Harness();
      await h.pump(tester);
      await tester.tap(find.byKey(const Key('nepnha-backup')));
      await tester.pumpAndSettle();

      await enterPassword(tester, '', again: '');
      expect(find.text(NepnhaStrings.passwordEmpty), findsOneWidget);
      await enterPassword(tester, 'abc', again: 'abc');
      expect(find.text(NepnhaStrings.passwordShort), findsOneWidget);
      await enterPassword(tester, 'matkhau1', again: 'matkhau2');
      expect(find.text(NepnhaStrings.passwordMismatch), findsOneWidget);
      expect(h.shared, isEmpty);

      await enterPassword(tester, 'matkhau1', again: 'matkhau1');
      await settle(tester);
      expect(h.shared, hasLength(1));
      expect(h.shared.single.name, 'nep-nha-sao-luu-2027-01-06.nepnha');
      expect(NepnhaArchiveService.isEncrypted(h.shared.single.bytes), isTrue);
      final c = await tester.runAsync(
        () => unpack(h.shared.single.bytes, password: 'matkhau1'),
      );
      expect(c!.mode, NepnhaMode.full);
      expect(c.snapshot, sampleFamily());
      expect(find.text(NepnhaStrings.shared), findsOneWidget);
    },
  );

  testWidgets(
    'AC3: Gửi họ hàng không mật khẩu, mặc định bỏ media người còn sống',
    (tester) async {
      final h = Harness();
      await h.pump(tester);
      await tester.tap(find.byKey(const Key('nepnha-relatives')));
      await tester.pumpAndSettle();
      await enterPassword(tester, '');
      await settle(tester);
      expect(h.shared.single.name, 'nep-nha-gui-ho-hang-2027-01-06.nepnha');
      expect(NepnhaArchiveService.isEncrypted(h.shared.single.bytes), isFalse);
      final c = await tester.runAsync(() => unpack(h.shared.single.bytes));
      expect(c!.snapshot.personById(hoaId)!.birthYear, isNull);
      expect(c.snapshot.recordings, isEmpty);

      await tester.tap(find.byKey(const Key('nepnha-living-media')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('nepnha-relatives')));
      await tester.pumpAndSettle();
      await enterPassword(tester, '');
      await settle(tester);
      final withMedia = await tester.runAsync(
        () => unpack(h.shared.last.bytes),
      );
      expect(withMedia!.snapshot.recordings, sampleFamily().recordings);
    },
  );

  testWidgets(
    'AC4: khôi phục sao lưu: sai mật khẩu báo lỗi, đúng thì hỏi rồi thay toàn bộ',
    (tester) async {
      final backup = sampleFamily().copyWith(
        persons: [
          ...sampleFamily().persons,
          const Person(
            id: 'chau-moi',
            fullName: 'Trần Văn Mới',
            gender: Gender.male,
          ),
        ],
      );
      final h = Harness();
      final bytes = await service.pack(
        mode: NepnhaMode.full,
        snapshot: backup,
        readMedia: (p) async => [1, 2, 3],
        createdAtUtc: clock.nowUtc(),
        password: 'matkhau1',
      );
      h.pickBytes = (bytes as Ok<Uint8List>).value;
      await h.pump(tester);

      await tester.tap(find.byKey(const Key('nepnha-import')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('nepnha-password-again')), findsNothing);
      await enterPassword(tester, 'sai-roi');
      await settle(tester);
      expect(find.text(CommonStrings.failureWrongPassword), findsOneWidget);
      expect(h.stored, sampleFamily());

      await tester.tap(find.byKey(const Key('nepnha-import')));
      await tester.pumpAndSettle();
      await enterPassword(tester, 'matkhau1');
      await settle(tester);
      expect(find.byKey(const Key('nepnha-replace-dialog')), findsOneWidget);
      await tester.tap(find.byKey(const Key('nepnha-replace')));
      await settle(tester);

      expect(h.stored.personById('chau-moi'), isNotNull);
      final path = h.stored.recordings.single.filePath;
      expect(path, isNot(recordingPath));
      expect(h.media.files[path], [1, 2, 3]);
      expect(
        find.text(NepnhaStrings.imported(backup.persons.length)),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'AC4: tệp họ hàng có người trùng thì hỏi gộp; gộp thì không nhân đôi',
    (tester) async {
      final h = Harness();
      final bytes = await service.pack(
        mode: NepnhaMode.relatives,
        snapshot: sampleFamily(),
        readMedia: (p) async => null,
        createdAtUtc: clock.nowUtc(),
      );
      h.pickBytes = (bytes as Ok<Uint8List>).value;
      await h.pump(tester);
      await tester.tap(find.byKey(const Key('nepnha-import')));
      await settle(tester);

      expect(find.byKey(const Key('nepnha-merge-dialog')), findsOneWidget);
      expect(
        find.text(NepnhaStrings.mergePair('Trần Văn Khang', 'Trần Văn Khang')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('nepnha-merge-ok')));
      await settle(tester);
      expect(h.stored.persons.toSet(), sampleFamily().persons.toSet());
      expect(integrityProblem(h.stored), isNull);
    },
  );

  testWidgets(
    'tệp không phải .nepnha → báo tệp không đọc được, không đổi dữ liệu',
    (tester) async {
      final h = Harness()..pickBytes = Uint8List.fromList([1, 2, 3, 4]);
      await h.pump(tester);
      await tester.tap(find.byKey(const Key('nepnha-import')));
      await settle(tester);
      expect(find.text(NepnhaStrings.wrongFile), findsOneWidget);
      expect(h.stored, sampleFamily());
    },
  );

  testWidgets('hủy chọn tệp thì không làm gì', (tester) async {
    final h = Harness();
    await h.pump(tester);
    await tester.tap(find.byKey(const Key('nepnha-import')));
    await settle(tester);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('360 dp, cỡ chữ 2.0: cuộn hết màn không tràn', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: buildNepNhaTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: const NepnhaScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.byKey(const Key('nepnha-import')),
      find.byType(ListView),
      const Offset(0, -200),
    );
    expect(tester.takeException(), isNull);
  });
}
