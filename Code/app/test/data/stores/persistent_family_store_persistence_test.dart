// Story 1.3 · CP2-C (RED) · AC#3 AC#5 · PersistentFamilyStore: bền vững, thứ tự hàng, rollback đọc lại từ DB.
//
// Nguồn: TV2-CP2-PREP.md §3 (CP2-C Test: "đóng/mở lại tệp tạm → snapshot bằng nhau, thứ tự; replaceAll lỗi
// giữa chừng → đọc lại TỪ DB dữ liệu cũ; ca 2 vợ, xóa cha → father_id NULL"), §2-A (M-2/Q2),
// PKG-D1-CP2-drift-plan.md §8 (replaceAll một transaction; test rollback đọc lại từ DB).
//
// API mà tv2-data-backend PHẢI cung cấp (QA chốt chữ ký):
//
//   lib/data/stores/persistent_family_store.dart
//     final class PersistentFamilyStore implements FamilyStore {
//       /// Nạp cache một lần bằng `dataSource.loadAll()`, kiểm `integrityProblem` trên dữ liệu nạp (Q6).
//       /// Lỗi (loadAll ném, DB trống không có household, dữ liệu vi phạm toàn vẹn) → `Err(Unknown)`,
//       /// KHÔNG ném; store KHÔNG đóng dataSource khi open lỗi (người gọi sở hữu).
//       /// Thành công: store sở hữu dataSource; `dispose()` đóng dataSource đúng một lần.
//       static Future<Result<PersistentFamilyStore>> open(FamilyLocalDataSource dataSource);
//     }
//     Giống FamilyStore CP1: commit → (kiểm toàn vẹn, đặt chỗ media) → data source.apply(diff) → gán cache
//     → phát stream; lỗi apply → Err(Unknown(cause)), cache/DB nguyên, không phát. Ngoài ra (quyết định QA,
//     parity Q2 cho replaceAll, vì `StoreFamilyRepository.replaceAll` giữ `c.reminders` và nằm ngoài phạm vi
//     CP2-C): trạng thái được commit LOẠI các nhắc có personId thuộc người bị xóa BỞI CHÍNH commit đó (có trong
//     snapshot trước, không còn trong snapshot sau; FK CASCADE của DB). Nhắc trỏ người chưa từng tồn tại vẫn
//     bị DB từ chối → Err (không bị lọc im lặng). Nhắc ngày lễ (personId null) luôn giữ.
//   Các lớp phụ thuộc: FamilyLocalDataSource, FamilyChangeSet, diffFamilyState, FamilyDao, row_mappers —
//   chữ ký ở family_change_set_mapper_test.dart và dao_test.dart.
//
// Dùng tệp SQLite thật trong thư mục tạm có TÊN CÓ DẤU và KHOẢNG TRẮNG (đường dẫn Windows có dấu) qua
// `openFamilyDatabase(Directory)` (CP2-B); phần còn lại dùng NativeDatabase.memory().
// RED hợp lệ: các URI mới chưa tồn tại → lỗi biên dịch uri_does_not_exist.
import 'dart:io';

import 'package:drift/native.dart' show NativeDatabase;
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/data/datasources/local/family_local_data_source.dart';
import 'package:nepnha/data/models/family_change_set.dart';
import 'package:nepnha/data/models/family_state.dart';
import 'package:nepnha/data/repositories/store_family_repository.dart';
import 'package:nepnha/data/repositories/store_person_repository.dart';
import 'package:nepnha/data/repositories/store_reminder_repository.dart';
import 'package:nepnha/data/stores/persistent_family_store.dart';
import 'package:nepnha/domain/entities/stored_reminder.dart';
import 'package:nepnha/infrastructure/database/family_dao.dart';
import 'package:nepnha/infrastructure/database/family_database.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import '../data_test_helpers.dart';
import '../fake_media_storage.dart';
import '../stream_probe.dart';

const _gioMinhId = '1a2b3c4d-0002-4000-8000-000000000002';
const _gioLanId = '1a2b3c4d-0003-4000-8000-000000000003';
const _holidayAId = '1a2b3c4d-0004-4000-8000-000000000004';
const _holidayBId = '1a2b3c4d-0005-4000-8000-000000000005';
const _marriage2Id = '1a2b3c4d-0006-4000-8000-000000000006';
const _khangHoaMarriageId = '30b47ebd-6990-4dd6-bfba-b4025425de7d';

StoredReminder _gio(String id, String personId, {int day = 8}) => StoredReminder(
  id: id,
  kind: ReminderKind.gio,
  personId: personId,
  solarDate: SolarDate(2027, 2, day),
  offsetDays: 0,
  scheduled: false,
);

StoredReminder _holiday(String id, {int day = 6}) => StoredReminder(
  id: id,
  kind: ReminderKind.holiday,
  solarDate: SolarDate(2027, 2, day),
  offsetDays: -1,
  scheduled: false,
);

/// Một phiên mở store trên một data source.
final class _Session {
  _Session(this.dao, this.store)
    : media = FakeMediaStorage() {
    family = StoreFamilyRepository(store);
    persons = StorePersonRepository(store, media);
    reminders = StoreReminderRepository(store);
  }

  final FamilyDao dao;
  final PersistentFamilyStore store;
  final FakeMediaStorage media;
  late final StoreFamilyRepository family;
  late final StorePersonRepository persons;
  late final StoreReminderRepository reminders;
}

Future<_Session> _open(FamilyDatabase db, {FamilyState? seed}) async {
  final dao = FamilyDao(db);
  if (seed != null) await dao.apply(FamilyChangeSet.replaceAll(seed));
  final store = okValue(await PersistentFamilyStore.open(dao));
  addTearDown(store.dispose);
  return _Session(dao, store);
}

/// Dựng lại [p] khi [removedId] không còn (cha/mẹ thành null).
Person _unlink(Person p, String removedId) => p.fatherId == removedId || p.motherId == removedId
    ? rebuildPerson(
        p,
        fatherId: p.fatherId == removedId ? null : p.fatherId,
        motherId: p.motherId == removedId ? null : p.motherId,
      )
    : p;

FamilySnapshot _withoutMinh(FamilySnapshot s) => s.copyWith(
  persons: [
    for (final p in s.persons)
      if (p.id != minhId) _unlink(p, minhId),
  ],
  marriages: s.marriages.where((m) => m.personAId != minhId && m.personBId != minhId).toList(),
);

FamilySnapshot _badRulesSnapshot(FamilySnapshot base, {required bool newHousehold}) {
  if (!newHousehold) {
    return base.copyWith(
      persons: [...base.persons, const Person(id: newPersonId, fullName: 'Người mới')],
      familyRules: base.familyRules.copyWith(reminderHour: 99),
    );
  }
  return FamilySnapshot(
    household: const Household(id: 'nha-hong', name: 'Nhà hỏng', regionDefault: Region.south),
    persons: const [Person(id: newPersonId, fullName: 'Người mới')],
    marriages: const [],
    deathDates: const [],
    dateSources: const [],
    recordings: const [],
    familyRules: FamilyRules(
      householdId: 'nha-hong',
      tienThuongEnabled: false,
      reminderHour: 99,
      holidaysEnabled: const [],
    ),
    customRules: const [],
  );
}

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('Nếp Nhà dữ liệu ');
  });
  tearDown(() async {
    try {
      await dir.delete(recursive: true);
    } on FileSystemException {
      // Windows có thể còn giữ tệp một lúc; thư mục tạm sẽ được dọn sau.
    }
  });

  group('AC#5 nạp snapshot từ DB', () {
    test('AC#5 DB in-memory chứa sampleFamily() (25 người): open → snapshot bằng sampleFamily(), 0 nhắc', () async {
      final s = await _open(
        FamilyDatabase(NativeDatabase.memory()),
        seed: FamilyState(sampleFamily(), const []),
      );

      expect(s.store.snapshot, equals(sampleFamily()));
      expect(s.store.snapshot.persons, hasLength(25));
      expect(s.store.reminders, isEmpty);
      expect(s.store.pendingMediaDeletions, isEmpty);
      expect(s.family.snapshot(), equals(sampleFamily()));
    });

    test('AC#5 open: DB trống (chưa có household) → Err(Unknown), không ném', () async {
      final db = FamilyDatabase(NativeDatabase.memory());
      final dao = FamilyDao(db);
      addTearDown(dao.close);

      final result = await PersistentFamilyStore.open(dao);

      expect(result, isErrUnknown());
    });

    test('AC#5 open: dữ liệu trong DB vi phạm toàn vẹn (đường dẫn media có đoạn rỗng) → Err(Unknown), không ném',
        () async {
      final db = FamilyDatabase(NativeDatabase.memory());
      final dao = FamilyDao(db);
      addTearDown(dao.close);
      await dao.apply(FamilyChangeSet.replaceAll(FamilyState(sampleFamily(), const [])));
      await db.customStatement(
        'INSERT INTO recording (id, teller_id, subject_id, prompt_id, file_path, consent_recorded, '
        "duration_s, created_at) VALUES ('1a2b3c4d-0abc-4000-8000-00000000abcd', '$hoaId', '$khangId', NULL, "
        "'media/a//b.m4a', 1, 5, '2026-12-01T08:00:00.000Z')",
      );

      final result = await PersistentFamilyStore.open(dao);

      expect(result, isErrUnknown());
    });
  });

  group('AC#5 đóng/mở lại tệp trong thư mục có dấu', () {
    test('AC#5 tệp family.db trong "Nếp Nhà dữ liệu": đóng rồi mở lại → snapshot bằng nhau, đúng thứ tự người',
        () async {
      final first = await _open(openFamilyDatabase(dir), seed: FamilyState(sampleFamily(), const []));
      expect(first.store.snapshot, equals(sampleFamily()));
      await first.store.dispose();
      expect(File('${dir.path}${Platform.pathSeparator}$familyDatabaseFileName').existsSync(), isTrue);

      final second = await _open(openFamilyDatabase(dir));

      expect(second.store.snapshot, equals(sampleFamily()));
      expect(
        second.store.snapshot.persons.map((p) => p.id).toList(),
        equals(sampleFamily().persons.map((p) => p.id).toList()),
      );
      expect(second.store.reminders, isEmpty);
    });

    test('AC#3 nhiều thao tác ghi (thêm cuối, sửa tại chỗ, xóa giữa danh sách, nhắc) → mở lại = cache cuối '
        'và đúng thứ tự', () async {
      final first = await _open(openFamilyDatabase(dir), seed: FamilyState(sampleFamily(), const []));
      const added = Person(id: newPersonId, fullName: 'Người mới', hometown: 'Thừa Thiên – Huế');
      final khang = sampleFamily().personById(khangId)!.copyWith(hometown: 'Quê mới');
      okValue(await first.persons.save(added));
      okValue(await first.persons.save(khang));
      okValue(await first.persons.delete(phucId));
      okValue(await first.reminders.save(_holiday(_holidayAId)));
      okValue(await first.reminders.save(_gio(_gioMinhId, minhId)));
      okValue(await first.reminders.save(_holiday(_holidayBId, day: 7)));
      final snapshot = first.store.snapshot;
      final reminders = first.store.reminders;
      await first.store.dispose();

      final second = await _open(openFamilyDatabase(dir));

      expect(second.store.snapshot, equals(snapshot));
      expect(second.store.reminders, equals(reminders));
      final expectedIds = [
        for (final p in sampleFamily().persons)
          if (p.id != phucId) p.id,
        newPersonId,
      ];
      expect(second.store.snapshot.persons.map((p) => p.id).toList(), equals(expectedIds));
      expect(second.store.snapshot.personById(khangId)!.hometown, 'Quê mới');
      expect(second.store.reminders.map((r) => r.id).toList(),
          equals([_holidayAId, _gioMinhId, _holidayBId]));
    });

    test('AC#3 xóa cha (Khang): con có father_id NULL, mother_id còn; mở lại tệp vẫn thế và bằng cache', () async {
      final first = await _open(openFamilyDatabase(dir), seed: FamilyState(sampleFamily(), const []));
      okValue(await first.persons.delete(khangId));
      final snapshot = first.store.snapshot;
      await first.store.dispose();

      final second = await _open(openFamilyDatabase(dir));

      expect(second.store.snapshot, equals(snapshot));
      for (final childId in [minhId, hanhId, namId]) {
        final child = second.store.snapshot.personById(childId)!;
        expect(child.fatherId, isNull);
        expect(child.motherId, hoaId);
      }
      expect(second.store.snapshot.marriages.any((m) => m.id == _khangHoaMarriageId), isFalse);
      expect(second.store.snapshot.deathDates.any((d) => d.personId == khangId), isFalse);
      expect(second.store.snapshot.recordings, isEmpty);
    });

    test('AC#3 ca 2 vợ: Khang có hai hôn nhân (order 1, 2) bền qua đóng/mở; xóa vợ hai chỉ mất hôn nhân đó',
        () async {
      final first = await _open(openFamilyDatabase(dir), seed: FamilyState(sampleFamily(), const []));
      const wife2 = Person(id: newPersonId, fullName: 'Vợ hai', gender: Gender.female);
      okValue(await first.persons.save(wife2));
      okValue(
        await first.persons.saveMarriage(
          const Marriage(id: _marriage2Id, personAId: khangId, personBId: newPersonId, orderIndex: 2),
        ),
      );
      await first.store.dispose();

      final second = await _open(openFamilyDatabase(dir));
      final marriages = second.store.snapshot.marriages.where((m) => m.personAId == khangId).toList();
      expect(marriages.map((m) => (m.id, m.orderIndex)).toList(),
          equals([(_khangHoaMarriageId, 1), (_marriage2Id, 2)]));

      okValue(await second.persons.delete(newPersonId));
      final afterDelete = second.store.snapshot;
      await second.store.dispose();

      final third = await _open(openFamilyDatabase(dir));
      expect(third.store.snapshot, equals(afterDelete));
      expect(
        third.store.snapshot.marriages.where((m) => m.personAId == khangId).map((m) => m.id).toList(),
        equals([_khangHoaMarriageId]),
      );
      expect(third.store.snapshot.personById(khangId), isNotNull);
    });

    test('AC#3 Q2: xóa người xóa nhắc của người đó trong DB; nhắc ngày lễ và nhắc người khác còn sau khi mở lại',
        () async {
      final first = await _open(openFamilyDatabase(dir), seed: FamilyState(sampleFamily(), const []));
      okValue(await first.reminders.save(_gio(_gioMinhId, minhId)));
      okValue(await first.reminders.save(_holiday(_holidayAId)));
      okValue(await first.reminders.save(_gio(_gioLanId, lanId, day: 9)));
      okValue(await first.persons.delete(minhId));
      expect(first.store.reminders.map((r) => r.id).toList(), equals([_holidayAId, _gioLanId]));
      await first.store.dispose();

      final second = await _open(openFamilyDatabase(dir));

      expect(second.store.reminders.map((r) => r.id).toList(), equals([_holidayAId, _gioLanId]));
    });

    test('AC#3 replaceAll với thứ tự người đảo ngược (con trước cha) → ghi được và giữ thứ tự sau khi mở lại',
        () async {
      final first = await _open(openFamilyDatabase(dir), seed: FamilyState(sampleFamily(), const []));
      final reversed = sampleFamily().copyWith(persons: sampleFamily().persons.reversed.toList());
      okValue(await first.family.replaceAll(reversed));
      expect(first.store.snapshot, equals(reversed));
      await first.store.dispose();

      final second = await _open(openFamilyDatabase(dir));

      expect(second.store.snapshot, equals(reversed));
      expect(second.store.snapshot.persons.first.id, phongId);
    });

    test('AC#3 thứ tự nhắc [C, A, B] được giữ qua đóng/mở', () async {
      final first = await _open(openFamilyDatabase(dir), seed: FamilyState(sampleFamily(), const []));
      final c = _holiday(_holidayBId, day: 8);
      final a = _holiday(_holidayAId, day: 6);
      final b = _gio(_gioLanId, lanId, day: 7);
      okValue(await first.reminders.replaceAll([c, a, b]));
      await first.store.dispose();

      final second = await _open(openFamilyDatabase(dir));

      expect(second.store.reminders, equals([c, a, b]));
    });

    test('AC#5 chuỗi tiếng Việt, nháy đơn, xuống dòng khứ hồi qua tệp thật', () async {
      final first = await _open(openFamilyDatabase(dir), seed: FamilyState(sampleFamily(), const []));
      const nasty = "Hà Tĩnh – O'Brien; DROP TABLE person;--\nDòng hai \"trích dẫn\"";
      okValue(await first.persons.save(sampleFamily().personById(hoaId)!.copyWith(biography: nasty)));
      await first.store.dispose();

      final second = await _open(openFamilyDatabase(dir));

      expect(second.store.snapshot.personById(hoaId)!.biography, nasty);
      expect(second.store.snapshot.persons, hasLength(25));
    });
  });

  group('AC#3 replaceAll / ghi lỗi giữa chừng → rollback, đọc lại TỪ DB dữ liệu cũ', () {
    for (final newHousehold in [true, false]) {
      final label = newHousehold
          ? 'đổi cả household (xóa hết rồi chèn lại, hỏng ở quy ước CHECK reminder_hour)'
          : 'thêm người rồi UPDATE quy ước CHECK reminder_hour hỏng';
      test('AC#3 $label → Err(Unknown); cache, DB và nhắc đều là dữ liệu cũ; không phát', () async {
        final first = await _open(openFamilyDatabase(dir), seed: FamilyState(sampleFamily(), const []));
        okValue(await first.reminders.save(_holiday(_holidayAId)));
        okValue(await first.reminders.save(_gio(_gioLanId, lanId, day: 9)));
        final before = first.store.snapshot;
        final beforeReminders = first.store.reminders;
        final snapshots = StreamProbe(first.store.watchSnapshot((s) => s));
        final remindersProbe = StreamProbe(first.store.watchReminders());

        final result = await first.family.replaceAll(_badRulesSnapshot(before, newHousehold: newHousehold));

        expect(result, isErrUnknown());
        expect(first.store.snapshot, equals(before));
        expect(first.store.reminders, equals(beforeReminders));
        await first.store.dispose();
        await snapshots.done;
        await remindersProbe.done;
        expect(snapshots.values, equals([before]), reason: 'rollback không phát snapshot');
        expect(remindersProbe.values, equals([beforeReminders]), reason: 'rollback không phát nhắc');

        final second = await _open(openFamilyDatabase(dir));
        expect(second.store.snapshot, equals(before), reason: 'đọc lại từ DB (kết nối mới)');
        expect(second.store.reminders, equals(beforeReminders));
        expect(second.store.snapshot.personById(newPersonId), isNull);
        expect(second.store.snapshot.household.id, before.household.id);
      });
    }

    test('AC#3 sau rollback store vẫn ghi được (hàng đợi/transaction không kẹt) và DB nhận bản ghi mới', () async {
      final first = await _open(openFamilyDatabase(dir), seed: FamilyState(sampleFamily(), const []));
      expect(
        await first.family.replaceAll(_badRulesSnapshot(first.store.snapshot, newHousehold: true)),
        isErrUnknown(),
      );

      okValue(await first.persons.save(const Person(id: newPerson2Id, fullName: 'Sau lỗi')));
      await first.store.dispose();

      final second = await _open(openFamilyDatabase(dir));
      expect(second.store.snapshot.personById(newPerson2Id)!.fullName, 'Sau lỗi');
      expect(second.store.snapshot.persons, hasLength(26));
    });

    test('AC#3 rollback trên DB in-memory: đọc lại bằng dao.loadAll() (không qua cache) là dữ liệu cũ', () async {
      final s = await _open(
        FamilyDatabase(NativeDatabase.memory()),
        seed: FamilyState(sampleFamily(), [_holiday(_holidayAId)]),
      );

      final result = await s.family.replaceAll(_badRulesSnapshot(s.store.snapshot, newHousehold: true));

      expect(result, isErrUnknown());
      final fromDb = await s.dao.loadAll();
      expect(fromDb.snapshot, equals(sampleFamily()));
      expect(fromDb.reminders, equals([_holiday(_holidayAId)]));
    });
  });

  group('AC#3 AC#2 Q2 replaceAll loại nhắc của người không còn trong snapshot mới', () {
    test('AC#3 replaceAll bỏ Minh: nhắc của Minh mất khỏi cache và DB; nhắc ngày lễ + nhắc người còn giữ; '
        'phát đúng một lần mỗi luồng', () async {
      final first = await _open(openFamilyDatabase(dir), seed: FamilyState(sampleFamily(), const []));
      okValue(await first.reminders.save(_gio(_gioMinhId, minhId)));
      okValue(await first.reminders.save(_holiday(_holidayAId)));
      okValue(await first.reminders.save(_gio(_gioLanId, lanId, day: 9)));
      final snapshots = StreamProbe(first.store.watchSnapshot((s) => s));
      final remindersProbe = StreamProbe(first.store.watchReminders());
      final without = _withoutMinh(first.store.snapshot);

      final result = await first.family.replaceAll(without);
      await first.store.dispose();
      await snapshots.done;
      await remindersProbe.done;

      expect(result, isA<Ok<void>>());
      expect(first.store.snapshot, equals(without));
      expect(first.store.reminders.map((r) => r.id).toList(), equals([_holidayAId, _gioLanId]));
      expect(snapshots.values, hasLength(2));
      expect(remindersProbe.values, hasLength(2));
      expect(remindersProbe.values.last.map((r) => r.id).toList(), equals([_holidayAId, _gioLanId]));

      final second = await _open(openFamilyDatabase(dir));
      expect(second.store.snapshot, equals(without));
      expect(second.store.reminders.map((r) => r.id).toList(), equals([_holidayAId, _gioLanId]));
    });
  });

  group('AC#2 vòng đời', () {
    test('AC#2 dispose đóng data source: sau đó dao.loadAll() ném; đọc cache của store vẫn trả dữ liệu cuối',
        () async {
      final s = await _open(
        FamilyDatabase(NativeDatabase.memory()),
        seed: FamilyState(sampleFamily(), const []),
      );
      final last = s.store.snapshot;

      await s.store.dispose();

      await expectLater(s.dao.loadAll(), throwsA(anything));
      expect(s.store.snapshot, equals(last));
      expect(s.store.reminders, isEmpty);
    });

    test('AC#2 ghi sau dispose → Err(Unknown); DB không đổi (mở lại bằng tệp)', () async {
      final first = await _open(openFamilyDatabase(dir), seed: FamilyState(sampleFamily(), const []));
      await first.store.dispose();

      final result = await first.persons.save(const Person(id: newPersonId, fullName: 'Sau dispose'));
      expect(result, isErrUnknown());

      final second = await _open(openFamilyDatabase(dir));
      expect(second.store.snapshot, equals(sampleFamily()));
    });
  });

  // ───────────────────────────── CP2-D: seed-if-empty ─────────────────────────────
  //
  // API mà tv2-data-backend PHẢI cung cấp (QA chốt chữ ký; KHÔNG import nepnha_core/testing trong lib/):
  //
  //   lib/data/datasources/local/family_local_data_source.dart
  //     /// `loadAll()` ném khi KHÔNG có hàng household nào (DB trống). Kiểu riêng để phân biệt với DB hỏng.
  //     /// Không thêm thành viên vào interface FamilyLocalDataSource (`_SpyDataSource` của test concurrency
  //     /// `implements` nó).
  //     final class FamilyDataEmpty implements Exception { const FamilyDataEmpty([this.message]); final String? message; }
  //   lib/data/stores/persistent_family_store.dart
  //     /// Seed một lần. Không ném, không đóng [dataSource] (người gọi sở hữu).
  //     ///  1. `integrityProblem(initial.snapshot) != null` → Err(Unknown(problem)), không chạm DB.
  //     ///  2. `dataSource.loadAll()`:
  //     ///       - trả dữ liệu (đã có household) → Ok, KHÔNG ghi gì;
  //     ///       - ném FamilyDataEmpty → `dataSource.apply(FamilyChangeSet.replaceAll(initial))` (MỘT transaction);
  //     ///         lỗi apply → Err(Unknown(cause)), DB vẫn trống (rollback);
  //     ///       - ném lỗi khác (DB hỏng, đã đóng) → Err(Unknown(cause)), KHÔNG ghi gì (không ghi đè DB hỏng).
  //     static Future<Result<void>> seedIfEmpty(FamilyLocalDataSource dataSource, FamilyState initial);
  //
  // Bootstrap CP2-E gọi: seedIfEmpty(dao, kDebugMode ? FamilyState(sampleFamily(), const []) : defaultRelease)
  // rồi PersistentFamilyStore.open(dao). Mặc định release (M-3): xem `_releaseDefault` bên dưới.
  group('CP2-D AC#5 seedIfEmpty', () {
    const nhaId = '5e1f2a3b-4c5d-4e6f-8a7b-9c0d1e2f3a4b';

    /// Mặc định release M-3 (TV2-CP2-PREP.md §2-A): household UUID mới, tên rỗng, vùng north,
    /// tien_thuong false, day30/leap null, nhắc 07:00, không bật ngày lễ, KHÔNG có người nào.
    FamilyState releaseDefault() => FamilyState(
      FamilySnapshot(
        household: const Household(id: nhaId, name: '', regionDefault: Region.north),
        persons: const [],
        marriages: const [],
        deathDates: const [],
        dateSources: const [],
        recordings: const [],
        familyRules: FamilyRules(
          householdId: nhaId,
          tienThuongEnabled: false,
          reminderHour: 7,
          holidaysEnabled: const [],
        ),
        customRules: const [],
      ),
      const [],
    );

    late FamilyDatabase db;
    late FamilyDao dao;

    setUp(() {
      db = FamilyDatabase(NativeDatabase.memory());
      dao = FamilyDao(db);
    });
    tearDown(() => dao.close());

    Future<void> expectStillEmpty(FamilyDao d) async {
      await expectLater(d.loadAll(), throwsA(isA<FamilyDataEmpty>()), reason: 'DB phải vẫn trống');
    }

    test('AC#5 DB trống + initial = sampleFamily() + 1 nhắc → Ok; open đọc đúng: 25 người, nhắc, snapshot bằng '
        'initial', () async {
      final initial = FamilyState(sampleFamily(), [_holiday(_holidayAId)]);

      final result = await PersistentFamilyStore.seedIfEmpty(dao, initial);

      expect(result, isA<Ok<void>>());
      final store = okValue(await PersistentFamilyStore.open(dao));
      addTearDown(store.dispose);
      expect(store.snapshot, equals(sampleFamily()));
      expect(store.snapshot.persons, hasLength(25));
      expect(store.reminders, equals([_holiday(_holidayAId)]));
    });

    test('AC#5 seed trên tệp thật (thư mục có dấu): đóng rồi mở lại → vẫn 25 người đúng thứ tự', () async {
      final fileDao = FamilyDao(openFamilyDatabase(dir));
      expect(await PersistentFamilyStore.seedIfEmpty(fileDao, FamilyState(sampleFamily(), const [])), isA<Ok<void>>());
      await fileDao.close();

      final second = await _open(openFamilyDatabase(dir));

      expect(second.store.snapshot, equals(sampleFamily()));
      expect(second.store.snapshot.persons.map((p) => p.id).toList(),
          equals(sampleFamily().persons.map((p) => p.id).toList()));
    });

    test('AC#5 DB đã có dữ liệu → Ok nhưng KHÔNG ghi đè (kể cả initial khác hẳn): dữ liệu và nhắc cũ nguyên',
        () async {
      await dao.apply(FamilyChangeSet.replaceAll(FamilyState(sampleFamily(), [_holiday(_holidayAId)])));

      final result = await PersistentFamilyStore.seedIfEmpty(dao, releaseDefault());

      expect(result, isA<Ok<void>>());
      final loaded = await dao.loadAll();
      expect(loaded.snapshot, equals(sampleFamily()));
      expect(loaded.snapshot.household.id, isNot(nhaId));
      expect(loaded.reminders, equals([_holiday(_holidayAId)]));
    });

    test('AC#5 gọi hai lần là idempotent: seed đúng một lần (lần hai Ok, không đổi, không trùng 50 người)',
        () async {
      final initial = FamilyState(sampleFamily(), const []);

      final first = await PersistentFamilyStore.seedIfEmpty(dao, initial);
      final second = await PersistentFamilyStore.seedIfEmpty(dao, initial);
      final other = await PersistentFamilyStore.seedIfEmpty(dao, releaseDefault());

      expect(first, isA<Ok<void>>());
      expect(second, isA<Ok<void>>());
      expect(other, isA<Ok<void>>());
      final loaded = await dao.loadAll();
      expect(loaded.snapshot, equals(sampleFamily()));
      expect(loaded.snapshot.persons, hasLength(25));
    });

    test('AC#5 initial vi phạm toàn vẹn (cha không tồn tại; đường dẫn media sai) → Err(Unknown), DB vẫn trống',
        () async {
      final badParent = sampleFamily().copyWith(
        persons: [...sampleFamily().persons, const Person(id: newPersonId, fullName: 'Mồ côi', fatherId: missingId)],
      );
      final badPhoto = sampleFamily().copyWith(
        persons: [...sampleFamily().persons, const Person(id: newPersonId, fullName: 'Ảnh sai', photoPath: '/tmp/x.jpg')],
      );

      expect(await PersistentFamilyStore.seedIfEmpty(dao, FamilyState(badParent, const [])), isErrUnknown());
      expect(await PersistentFamilyStore.seedIfEmpty(dao, FamilyState(badPhoto, const [])), isErrUnknown());

      await expectStillEmpty(dao);
      expect(await PersistentFamilyStore.open(dao), isErrUnknown());
    });

    test('AC#5 lỗi giữa chừng (CHECK reminder_hour hỏng sau khi đã chèn nhiều hàng) → Err(Unknown), rollback: DB '
        'vẫn trống; sau đó seed hợp lệ vẫn được', () async {
      final bad = _badRulesSnapshot(sampleFamily(), newHousehold: true);

      final result = await PersistentFamilyStore.seedIfEmpty(dao, FamilyState(bad, const []));

      expect(result, isErrUnknown());
      await expectStillEmpty(dao);
      expect(await db.customSelect('SELECT COUNT(*) AS n FROM person').getSingle().then((r) => r.read<int>('n')), 0);
      expect(await db.customSelect('SELECT COUNT(*) AS n FROM household').getSingle().then((r) => r.read<int>('n')), 0);

      expect(await PersistentFamilyStore.seedIfEmpty(dao, FamilyState(sampleFamily(), const [])), isA<Ok<void>>());
      expect((await dao.loadAll()).snapshot, equals(sampleFamily()));
    });

    test('AC#5 nhắc trỏ người không tồn tại / trùng id nhắc → Err(Unknown), rollback: DB vẫn trống', () async {
      final orphanReminder = FamilyState(sampleFamily(), [_gio(_gioMinhId, missingId)]);
      final duplicateReminders = FamilyState(sampleFamily(), [_holiday(_holidayAId), _holiday(_holidayAId, day: 7)]);

      expect(await PersistentFamilyStore.seedIfEmpty(dao, orphanReminder), isErrUnknown());
      await expectStillEmpty(dao);
      expect(await PersistentFamilyStore.seedIfEmpty(dao, duplicateReminders), isErrUnknown());
      await expectStillEmpty(dao);
    });

    test('AC#5 DB có household nhưng hỏng (thiếu family_rules) → Err(Unknown), KHÔNG ghi đè: household cũ còn, '
        'không người nào được chèn', () async {
      await db.customStatement(
        "INSERT INTO household (id, name, region_default, created_at) "
        "VALUES ('$nhaId', 'Nhà dở dang', 'south', '2026-01-01T00:00:00.000Z')",
      );

      final result = await PersistentFamilyStore.seedIfEmpty(dao, FamilyState(sampleFamily(), const []));

      expect(result, isErrUnknown());
      final households = await db.customSelect('SELECT id, name FROM household').get();
      expect(households.map((r) => (r.read<String>('id'), r.read<String>('name'))).toList(),
          equals([(nhaId, 'Nhà dở dang')]));
      expect(await db.customSelect('SELECT COUNT(*) AS n FROM person').getSingle().then((r) => r.read<int>('n')), 0);
    });

    test('AC#5 seedIfEmpty không đóng data source (người gọi sở hữu) — sau seed vẫn loadAll được; trên data source '
        'đã đóng → Err(Unknown), không ném', () async {
      expect(await PersistentFamilyStore.seedIfEmpty(dao, FamilyState(sampleFamily(), const [])), isA<Ok<void>>());
      expect((await dao.loadAll()).snapshot, equals(sampleFamily()));

      await dao.close();

      expect(await PersistentFamilyStore.seedIfEmpty(dao, FamilyState(sampleFamily(), const [])), isErrUnknown());
    });

    test('AC#5 M-3 release mặc định: seed rồi open → household UUID mới, tên rỗng, north; luật nhà: '
        'tien_thuong false, day30/leap null, 07:00, không ngày lễ; không có người nào', () async {
      expect(await PersistentFamilyStore.seedIfEmpty(dao, releaseDefault()), isA<Ok<void>>());

      final store = okValue(await PersistentFamilyStore.open(dao));
      addTearDown(store.dispose);

      final s = store.snapshot;
      expect(s, equals(releaseDefault().snapshot));
      expect(s.household.id, nhaId);
      expect(s.household.name, '');
      expect(s.household.regionDefault, Region.north);
      expect(s.familyRules.householdId, nhaId);
      expect(s.familyRules.tienThuongEnabled, isFalse);
      expect(s.familyRules.day30Rule, isNull);
      expect(s.familyRules.leapMonthRule, isNull);
      expect(s.familyRules.reminderHour, 7);
      expect(s.familyRules.holidaysEnabled, isEmpty);
      expect(s.persons, isEmpty);
      expect(s.marriages, isEmpty);
      expect(s.deathDates, isEmpty);
      expect(s.recordings, isEmpty);
      expect(s.customRules, isEmpty);
      expect(store.reminders, isEmpty);
      final row = await db
          .customSelect(
            'SELECT tien_thuong_enabled, day30_rule, leap_month_rule, reminder_hour, holidays_enabled FROM family_rules',
          )
          .getSingle();
      expect(row.read<int>('tien_thuong_enabled'), 0);
      expect(row.data['day30_rule'], isNull, reason: 'NULL thật, không phải chuỗi "null"');
      expect(row.data['leap_month_rule'], isNull);
      expect(row.read<int>('reminder_hour'), 7);
      expect(row.read<String>('holidays_enabled'), '[]');
    });

    test('AC#5 M-3 trên tệp thật: mặc định release bền qua đóng/mở, mở lần 2 không seed lại; store ghi tiếp được '
        '(thêm người đầu tiên) và người đó bền', () async {
      final fileDao = FamilyDao(openFamilyDatabase(dir));
      expect(await PersistentFamilyStore.seedIfEmpty(fileDao, releaseDefault()), isA<Ok<void>>());
      await fileDao.close();

      final reopenedDao = FamilyDao(openFamilyDatabase(dir));
      expect(await PersistentFamilyStore.seedIfEmpty(reopenedDao, FamilyState(sampleFamily(), const [])), isA<Ok<void>>());
      final first = okValue(await PersistentFamilyStore.open(reopenedDao));
      expect(first.snapshot, equals(releaseDefault().snapshot), reason: 'lần mở 2 không seed đè sampleFamily()');
      final persons = StorePersonRepository(first, FakeMediaStorage());
      okValue(await persons.save(const Person(id: newPersonId, fullName: 'Người đầu tiên')));
      await first.dispose();

      final third = await _open(openFamilyDatabase(dir));
      expect(third.store.snapshot.persons.map((p) => p.id).toList(), equals([newPersonId]));
      expect(third.store.snapshot.household.id, nhaId);
    });
  });
}
