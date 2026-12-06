import 'package:crypto/crypto.dart' show sha256;
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart' show NativeDatabase;
import 'package:flutter_test/flutter_test.dart';
// ignore: unused_import
import 'package:nepnha/app/dependency_injection/bootstrap.dart'; // cleanUpMediaUnlessGrace có thể nằm ở đây hoặc restore_grace.dart
import 'package:nepnha/data/models/family_change_set.dart';
import 'package:nepnha/data/models/family_state.dart';
import 'package:nepnha/data/repositories/store_family_repository.dart';
import 'package:nepnha/data/repositories/store_person_repository.dart';
import 'package:nepnha/data/repositories/store_recording_repository.dart';
import 'package:nepnha/data/stores/family_integrity.dart';
import 'package:nepnha/data/stores/persistent_family_store.dart';
import 'package:nepnha/infrastructure/database/family_dao.dart';
import 'package:nepnha/infrastructure/database/family_database.dart';
import 'package:nepnha/data/stores/restore_grace.dart';
import 'package:nepnha/services/restore_merge.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import 'data_test_helpers.dart';
import 'fake_media_storage.dart';

final _now = DateTime.utc(2026, 12, 6, 10);

/// Một "máy": DB SQLite thật (bộ nhớ) + PersistentFamilyStore + kho media giả + các repository.
final class _Device {
  _Device._(this.store, this.media) {
    family = StoreFamilyRepository(store);
    persons = StorePersonRepository(store, media);
    recordings = StoreRecordingRepository(store, media);
  }

  final PersistentFamilyStore store;
  final FakeMediaStorage media;
  late final StoreFamilyRepository family;
  late final StorePersonRepository persons;
  late final StoreRecordingRepository recordings;

  static Future<_Device> open(FamilySnapshot seed) async {
    final dao = FamilyDao(FamilyDatabase(NativeDatabase.memory()));
    await dao.apply(FamilyChangeSet.replaceAll(FamilyState(seed, const [])));
    final store = okValue(await PersistentFamilyStore.open(dao));
    addTearDown(store.dispose);
    return _Device._(store, FakeMediaStorage());
  }

  /// Lưu tệp với nội dung RIÊNG [seed] để băm phân biệt được từng tệp.
  Future<String> newFile(String ext, int seed) async =>
      okValue(await media.saveBytes([seed, seed + 1, seed + 2, 200 - seed], extension: ext));

  Set<String> get filesOnDisk => media.inner.files.keys.toSet();

  String hash(String path) => sha256.convert(media.inner.files[path]!).toString();

  Map<String, String> hashes(Iterable<String> paths) => {for (final p in paths) p: hash(p)};

  /// Bước dọn mồ côi của bootstrap ở lần mở app kế tiếp (có ân hạn).
  Future<void> nextLaunchSweep(RestoreGrace grace, DateTime now) => cleanUpMediaUnlessGrace(
    store: store,
    media: media,
    candidates: filesOnDisk.toList(),
    isProtected: () => grace.active(now),
  );

  /// Luồng khôi phục thật của controller (prepare → start → replaceAll).
  Future<({RestorePlan plan, Result<void> result})> restore(
    FamilySnapshot backup,
    RestoreGrace grace,
  ) async {
    final plan = planRestore(store.snapshot, backup);
    await grace.start(_now);
    final result = await family.replaceAll(plan.merged);
    return (plan: plan, result: result);
  }
}

Recording _rec(String id, String path, {String teller = hoaId, String subject = khangId}) => Recording(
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
const _newPersonId = '20000000-0000-4000-8000-000000000001';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  /// Máy A: Khang có ảnh cũ + R1 TRƯỚC khi sao lưu. Trả (máy, snapshot sao lưu).
  Future<({_Device a, FamilySnapshot backup, String r1, String oldPhoto})> machineAWithBackup() async {
    final a = await _Device.open(sampleFamily().copyWith(recordings: const []));
    final r1A = await a.newFile('m4a', 10);
    final photoA = await a.newFile('jpg', 40);
    final khang = sampleFamily().personById(khangId)!;
    final fixed = a.store.snapshot.copyWith(
      persons: [
        for (final p in a.store.snapshot.persons) p.id == khangId ? khang.copyWith(photoPath: photoA) : p,
      ],
      recordings: [_rec(_r1Id, r1A)],
    );
    okValue(await a.family.replaceAll(fixed));
    return (a: a, backup: await a.family.exportSnapshot(), r1: r1A, oldPhoto: photoA);
  }

  group('(a)(b) Máy A: khôi phục bản cũ sau khi đã thêm R2 + ảnh mới cho cùng người', () {
    test('AC#a R1 VÀ R2 đều còn dòng; ảnh mới còn (không bị thay bằng ảnh cũ)', () async {
      final m = await machineAWithBackup();
      final a = m.a;
      final r2 = await a.newFile('m4a', 70);
      final newPhoto = await a.newFile('jpg', 100);
      okValue(await a.recordings.save(_rec(_r2Id, r2)));
      final khang = a.store.snapshot.personById(khangId)!;
      okValue(await a.persons.save(khang.copyWith(photoPath: newPhoto)));

      final r = await a.restore(m.backup, InMemoryRestoreGrace());

      expect(r.result, isA<Ok<void>>());
      expect(a.store.snapshot.recordings.map((x) => x.id).toSet(), {_r1Id, _r2Id});
      expect(a.store.snapshot.recordings.firstWhere((x) => x.id == _r2Id).filePath, r2);
      expect(a.store.snapshot.personById(khangId)!.photoPath, newPhoto);
      expect(r.plan.keptRecordings, 2);
      expect(r.plan.keptPhotos, 1);
      expect(r.plan.atRiskRecordings, 0);
      expect(r.plan.atRiskPhotos, 0);
      expect(integrityProblem(a.store.snapshot), isNull);
    });

    test('AC#b sha256 + sự tồn tại của R1, R2, ảnh mới KHÔNG đổi sau khôi phục, kể cả sau cleanup trong ân hạn', () async {
      final m = await machineAWithBackup();
      final a = m.a;
      final r2 = await a.newFile('m4a', 70);
      final newPhoto = await a.newFile('jpg', 100);
      okValue(await a.recordings.save(_rec(_r2Id, r2)));
      final khang = a.store.snapshot.personById(khangId)!;
      okValue(await a.persons.save(khang.copyWith(photoPath: newPhoto)));
      final watched = [m.r1, r2, newPhoto, m.oldPhoto];
      final before = a.hashes(watched);
      final grace = InMemoryRestoreGrace();

      await a.restore(m.backup, grace);
      expect(a.hashes(watched), before, reason: 'ngay sau replaceAll');
      expect(a.media.deleteCalls, isEmpty, reason: 'khôi phục không xóa tệp nào');

      await a.nextLaunchSweep(grace, _now.add(const Duration(days: 1)));
      await a.nextLaunchSweep(grace, _now.add(const Duration(days: 29)));
      expect(a.hashes(watched), before, reason: 'cleanup trong ân hạn bỏ qua');
      for (final p in watched) {
        expect(await a.media.exists(p), isTrue, reason: p);
      }
      expect(a.media.deleteCalls, isEmpty);
    });

    test('AC#b sau ân hạn: tệp còn được tham chiếu (R1, R2, ảnh mới) vẫn nguyên byte; chỉ mồ côi thật bị dọn', () async {
      final m = await machineAWithBackup();
      final a = m.a;
      final r2 = await a.newFile('m4a', 70);
      final newPhoto = await a.newFile('jpg', 100);
      okValue(await a.recordings.save(_rec(_r2Id, r2)));
      final khang = a.store.snapshot.personById(khangId)!;
      okValue(await a.persons.save(khang.copyWith(photoPath: newPhoto)));
      final referenced = [m.r1, r2, newPhoto];
      final before = a.hashes(referenced);
      final grace = InMemoryRestoreGrace();
      await a.restore(m.backup, grace);

      await a.nextLaunchSweep(grace, _now.add(const Duration(days: 31)));

      expect(a.hashes(referenced), before);
      expect(await grace.active(_now.add(const Duration(days: 31))), isTrue, reason: 'marker bảo vệ không hết hạn');
    });

    test('AC#a R1 có trong bản sao lưu nhưng máy A đã xóa (dòng + tệp): dòng về lại, tệp thiếu → không crash', () async {
      final m = await machineAWithBackup();
      final a = m.a;
      okValue(await a.recordings.delete(_r1Id));
      expect(await a.media.exists(m.r1), isFalse);

      final r = await a.restore(m.backup, InMemoryRestoreGrace());

      expect(r.result, isA<Ok<void>>());
      expect(a.store.snapshot.recordings.single.id, _r1Id);
      expect(await a.media.exists(m.r1), isFalse, reason: 'dòng có lại, tệp không phục hồi được (không crash)');
    });
  });

  group('(c) Thành viên hiện tại KHÔNG có trong bản cũ', () {
    Future<({_Device a, FamilySnapshot backup, String r1, String rNew, String photoNew, String rKept})> setup() async {
      final m = await machineAWithBackup();
      final a = m.a;
      final photoNew = await a.newFile('jpg', 120);
      final rNew = await a.newFile('m4a', 90);
      final rKept = await a.newFile('m4a', 60);
      final cur = a.store.snapshot;
      final next = cur.copyWith(
        persons: [...cur.persons, Person(id: _newPersonId, fullName: 'Người mới thêm', photoPath: photoNew)],
        recordings: [
          ...cur.recordings,
          _rec(_r2Id, rKept), // người cũ ↔ người cũ: giữ
          _rec(_r3Id, rNew, subject: _newPersonId), // gắn người mới: at-risk
        ],
        marriages: const [],
        deathDates: const [],
        familyRules: cur.familyRules.copyWith(tienThuongEnabled: !cur.familyRules.tienThuongEnabled),
      );
      okValue(await a.family.replaceAll(next));
      return (a: a, backup: m.backup, r1: m.r1, rNew: rNew, photoNew: photoNew, rKept: rKept);
    }

    test('AC#c dòng của người mới bị bỏ khỏi DB; đếm atRisk đúng; tệp KHÔNG bị xóa trong ân hạn', () async {
      final s = await setup();
      final a = s.a;
      final before = a.hashes([s.rNew, s.photoNew, s.rKept, s.r1]);
      final grace = InMemoryRestoreGrace();

      final r = await a.restore(s.backup, grace);

      expect(r.result, isA<Ok<void>>());
      expect(r.plan.atRiskRecordings, 1);
      expect(r.plan.atRiskPhotos, 1);
      expect(r.plan.keptRecordings, 2, reason: 'R1 và R2 (người cũ)');
      expect(a.store.snapshot.personById(_newPersonId), isNull);
      expect(a.store.snapshot.recordings.map((x) => x.id).toSet(), {_r1Id, _r2Id});

      await a.nextLaunchSweep(grace, _now.add(const Duration(days: 10)));
      expect(a.hashes([s.rNew, s.photoNew, s.rKept, s.r1]), before, reason: 'tệp còn nguyên byte');
      expect(a.media.deleteCalls, isEmpty);
    });

    test('AC#c dữ liệu gia phả còn lại giống hệt bản khôi phục (trừ ảnh/ghi âm được giữ)', () async {
      final s = await setup();
      final a = s.a;
      await a.restore(s.backup, InMemoryRestoreGrace());
      final now = a.store.snapshot;
      expect(now.household, s.backup.household);
      expect(now.marriages, s.backup.marriages);
      expect(now.deathDates, s.backup.deathDates);
      expect(now.dateSources, s.backup.dateSources);
      expect(now.familyRules, s.backup.familyRules);
      expect(now.customRules, s.backup.customRules);
      expect(now.persons.map((p) => p.id), s.backup.persons.map((p) => p.id));
      expect(integrityProblem(now), isNull);
    });

    test('AC#c P3 sau 31 ngày tệp at-risk còn nguyên; tệp được giữ vẫn nguyên', () async {
      final s = await setup();
      final a = s.a;
      final keptBefore = a.hashes([s.r1, s.rKept]);
      final grace = InMemoryRestoreGrace();
      await a.restore(s.backup, grace);

      await a.nextLaunchSweep(grace, _now.add(const Duration(days: 31)));

      expect(await a.media.exists(s.rNew), isTrue);
      expect(await a.media.exists(s.photoNew), isTrue);
      expect(a.hashes([s.r1, s.rKept]), keptBefore);
    });
  });

  group('(d) Cleanup bị gián đoạn / ân hạn', () {
    test('AC#d start rồi replaceAll LỖI (app đóng giữa chừng): dữ liệu cũ nguyên, tệp còn, cleanup kế tiếp bỏ qua', () async {
      final m = await machineAWithBackup();
      final a = m.a;
      final r2 = await a.newFile('m4a', 70);
      okValue(await a.recordings.save(_rec(_r2Id, r2)));
      final snapBefore = a.store.snapshot;
      final hashesBefore = a.hashes([m.r1, r2, m.oldPhoto]);
      final grace = InMemoryRestoreGrace();

      await grace.start(_now); // marker đã ghi, nhưng replaceAll không bao giờ chạy
      await a.nextLaunchSweep(grace, _now.add(const Duration(days: 3)));

      expect(a.store.snapshot, snapBefore);
      expect(a.hashes([m.r1, r2, m.oldPhoto]), hashesBefore);
      expect(a.media.deleteCalls, isEmpty);
    });

    test('AC#d sau 31 ngày vẫn bảo vệ tệp và marker', () async {
      final m = await machineAWithBackup();
      final a = m.a;
      final stray = await a.newFile('m4a', 33); // không ai tham chiếu
      final grace = InMemoryRestoreGrace();
      await grace.start(_now);

      await a.nextLaunchSweep(grace, _now.add(const Duration(days: 31)));

      expect(await a.media.exists(stray), isTrue);
      expect(await a.media.exists(m.r1), isTrue);
      expect(await grace.active(_now.add(const Duration(days: 31))), isTrue);
    });

    test('AC#d xóa tệp lỗi giữa chừng (hết hạn): DB nguyên vẹn, tệp được tham chiếu còn', () async {
      final m = await machineAWithBackup();
      final a = m.a;
      final strayA = await a.newFile('m4a', 33);
      final strayB = await a.newFile('m4a', 34);
      a.media.failOn.add(strayA);
      a.media.throwOn.add(strayB);
      final before = a.store.snapshot;
      final grace = InMemoryRestoreGrace();
      await grace.start(_now);

      await a.nextLaunchSweep(grace, _now.add(const Duration(days: 31)));

      expect(a.store.snapshot, before);
      expect(integrityProblem(a.store.snapshot), isNull);
      expect(await a.media.exists(m.r1), isTrue);
      expect(await a.media.exists(m.oldPhoto), isTrue);
    });
  });

  group('(e) Máy B mới (chưa có tệp media) khôi phục bản có R1', () {
    test('AC#e dòng R1 vào DB, tệp không tồn tại; cleanup (kể cả sau ân hạn) không xóa gì, không lỗi', () async {
      final m = await machineAWithBackup();
      final b = await _Device.open(sampleFamily().copyWith(recordings: const []));
      expect(b.filesOnDisk, isEmpty);
      final grace = InMemoryRestoreGrace();

      final r = await b.restore(m.backup, grace);

      expect(r.result, isA<Ok<void>>());
      expect(r.plan.keptRecordings, 0);
      expect(r.plan.atRiskRecordings, 0);
      final r1 = b.store.snapshot.recordings.single;
      expect(r1.filePath, m.r1);
      expect(await b.media.exists(r1.filePath), isFalse);
      expect(okValue(await b.media.absolutePath(r1.filePath)), isNotEmpty, reason: 'đường dẫn vẫn hợp lệ');
      await b.nextLaunchSweep(grace, _now.add(const Duration(days: 1)));
      await b.nextLaunchSweep(grace, _now.add(const Duration(days: 40)));
      expect(b.store.snapshot.recordings.single.id, _r1Id, reason: 'dòng không bị dọn');
      expect(b.media.deleteCalls, isEmpty);
    });
  });

  group('(f) Toàn vẹn', () {
    test('AC#f bản khôi phục vi phạm toàn vẹn → merged vi phạm, replaceAll trả Err, dữ liệu cũ NGUYÊN', () async {
      final m = await machineAWithBackup();
      final a = m.a;
      final r2 = await a.newFile('m4a', 70);
      okValue(await a.recordings.save(_rec(_r2Id, r2)));
      final before = a.store.snapshot;
      final bad = m.backup.copyWith(
        // Id KHÁC mọi ghi âm hiện tại (quy tắc id trùng 'bản hiện tại thắng' sẽ vô tình sửa bản vi phạm cùng id).
        recordings: [_rec(_r3Id, m.r1, teller: '30000000-0000-4000-8000-0000000000ff')],
      );
      final plan = planRestore(before, bad);
      expect(integrityProblem(plan.merged), isNotNull, reason: 'bên gọi phát hiện được trước khi start grace');

      final result = await a.family.replaceAll(plan.merged);

      expect(result, isA<Err<void>>());
      expect(a.store.snapshot, before);
      expect(a.media.deleteCalls, isEmpty);
    });
  });
}
