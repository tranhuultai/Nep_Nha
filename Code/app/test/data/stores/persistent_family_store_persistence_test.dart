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
}
