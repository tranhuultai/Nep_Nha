import 'package:nepnha/services/restore_grace.dart';
import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/dependency_injection/bootstrap.dart'; // ignore: unused_import
import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/app/dependency_injection/media_storage_providers.dart';
import 'package:nepnha/app/dependency_injection/person_providers.dart';
import 'package:nepnha/app/dependency_injection/recording_providers.dart';
import 'package:nepnha/app/paths.dart';
import 'package:nepnha/app/router.dart';
import 'package:nepnha/data/repositories/store_family_repository.dart';
import 'package:nepnha/data/stores/family_integrity.dart';
import 'package:nepnha/domain/repositories/family_repository.dart';
import 'package:nepnha/presentation/backup/controller/backup_controller.dart';
import 'package:nepnha/presentation/backup/ui/strings_vi.dart';
import 'package:nepnha/presentation/recording/ui/strings_vi.dart';
import 'package:nepnha/services/backup_service.dart';
import 'package:nepnha/data/stores/restore_grace.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import '../../data/fake_media_storage.dart';
import '../../features/today/today_harness.dart';
import '../../support/fake_auth.dart';
import '../../support/fake_backup_store.dart';

Recording _rec(
  String id,
  String path, {
  String teller = hoaId,
  String subject = khangId,
}) => Recording(
  id: id,
  tellerId: teller,
  subjectId: subject,
  filePath: path,
  consentRecorded: true,
  durationSeconds: 60,
  createdAt: DateTime.utc(2026, 12, 1, 8),
);

const _r1Id = '10000000-0000-4000-8000-0000000000a1';
const _r2Id = '10000000-0000-4000-8000-0000000000a2';
const _r3Id = '10000000-0000-4000-8000-0000000000a3';
const _r4Id = '10000000-0000-4000-8000-0000000000a4';
const _r5Id = '10000000-0000-4000-8000-0000000000a5';
const _r6Id = '10000000-0000-4000-8000-0000000000a6';
const _x1 = '20000000-0000-4000-8000-000000000001';
const _x2 = '20000000-0000-4000-8000-000000000002';
const _x3 = '20000000-0000-4000-8000-000000000003';

/// Grace ghi lại lượt gọi; [onStart] chạy NGAY khi `start` được gọi (để kiểm thứ tự với replaceAll).
final class _SpyGrace implements RestoreGrace {
  _SpyGrace({this.onStart});
  final inner = InMemoryRestoreGrace();
  final void Function()? onStart;
  final starts = <DateTime>[];
  int clears = 0;

  @override
  Future<void> start(DateTime now) async {
    starts.add(now);
    onStart?.call();
    await inner.start(now);
  }

  @override
  Future<bool> active(DateTime now) => inner.active(now);

  @override
  Future<void> clear() async {
    clears++;
    await inner.clear();
  }
}

/// FamilyRepository mà replaceAll luôn lỗi (mô phỏng vi phạm toàn vẹn/IO ở tầng ghi).
final class _FailingReplace implements FamilyRepository {
  _FailingReplace(this._inner);
  final FamilyRepository _inner;
  int replaceCalls = 0;

  @override
  FamilySnapshot snapshot() => _inner.snapshot();
  @override
  Stream<FamilySnapshot> watch() => _inner.watch();
  @override
  Future<FamilySnapshot> exportSnapshot() => _inner.exportSnapshot();
  @override
  Future<Result<void>> replaceAll(FamilySnapshot s) async {
    replaceCalls++;
    return const Err(Unknown('giả lập: replaceAll vi phạm toàn vẹn'));
  }
}

String _h(FakeMediaStorage m, String p) => sha256.convert(m.inner.files[p]!).toString();

void main() {
  late FakeBackupStore store;
  late FakeAuthService auth;
  late FakeMediaStorage media;
  late _SpyGrace grace;

  setUp(() {
    store = FakeBackupStore();
    auth = FakeAuthService.signedIn();
    media = FakeMediaStorage();
    grace = _SpyGrace();
  });

  Future<ProviderContainer> open(
    WidgetTester tester,
    String location, {
    FamilySnapshot? snapshot,
    List<Override> extra = const [],
    RestoreGrace? g,
  }) => pumpNepNha(
    tester,
    location: location,
    auth: auth,
    snapshot: snapshot,
    overrides: [
      backupStoreProvider.overrideWithValue(store),
      mediaStorageProvider.overrideWithValue(media),
      restoreGraceProvider.overrideWithValue(g ?? grace),
      ...extra,
    ],
  );

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(Key(key)).first);
    await tester.tap(find.byKey(Key(key)).first);
    await tester.pumpAndSettle();
  }

  Future<String> newFile(String ext, int seed) async =>
      (await media.saveBytes([seed, seed + 1, 200 - seed], extension: ext) as Ok<String>).value;

  /// Toàn bộ chữ trong hộp thoại đang mở.
  String dialogText(WidgetTester tester) => tester
      .widgetList<Text>(find.descendant(of: find.byType(AlertDialog), matching: find.byType(Text)))
      .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '')
      .join(' ');

  bool hasNumber(String text, int n) => RegExp('(?<![0-9])$n(?![0-9])').hasMatch(text);

  testWidgets('Từ chối liên kết tới tệp đang có nhưng chưa xác minh chủ', (tester) async {
    final path = await newFile('m4a', 11);
    final current = sampleFamily().copyWith(recordings: const []);
    await BackupService(store, auth).backup(current.copyWith(recordings: [_rec(_r1Id, path)]));
    final c = await open(tester, AppPaths.backup, snapshot: current);
    final id = (await store.list('u1')).single.id;
    await tapKey(tester, 'backup-restore-$id');
    expect(find.byKey(const Key('backup-restore-confirm')), findsNothing);
    expect(find.textContaining('chưa xác định được thuộc về ai'), findsOneWidget);
    expect(c.read(familyStoreProvider).snapshot, current);
    expect(grace.starts, isEmpty);
  });

  testWidgets(
    '(3) AC#h giữ banner noMedia; hộp xác nhận KHÔNG còn câu "Ảnh, ghi âm trên máy không đổi.", '
    'nhắc xuất .nepnha và thời hạn 30 ngày',
    (tester) async {
      await open(tester, AppPaths.backup);
      await tapKey(tester, 'backup-now');
      final id = (await store.list('u1')).single.id;

      expect(find.byKey(const Key('backup-no-media')), findsOneWidget);
      expect(find.text(BackupStrings.noMedia), findsOneWidget);

      await tapKey(tester, 'backup-restore-$id');
      expect(find.text(BackupStrings.restoreTitle), findsOneWidget);
      final text = dialogText(tester);
      expect(
        text,
        isNot(contains('Ảnh, ghi âm trên máy không đổi.')),
        reason: 'FINDING F2: câu này sai với DÒNG ghi âm/ảnh; phải bỏ/sửa (P4 thông báo đúng sự thật)',
      );
      expect(text, contains('.nepnha'), reason: 'nhắc xuất .nepnha trước');
      expect(text, contains('tệp có thể thiếu'));
      expect(find.byKey(const Key('backup-restore-confirm')), findsOneWidget);
      await tapKey(tester, 'backup-restore-confirm');
      expect(find.text(BackupStrings.restoreDone), findsOneWidget);
    },
  );

  testWidgets(
    '(a)(b) AC#a AC#b máy A: sao lưu có R1 → thêm R2 + ảnh mới → khôi phục: R1, R2 còn dòng, ảnh mới còn; '
    'sha256 + tồn tại các tệp không đổi kể cả sau cleanUpMediaUnlessGrace trong ân hạn; start TRƯỚC replaceAll',
    (tester) async {
      final r1 = await newFile('m4a', 10);
      final oldPhoto = await newFile('jpg', 40);
      final khang = sampleFamily().personById(khangId)!;
      final snapA = sampleFamily().copyWith(
        persons: [
          for (final p in sampleFamily().persons) p.id == khangId ? khang.copyWith(photoPath: oldPhoto) : p,
        ],
        recordings: [_rec(_r1Id, r1)],
      );
      late ProviderContainer c;
      List<String>? idsAtStart;
      grace = _SpyGrace(
        onStart: () => idsAtStart = c.read(familyRepositoryProvider).snapshot().recordings.map((r) => r.id).toList(),
      );
      c = await open(tester, AppPaths.backup, snapshot: snapA);
      await tapKey(tester, 'backup-now');
      final id = (await store.list('u1')).single.id;

      final r2 = await newFile('m4a', 70);
      final newPhoto = await newFile('jpg', 100);
      await c.read(recordingRepositoryProvider).save(_rec(_r2Id, r2));
      await c.read(personRepositoryProvider).save(khang.copyWith(photoPath: newPhoto));
      final watched = [r1, r2, oldPhoto, newPhoto];
      final before = {for (final p in watched) p: _h(media, p)};

      await tapKey(tester, 'backup-restore-$id');
      await tapKey(tester, 'backup-restore-confirm');

      expect(find.text(BackupStrings.restoreDone), findsOneWidget);
      expect(find.byKey(const Key('backup-error')), findsNothing);
      final now = await c.read(familyRepositoryProvider).exportSnapshot();
      expect(now.recordings.map((r) => r.id).toSet(), {_r1Id, _r2Id}, reason: 'AC#a R1 và R2 còn dòng');
      expect(now.personById(khangId)!.photoPath, newPhoto, reason: 'ảnh mới còn');
      expect(grace.starts, hasLength(1));
      expect(idsAtStart, containsAll([_r1Id, _r2Id]), reason: 'grace.start chạy TRƯỚC khi replaceAll đổi dữ liệu');

      await cleanUpMediaUnlessGrace(
        store: c.read(familyStoreProvider),
        media: media,
        candidates: media.inner.files.keys.toList(),
        isProtected: () => grace.active(DateTime.now()),
      );
      expect({for (final p in watched) p: _h(media, p)}, before, reason: 'AC#b byte không đổi');
      for (final p in watched) {
        expect(await media.exists(p), isTrue, reason: p);
      }
      expect(media.deleteCalls, isEmpty);
    },
  );

  testWidgets(
    '(c) AC#c thành viên hiện tại KHÔNG có trong bản cũ: hộp thoại hiện đúng SỐ LƯỢNG (giữ 4 ghi âm, 1 ảnh; '
    'ngoài bản sao lưu 2 ghi âm, 3 ảnh); dòng bị bỏ; tệp còn nguyên trong ân hạn; dữ liệu gia phả = bản khôi phục',
    (tester) async {
      final r1 = await newFile('m4a', 10);
      final snapA = sampleFamily().copyWith(recordings: [_rec(_r1Id, r1)]);
      expect((await BackupService(store, auth).backup(snapA)), isA<Ok<BackupInfo>>());

      final kp = await newFile('jpg', 20);
      final p1 = await newFile('jpg', 21);
      final p2 = await newFile('jpg', 22);
      final p3 = await newFile('jpg', 23);
      final r2 = await newFile('m4a', 30);
      final r3 = await newFile('m4a', 31);
      final r4 = await newFile('m4a', 32);
      final r5 = await newFile('m4a', 33);
      final r6 = await newFile('m4a', 34);
      final khang = snapA.personById(khangId)!;
      Person x(String id, String photo) => Person(id: id, fullName: 'Người mới $id', photoPath: photo);
      final snapB = snapA.copyWith(
        persons: [
          for (final p in snapA.persons) p.id == khangId ? khang.copyWith(photoPath: kp) : p,
          x(_x1, p1),
          x(_x2, p2),
          x(_x3, p3),
        ],
        recordings: [
          _rec(_r1Id, r1),
          _rec(_r2Id, r2),
          _rec(_r5Id, r5, teller: khangId, subject: hoaId),
          _rec(_r6Id, r6, teller: maiId),
          _rec(_r3Id, r3, teller: _x1),
          _rec(_r4Id, r4, subject: _x2),
        ],
        marriages: const [],
        deathDates: const [],
        familyRules: snapA.familyRules.copyWith(tienThuongEnabled: !snapA.familyRules.tienThuongEnabled),
      );
      expect(integrityProblem(snapB), isNull, reason: 'điều kiện đầu của test');
      final c = await open(tester, AppPaths.backup, snapshot: snapB);
      final id = (await store.list('u1')).single.id;
      final allFiles = [kp, p1, p2, p3, r1, r2, r3, r4, r5, r6];
      final before = {for (final p in allFiles) p: _h(media, p)};

      await tapKey(tester, 'backup-restore-$id');
      final text = dialogText(tester);
      expect(hasNumber(text, 4), isTrue, reason: 'keptRecordings=4 · $text');
      expect(hasNumber(text, 1), isTrue, reason: 'keptPhotos=1 · $text');
      expect(hasNumber(text, 2), isTrue, reason: 'atRiskRecordings=2 · $text');
      expect(hasNumber(text, 3), isTrue, reason: 'atRiskPhotos=3 · $text');
      for (final n in [5, 6, 7, 8, 9]) {
        expect(hasNumber(text, n), isFalse, reason: 'số thừa $n · $text');
      }
      expect(text, contains('.nepnha'));
      expect(grace.starts, isEmpty, reason: 'chưa xác nhận thì chưa start');

      expect(find.byKey(const Key('backup-restore-confirm')), findsNothing);
      expect(text, contains('Chưa thể khôi phục'));
      expect(await c.read(familyRepositoryProvider).exportSnapshot(), snapB);
      expect({for (final p in allFiles) p: _h(media, p)}, before, reason: 'mọi tệp còn nguyên byte trong ân hạn');
      expect(media.deleteCalls, isEmpty);
    },
  );

  testWidgets(
    '(d) AC#d replaceAll LỖI sau khi start: hiện lỗi, dữ liệu cũ giữ nguyên, tệp còn, marker làm cleanup bỏ qua',
    (tester) async {
      final r1 = await newFile('m4a', 10);
      final r2 = await newFile('m4a', 70);
      final snapA = sampleFamily().copyWith(recordings: [_rec(_r1Id, r1)]);
      await BackupService(store, auth).backup(snapA);
      final snapB = snapA.copyWith(recordings: [_rec(_r1Id, r1), _rec(_r2Id, r2)]);
      late _FailingReplace failing;
      final c = await open(
        tester,
        AppPaths.backup,
        snapshot: snapB,
        extra: [
          familyRepositoryProvider.overrideWith((ref) {
            failing = _FailingReplace(StoreFamilyRepository(ref.watch(familyStoreProvider)));
            return failing;
          }),
        ],
      );
      final id = (await store.list('u1')).single.id;
      final before = c.read(familyStoreProvider).snapshot;

      await tapKey(tester, 'backup-restore-$id');
      await tapKey(tester, 'backup-restore-confirm');

      expect(failing.replaceCalls, 1);
      expect(find.byKey(const Key('backup-error')), findsOneWidget);
      expect(find.text(BackupStrings.restoreDone), findsNothing, reason: 'P4 không báo thành công khi thất bại');
      expect(c.read(familyStoreProvider).snapshot, before, reason: 'dữ liệu cũ nguyên');
      expect(grace.starts, hasLength(1), reason: 'start TRƯỚC replaceAll (vô hại khi replaceAll lỗi)');
      expect(await grace.active(DateTime.now()), isTrue);

      await cleanUpMediaUnlessGrace(
        store: c.read(familyStoreProvider),
        media: media,
        candidates: media.inner.files.keys.toList(),
        isProtected: () => grace.active(DateTime.now().add(const Duration(days: 1))),
      );
      expect(media.deleteCalls, isEmpty);
      expect(await media.exists(r1), isTrue);
      expect(await media.exists(r2), isTrue);
    },
  );

  testWidgets(
    '(f) AC#f bản sao lưu vi phạm toàn vẹn: lỗi hiện ra, dữ liệu cũ NGUYÊN, KHÔNG gọi grace.start (chọn: không gọi)',
    (tester) async {
      final r1 = await newFile('m4a', 10);
      final bad = sampleFamily().copyWith(
        recordings: [_rec(_r1Id, r1, teller: '30000000-0000-4000-8000-0000000000ff')],
      );
      expect(integrityProblem(bad), isNotNull, reason: 'điều kiện đầu');
      expect(await BackupService(store, auth).backup(bad), isA<Ok<BackupInfo>>());
      final current = sampleFamily().copyWith(recordings: const []);
      final c = await open(tester, AppPaths.backup, snapshot: current);
      final id = (await store.list('u1')).single.id;
      final before = c.read(familyStoreProvider).snapshot;

      await tapKey(tester, 'backup-restore-$id');
      if (find.byKey(const Key('backup-restore-confirm')).evaluate().isNotEmpty) {
        await tapKey(tester, 'backup-restore-confirm');
      }

      expect(find.byKey(const Key('backup-error')), findsOneWidget);
      expect(find.text(BackupStrings.restoreDone), findsNothing);
      expect(c.read(familyStoreProvider).snapshot, before);
      expect(grace.starts, isEmpty, reason: 'merge lỗi thì không bật ân hạn');
      expect(media.deleteCalls, isEmpty);
    },
  );

  testWidgets(
    '(h) AC#h bấm Hủy ở hộp xác nhận: dữ liệu và tệp không đổi, không start ân hạn, không thông báo',
    (tester) async {
      final r1 = await newFile('m4a', 10);
      final r2 = await newFile('m4a', 70);
      final snapA = sampleFamily().copyWith(recordings: [_rec(_r1Id, r1)]);
      await BackupService(store, auth).backup(snapA);
      final snapB = snapA.copyWith(recordings: [_rec(_r1Id, r1), _rec(_r2Id, r2, teller: maiId)]);
      final c = await open(tester, AppPaths.backup, snapshot: snapB);
      final id = (await store.list('u1')).single.id;
      final before = c.read(familyStoreProvider).snapshot;

      await tapKey(tester, 'backup-restore-$id');
      expect(find.byKey(const Key('backup-restore-confirm')), findsOneWidget);
      await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text(BackupStrings.cancel)));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(c.read(familyStoreProvider).snapshot, before);
      expect(grace.starts, isEmpty);
      expect(find.byKey(const Key('backup-notice')), findsNothing);
      expect(find.byKey(const Key('backup-error')), findsNothing);
      expect(media.deleteCalls, isEmpty);
    },
  );

  testWidgets(
    '(e)(2) AC#e máy B mới khôi phục bản có R1: dòng R1 hiện ở thẻ Nếp nhà, "Nghe lại" báo gọn '
    '"Không tìm thấy tệp ghi âm này trên máy.", không crash; cleanup (kể cả hết ân hạn) không đụng',
    (tester) async {
      final snapA = sampleFamily().copyWith(
        recordings: [_rec(_r1Id, 'media/chi-co-tren-may-a.m4a')],
      );
      final up = await BackupService(store, auth).backup(snapA);
      expect(up, isA<Ok<BackupInfo>>());

      final c = await open(
        tester,
        AppPaths.backup,
        snapshot: sampleFamily().copyWith(recordings: const []),
      );
      expect(media.inner.files, isEmpty);
      final id = (await store.list('u1')).single.id;
      await tapKey(tester, 'backup-restore-$id');
      await tapKey(tester, 'backup-restore-confirm');
      expect(find.text(BackupStrings.restoreDone), findsOneWidget);
      expect((await c.read(familyRepositoryProvider).exportSnapshot()).recordings.single.id, _r1Id);

      c.read(routerProvider).go(AppPaths.familyRules);
      await tester.pumpAndSettle();
      await tapKey(tester, 'recording-play-$_r1Id');

      expect(find.text(RecordingStrings.fileMissing), findsOneWidget);
      expect(tester.takeException(), isNull);

      for (final days in [1, 45]) {
        await cleanUpMediaUnlessGrace(
          store: c.read(familyStoreProvider),
          media: media,
          candidates: media.inner.files.keys.toList(),
          isProtected: () => grace.active(DateTime.now().add(Duration(days: days))),
        );
      }
      expect(media.deleteCalls, isEmpty);
      expect((await c.read(familyRepositoryProvider).exportSnapshot()).recordings.single.id, _r1Id);
    },
  );
}
