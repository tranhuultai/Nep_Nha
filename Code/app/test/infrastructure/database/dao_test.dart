// Story 1.3 · CP2-C (RED) · AC#2 AC#3 AC#5 · FamilyDao (FamilyLocalDataSource trên drift).
//
// Nguồn: TV2-CP2-PREP.md §2-A (M-2), §3 (CP2-C), PKG-D1-CP2-drift-plan.md §5.1, §8 (một transaction,
// `PRAGMA defer_foreign_keys = ON`, không REPLACE, thứ tự rowid, Q2 FK CASCADE).
//
// API mà tv2-data-backend PHẢI cung cấp (QA chốt chữ ký):
//
//   lib/data/datasources/local/family_local_data_source.dart   (Dart thuần, import domain/models/nepnha_core)
//     abstract interface class FamilyLocalDataSource {
//       /// Đọc toàn bộ DB: mỗi bảng một truy vấn, hàng theo rowid (thứ tự chèn). DB chưa có household
//       /// → ném (không trả snapshot giả; bootstrap CP2-D xử lý).
//       Future<FamilyState> loadAll();
//       /// Áp [changes] trong MỘT transaction. Lỗi bất kỳ (ràng buộc, FK kiểm lúc commit, SQLite) →
//       /// rollback toàn bộ và NÉM lại (store đổi thành Err). ChangeSet rỗng → không đổi gì.
//       Future<void> apply(FamilyChangeSet changes);
//       /// Đóng kết nối. Gọi lại là no-op. Sau đó loadAll/apply ném.
//       Future<void> close();
//     }
//   lib/infrastructure/database/family_dao.dart
//     @DriftAccessor(tables: [...10 bảng])
//     class FamilyDao extends DatabaseAccessor<FamilyDatabase> with _$FamilyDaoMixin
//         implements FamilyLocalDataSource {
//       FamilyDao(FamilyDatabase db);          // close() đóng db.
//     }
//   lib/infrastructure/database/row_mappers.dart   (bool <-> INTEGER 0/1, enum.name, ngày TEXT; kiểm gián tiếp)
//   FamilyChangeSet / RowChanges: xem family_change_set_mapper_test.dart (API đầy đủ ở đầu file đó).
//
// Ngữ nghĩa DAO (kiểm ở đây): UPDATE/INSERT/DELETE theo khóa (KHÔNG INSERT OR REPLACE: đổi rowid và kích
// hoạt CASCADE); `FamilyChangeSet.replaceAll` xóa mọi bảng gia đình (con trước, household sau) rồi chèn lại
// theo đúng thứ tự list; `PRAGMA defer_foreign_keys = ON` đầu transaction nên thứ tự chèn cha/con tùy ý.
//
// Chạy trên DB in-memory thật (NativeDatabase.memory()), không mock. RED hợp lệ: các URI trên chưa tồn tại.
import 'dart:convert';

import 'package:drift/native.dart' show NativeDatabase;
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/data/datasources/local/family_local_data_source.dart';
import 'package:nepnha/data/models/family_change_set.dart';
import 'package:nepnha/data/models/family_state.dart';
import 'package:nepnha/domain/entities/stored_reminder.dart';
import 'package:nepnha/infrastructure/database/family_dao.dart';
import 'package:nepnha/infrastructure/database/family_database.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import '../../data/data_test_helpers.dart';

const _householdId = '08476c27-1a7f-43a9-beeb-40a98dba50f4';
const _gioKhangId = '1a2b3c4d-0001-4000-8000-000000000001';
const _gioMinhId = '1a2b3c4d-0002-4000-8000-000000000002';
const _holidayId = '1a2b3c4d-0003-4000-8000-000000000003';
const _marriage2Id = '1a2b3c4d-0004-4000-8000-000000000004';
const _khangHoaMarriageId = '30b47ebd-6990-4dd6-bfba-b4025425de7d';

StoredReminder _gio(String id, String personId, {int day = 8, bool scheduled = false}) => StoredReminder(
  id: id,
  kind: ReminderKind.gio,
  personId: personId,
  solarDate: SolarDate(2027, 2, day),
  offsetDays: 0,
  scheduled: scheduled,
);

final _holiday = StoredReminder(
  id: _holidayId,
  kind: ReminderKind.holiday,
  solarDate: SolarDate(2027, 2, 6),
  offsetDays: -1,
  scheduled: true,
);

FamilyState _seedState() => FamilyState(sampleFamily(), [
  _gio(_gioKhangId, khangId),
  _gio(_gioMinhId, minhId, day: 9),
  _holiday,
]);

const _newPerson = Person(id: newPersonId, fullName: 'Người mới', gender: Gender.female);

void main() {
  late FamilyDatabase db;
  late FamilyDao dao;

  setUp(() {
    db = FamilyDatabase(NativeDatabase.memory());
    dao = FamilyDao(db);
  });
  tearDown(() => dao.close());

  Future<void> seed([FamilyState? state]) => dao.apply(FamilyChangeSet.replaceAll(state ?? _seedState()));

  Future<List<Map<String, Object?>>> rows(String sql) async => [
    for (final r in await db.customSelect(sql).get()) r.data,
  ];
  Future<Object?> scalar(String sql) async => (await rows(sql)).single.values.single;

  void expectState(FamilyState actual, FamilyState expected) {
    expect(actual.snapshot, equals(expected.snapshot));
    expect(actual.reminders, equals(expected.reminders));
  }

  group('AC#2 hợp đồng và đọc', () {
    test('AC#2 FamilyDao là FamilyLocalDataSource', () {
      expect(dao, isA<FamilyLocalDataSource>());
    });

    test('AC#5 DB trống: loadAll ném (không trả snapshot giả)', () async {
      await expectLater(dao.loadAll(), throwsA(anything));
    });

    // CP2-D (seed-if-empty): "trống" phải phân biệt được với "hỏng" bằng KIỂU ngoại lệ, vì
    // `PersistentFamilyStore.seedIfEmpty` chỉ được seed khi nguồn báo trống (không ghi đè DB hỏng).
    // API (QA chốt, data-backend thêm vào family_local_data_source.dart, KHÔNG thêm thành viên vào
    // interface FamilyLocalDataSource vì test concurrency có `_SpyDataSource implements` nó):
    //   final class FamilyDataEmpty implements Exception { const FamilyDataEmpty([this.message]); final String? message; }
    // `loadAll()` ném FamilyDataEmpty khi KHÔNG có hàng household nào.
    test('CP2-D AC#5 DB trống (không có household): loadAll ném FamilyDataEmpty', () async {
      await expectLater(dao.loadAll(), throwsA(isA<FamilyDataEmpty>()));
    });

    test('CP2-D DB không có household nhưng còn person: báo DB hỏng, không báo trống và không xóa dữ liệu', () async {
      await db.customStatement(
        "INSERT INTO person (id, full_name, is_unknown_name, gender, is_living, is_self, needs_info) "
        "VALUES ('orphan-person', 'Dữ liệu còn lại', 0, 'male', 1, 0, 0)",
      );

      await expectLater(dao.loadAll(), throwsA(isA<StateError>()));
      expect(await scalar('SELECT COUNT(*) FROM person'), 1);
    });

    test('CP2-D AC#5 DB có household nhưng thiếu family_rules (hỏng): loadAll ném và KHÔNG phải FamilyDataEmpty',
        () async {
      await db.customStatement(
        "INSERT INTO household (id, name, region_default, created_at) "
        "VALUES ('$_householdId', 'Nhà dở dang', 'north', '2026-01-01T00:00:00.000Z')",
      );

      await expectLater(
        dao.loadAll(),
        throwsA(allOf(isNot(isA<FamilyDataEmpty>()), anything)),
      );
    });

    test('AC#5 replaceAll(sampleFamily) lên DB trống rồi loadAll → snapshot bằng sampleFamily() (25 người)',
        () async {
      await dao.apply(FamilyChangeSet.replaceAll(FamilyState(sampleFamily(), const [])));

      final loaded = await dao.loadAll();

      expect(loaded.snapshot, equals(sampleFamily()));
      expect(loaded.snapshot.persons, hasLength(25));
      expect(loaded.reminders, isEmpty);
      expect(await scalar('SELECT COUNT(*) FROM person'), 25);
      expect(await scalar('SELECT COUNT(*) FROM household'), 1);
    });

    test('AC#5 mọi bảng của sampleFamily có đúng số hàng', () async {
      await seed();
      const expected = {
        'household': 1,
        'person': 25,
        'marriage': 7,
        'death_date': 6,
        'date_source': 3,
        'recording': 1,
        'family_rules': 1,
        'custom_rule': 1,
        'reminder': 3,
      };
      for (final entry in expected.entries) {
        expect(
          await scalar('SELECT COUNT(*) FROM ${entry.key}'),
          entry.value,
          reason: 'bảng ${entry.key}',
        );
      }
    });

    test('AC#3 loadAll giữ thứ tự chèn (rowid): người đảo ngược (con trước cha) và nhắc đảo vẫn đúng thứ tự',
        () async {
      final base = _seedState();
      final reordered = FamilyState(
        base.snapshot.copyWith(
          persons: base.snapshot.persons.reversed.toList(),
          marriages: base.snapshot.marriages.reversed.toList(),
        ),
        base.reminders.reversed.toList(),
      );

      await seed(reordered);
      final loaded = await dao.loadAll();

      expect(loaded.snapshot.persons.map((p) => p.id).toList(),
          equals(reordered.snapshot.persons.map((p) => p.id).toList()));
      expectState(loaded, reordered);
    });

    test('AC#3 replaceAll lên DB đã có dữ liệu: bản cũ biến mất hoàn toàn, household vẫn đúng một hàng',
        () async {
      await seed();
      const otherHousehold = Household(id: 'nha-khac-1', name: 'Nhà khác', regionDefault: Region.south);
      final other = FamilyState(
        FamilySnapshot(
          household: otherHousehold,
          persons: const [_newPerson],
          marriages: const [],
          deathDates: const [],
          dateSources: const [],
          recordings: const [],
          familyRules: FamilyRules(
            householdId: 'nha-khac-1',
            tienThuongEnabled: false,
            reminderHour: 20,
            holidaysEnabled: const [],
          ),
          customRules: const [],
        ),
        const [],
      );

      await dao.apply(FamilyChangeSet.replaceAll(other));

      expectState(await dao.loadAll(), other);
      expect(await scalar('SELECT COUNT(*) FROM household'), 1);
      expect(await scalar('SELECT COUNT(*) FROM person'), 1);
      expect(await scalar('SELECT COUNT(*) FROM reminder'), 0);
    });

    test('AC#3 ChangeSet rỗng: apply không đổi gì', () async {
      await seed();

      await dao.apply(const FamilyChangeSet());

      expectState(await dao.loadAll(), _seedState());
    });
  });

  group('AC#2 CRUD theo khóa, không REPLACE', () {
    test('AC#2 UPDATE người giữ rowid, giữ thứ tự, KHÔNG kích hoạt CASCADE/SET NULL của dữ liệu liên quan',
        () async {
      await seed();
      final rowidBefore = await scalar("SELECT rowid FROM person WHERE id = '$khangId'");
      final edited = sampleFamily().personById(khangId)!.copyWith(fullName: 'Trần Văn Khang (sửa)');

      await dao.apply(FamilyChangeSet(persons: RowChanges(updated: [edited])));

      expect(await scalar("SELECT rowid FROM person WHERE id = '$khangId'"), rowidBefore);
      expect(await scalar("SELECT full_name FROM person WHERE id = '$khangId'"), 'Trần Văn Khang (sửa)');
      expect(await scalar("SELECT father_id FROM person WHERE id = '$minhId'"), khangId,
          reason: 'REPLACE sẽ xóa hàng cha và đặt father_id NULL');
      expect(await scalar("SELECT COUNT(*) FROM marriage WHERE id = '$_khangHoaMarriageId'"), 1);
      expect(await scalar("SELECT COUNT(*) FROM death_date WHERE person_id = '$khangId'"), 1);
      expect(await scalar("SELECT COUNT(*) FROM recording WHERE subject_id = '$khangId'"), 1);
      expect(await scalar("SELECT COUNT(*) FROM reminder WHERE person_id = '$khangId'"), 1);
      final loaded = await dao.loadAll();
      expect(loaded.snapshot.persons.map((p) => p.id).toList(),
          equals(sampleFamily().persons.map((p) => p.id).toList()));
    });

    test('AC#2 INSERT người mới nằm cuối; UPDATE death_date/nhắc/quy ước/household theo khóa giữ thứ tự',
        () async {
      await seed();
      final snap = sampleFamily();
      final death = snap.deathDates.firstWhere((d) => d.personId == khangId).copyWith(verified: false);
      final reminder = _gio(_gioKhangId, khangId, scheduled: true);
      final rules = snap.familyRules.copyWith(reminderHour: 9);
      final household = snap.household.copyWith(name: 'Nhà mới', regionDefault: Region.south);

      await dao.apply(
        FamilyChangeSet(
          household: household,
          familyRules: rules,
          persons: const RowChanges(inserted: [_newPerson]),
          deathDates: RowChanges(updated: [death]),
          reminders: RowChanges(updated: [reminder]),
        ),
      );

      final loaded = await dao.loadAll();
      expect(loaded.snapshot.persons.last, _newPerson);
      expect(loaded.snapshot.persons, hasLength(26));
      expect(loaded.snapshot.household, household);
      expect(loaded.snapshot.familyRules, rules);
      expect(loaded.snapshot.deathDates.map((d) => d.personId).toList(),
          equals(snap.deathDates.map((d) => d.personId).toList()));
      expect(loaded.snapshot.deathDates.firstWhere((d) => d.personId == khangId).verified, isFalse);
      expect(loaded.reminders.first, reminder);
      expect(loaded.reminders.map((r) => r.id).toList(), equals([_gioKhangId, _gioMinhId, _holidayId]));
    });

    test('AC#2 chèn con TRƯỚC cha trong cùng ChangeSet được nhận (defer_foreign_keys)', () async {
      await seed();
      const child = Person(id: newPerson2Id, fullName: 'Con', fatherId: newPersonId);

      await dao.apply(const FamilyChangeSet(persons: RowChanges(inserted: [child, _newPerson])));

      final loaded = await dao.loadAll();
      expect(loaded.snapshot.persons.map((p) => p.id).toList().sublist(25), equals([newPerson2Id, newPersonId]));
      expect(loaded.snapshot.personById(newPerson2Id)!.fatherId, newPersonId);
    });

    test('AC#2 xóa cha: father_id con thành NULL (SET NULL), mother_id giữ; hôn nhân/ngày mất/ghi âm/nhắc '
        'của cha bị CASCADE; người khác còn', () async {
      await seed();

      await dao.apply(const FamilyChangeSet(persons: RowChanges(deleted: [khangId])));

      final loaded = await dao.loadAll();
      expect(loaded.snapshot.personById(khangId), isNull);
      expect(loaded.snapshot.persons, hasLength(24));
      for (final childId in [minhId, hanhId, namId]) {
        final child = loaded.snapshot.personById(childId)!;
        expect(child.fatherId, isNull, reason: '$childId.father_id phải NULL');
        expect(child.motherId, hoaId);
      }
      expect(loaded.snapshot.marriages.any((m) => m.id == _khangHoaMarriageId), isFalse);
      expect(loaded.snapshot.marriages, hasLength(6));
      expect(loaded.snapshot.deathDates.any((d) => d.personId == khangId), isFalse);
      expect(loaded.snapshot.recordings, isEmpty);
      expect(loaded.reminders.map((r) => r.id).toList(), equals([_gioMinhId, _holidayId]));
      expect(loaded.snapshot.personById(hoaId), isNotNull);
    });

    test('AC#2 Q2 xóa người xóa nhắc của người đó ở DB (FK CASCADE) mà ChangeSet không cần liệt kê; '
        'nhắc ngày lễ còn', () async {
      await seed();

      await dao.apply(const FamilyChangeSet(persons: RowChanges(deleted: [minhId])));

      expect(await scalar("SELECT COUNT(*) FROM reminder WHERE person_id = '$minhId'"), 0);
      expect((await dao.loadAll()).reminders.map((r) => r.id).toList(), equals([_gioKhangId, _holidayId]));
    });

    test('AC#2 xóa một hàng đã bị CASCADE xóa trước đó trong cùng ChangeSet không gây lỗi', () async {
      await seed();

      await dao.apply(
        const FamilyChangeSet(
          persons: RowChanges(deleted: [minhId]),
          reminders: RowChanges(deleted: [_gioMinhId]),
        ),
      );

      expect((await dao.loadAll()).reminders.map((r) => r.id).toList(), equals([_gioKhangId, _holidayId]));
    });

    test('AC#2 ca 2 vợ: một người có hai hôn nhân (order_index 1, 2); xóa vợ hai chỉ mất hôn nhân đó',
        () async {
      await seed();
      const wife2 = Person(id: newPersonId, fullName: 'Vợ hai', gender: Gender.female);
      const marriage2 = Marriage(id: _marriage2Id, personAId: khangId, personBId: newPersonId, orderIndex: 2);

      await dao.apply(
        const FamilyChangeSet(
          persons: RowChanges(inserted: [wife2]),
          marriages: RowChanges(inserted: [marriage2]),
        ),
      );
      final both = (await dao.loadAll()).snapshot.marriages.where((m) => m.personAId == khangId).toList();
      expect(both.map((m) => m.orderIndex).toList(), equals([1, 2]));
      expect(both.last, marriage2);

      await dao.apply(const FamilyChangeSet(persons: RowChanges(deleted: [newPersonId])));

      final after = await dao.loadAll();
      final remaining = after.snapshot.marriages.where((m) => m.personAId == khangId).toList();
      expect(remaining.map((m) => m.id).toList(), equals([_khangHoaMarriageId]));
      expect(after.snapshot.personById(khangId), isNotNull);
      expect(after.snapshot.personById(hoaId), isNotNull);
    });

    test('AC#2 nhắc: thêm, sửa, xóa theo id; thứ tự list giữ nguyên', () async {
      await seed();
      const extraId = '1a2b3c4d-0009-4000-8000-000000000009';
      final extra = _gio(extraId, hoaId, day: 12);

      await dao.apply(
        FamilyChangeSet(
          reminders: RowChanges(
            deleted: const [_gioMinhId],
            updated: [_holiday.copyWith(scheduled: false)],
            inserted: [extra],
          ),
        ),
      );

      final loaded = await dao.loadAll();
      expect(loaded.reminders.map((r) => r.id).toList(), equals([_gioKhangId, _holidayId, extraId]));
      expect(loaded.reminders[1].scheduled, isFalse);
    });

    test('AC#2 nhắc tham chiếu người không tồn tại bị DB từ chối (FK) và không để lại gì', () async {
      await seed();

      await expectLater(
        dao.apply(FamilyChangeSet(reminders: RowChanges(inserted: [_gio(_gioKhangId, missingId)]))),
        throwsA(anything),
      );

      expectState(await dao.loadAll(), _seedState());
    });
  });

  group('AC#3 một transaction: lỗi giữa chừng → rollback, FK kiểm lúc commit', () {
    test('AC#3 thêm người hợp lệ + CHECK reminder_hour=99 hỏng ở bước sau → ném, người mới không có trong DB',
        () async {
      await seed();
      final badRules = sampleFamily().familyRules.copyWith(reminderHour: 99);

      await expectLater(
        dao.apply(
          FamilyChangeSet(
            familyRules: badRules,
            persons: const RowChanges(inserted: [_newPerson]),
          ),
        ),
        throwsA(anything),
      );

      expectState(await dao.loadAll(), _seedState());
      expect(await scalar("SELECT COUNT(*) FROM person WHERE id = '$newPersonId'"), 0);
    });

    test('AC#3 replaceAll giữa chừng hỏng (người đã chèn, quy ước CHECK hỏng) → rollback, đọc lại DB là dữ liệu cũ',
        () async {
      await seed();
      final bad = FamilyState(
        FamilySnapshot(
          household: const Household(id: 'nha-hong', name: 'Hỏng', regionDefault: Region.north),
          persons: const [_newPerson],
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
        ),
        const [],
      );

      await expectLater(dao.apply(FamilyChangeSet.replaceAll(bad)), throwsA(anything));

      expectState(await dao.loadAll(), _seedState());
      expect(await scalar('SELECT COUNT(*) FROM household'), 1);
      expect(await scalar("SELECT id FROM household"), _householdId);
    });

    test('AC#3 hôn nhân trỏ người không tồn tại: FK bị kiểm lúc COMMIT → ném, rollback, DB dùng tiếp được',
        () async {
      await seed();

      await expectLater(
        dao.apply(
          const FamilyChangeSet(
            marriages: RowChanges(
              inserted: [Marriage(id: _marriage2Id, personAId: minhId, personBId: missingId, orderIndex: 2)],
            ),
          ),
        ),
        throwsA(anything),
      );

      expectState(await dao.loadAll(), _seedState());
      expect(await rows('PRAGMA foreign_key_check'), isEmpty);
      await dao.apply(const FamilyChangeSet(persons: RowChanges(inserted: [_newPerson])));
      expect((await dao.loadAll()).snapshot.persons.last, _newPerson);
    });

    test('AC#3 photo_path không bắt đầu bằng media/ bị CHECK của DB từ chối (lớp thứ hai sau integrityProblem)',
        () async {
      await seed();

      await expectLater(
        dao.apply(
          FamilyChangeSet(
            persons: RowChanges(inserted: [_newPerson.copyWith(photoPath: 'x.jpg')]),
          ),
        ),
        throwsA(anything),
      );

      expectState(await dao.loadAll(), _seedState());
    });

    test('AC#3 sau commit thành công và sau rollback: defer_foreign_keys đã về 0, foreign_keys vẫn 1', () async {
      await seed();
      expect(await scalar('PRAGMA defer_foreign_keys'), 0);
      expect(await scalar('PRAGMA foreign_keys'), 1);

      await expectLater(
        dao.apply(
          FamilyChangeSet(
            familyRules: sampleFamily().familyRules.copyWith(reminderHour: 99),
          ),
        ),
        throwsA(anything),
      );

      expect(await scalar('PRAGMA defer_foreign_keys'), 0);
      expect(await scalar('PRAGMA foreign_keys'), 1);
    });
  });

  group('AC#1 AC#5 kiểu lưu thực tế (bool = INTEGER 0/1, ngày TEXT, enum = name)', () {
    test('AC#5 bool lưu INTEGER thuần 0/1 ở mọi bảng', () async {
      await seed();

      final living = await rows("SELECT typeof(is_living) AS t, is_living AS v FROM person WHERE id = '$khangId'");
      expect(living.single, equals({'t': 'integer', 'v': 0}));
      final unknown = await rows("SELECT typeof(is_unknown_name) AS t, is_unknown_name AS v FROM person WHERE id = '$baCoId'");
      expect(unknown.single, equals({'t': 'integer', 'v': 1}));
      final self = await rows("SELECT is_self AS v, needs_info AS n FROM person WHERE id = '$anId'");
      expect(self.single, equals({'v': 1, 'n': 0}));
      final verified = await rows("SELECT typeof(verified) AS t, verified AS v FROM death_date WHERE person_id = '$khangId'");
      expect(verified.single, equals({'t': 'integer', 'v': 1}));
      final consent = await rows('SELECT typeof(consent_recorded) AS t, consent_recorded AS v FROM recording');
      expect(consent.single, equals({'t': 'integer', 'v': 1}));
      final tienThuong = await rows('SELECT typeof(tien_thuong_enabled) AS t, tien_thuong_enabled AS v FROM family_rules');
      expect(tienThuong.single, equals({'t': 'integer', 'v': 1}));
      final scheduled = await rows("SELECT typeof(scheduled) AS t, scheduled AS v FROM reminder WHERE id = '$_holidayId'");
      expect(scheduled.single, equals({'t': 'integer', 'v': 1}));
    });

    test('AC#5 ngày mất: dương TEXT YYYY-MM-DD; âm 4 cột (nhuận = 1); enum theo name; UTC ISO-8601', () async {
      await seed();

      final phuc = await rows("SELECT solar_date, lunar_year, lunar_month, lunar_day, lunar_leap, region, status FROM death_date WHERE person_id = '$phucId'");
      expect(phuc.single, equals({
        'solar_date': '1972-03-10',
        'lunar_year': null,
        'lunar_month': null,
        'lunar_day': null,
        'lunar_leap': null,
        'region': 'south',
        'status': 'needsConfirmation',
      }));
      final mai = await rows("SELECT lunar_year, lunar_month, lunar_day, lunar_leap, calendar_tz FROM death_date WHERE person_id = '$maiId'");
      expect(mai.single, equals({
        'lunar_year': 2020,
        'lunar_month': 4,
        'lunar_day': 15,
        'lunar_leap': 1,
        'calendar_tz': 'utc7',
      }));
      final khang = await rows("SELECT typeof(confirmed_at) AS t, confirmed_at AS v FROM death_date WHERE person_id = '$khangId'");
      expect(khang.single['t'], 'text');
      expect(khang.single['v'] as String, allOf(startsWith('2026-11-20T02:00:00'), endsWith('Z')));
      final rec = await rows('SELECT created_at, duration_s, file_path FROM recording');
      expect(rec.single['created_at'] as String, allOf(startsWith('2026-11-28T09:30:00'), endsWith('Z')));
      expect(rec.single['duration_s'], 312);
      expect(rec.single['file_path'], 'media/ghi-am/16fa222f.m4a');
    });

    test('AC#5 enum TEXT theo name và danh sách ngày lễ là JSON array giữ thứ tự', () async {
      await seed();

      final rules = await rows('SELECT leap_month_rule, day30_rule, reminder_hour, holidays_enabled FROM family_rules');
      expect(rules.single['leap_month_rule'], 'regularMonth');
      expect(rules.single['day30_rule'], isNull);
      expect(rules.single['reminder_hour'], 7);
      expect(jsonDecode(rules.single['holidays_enabled'] as String), equals(['tet-nguyen-dan', 'ram-thang-gieng', 'thanh-minh']));
      expect(await scalar("SELECT gender FROM person WHERE id = '$khangId'"), 'male');
      expect(await scalar("SELECT kind FROM reminder WHERE id = '$_gioKhangId'"), 'gio');
      expect(await scalar("SELECT kind FROM reminder WHERE id = '$_holidayId'"), 'holiday');
      expect(await scalar("SELECT solar_date FROM reminder WHERE id = '$_holidayId'"), '2027-02-06');
      expect(await scalar("SELECT kind FROM date_source WHERE person_id = '$maiId'"), 'document');
      expect(await scalar('SELECT region_default FROM household'), 'north');
    });

    test('AC#5 chuỗi có dấu tiếng Việt, nháy đơn, xuống dòng, ký tự SQL đều khứ hồi nguyên vẹn', () async {
      await seed();
      const nasty = "Thừa Thiên – Huế; DROP TABLE person;-- O'Brien \"x\"\nDòng 2 ✓";
      final edited = sampleFamily().personById(khangId)!.copyWith(hometown: nasty, biography: nasty);

      await dao.apply(FamilyChangeSet(persons: RowChanges(updated: [edited])));

      final loaded = (await dao.loadAll()).snapshot.personById(khangId)!;
      expect(loaded.hometown, nasty);
      expect(loaded.biography, nasty);
      expect(await scalar('SELECT COUNT(*) FROM person'), 25);
    });
  });

  group('AC#2 đóng kết nối', () {
    test('AC#2 close() rồi loadAll/apply ném; close lặp là no-op', () async {
      await seed();

      await dao.close();
      await dao.close();

      await expectLater(dao.loadAll(), throwsA(anything));
      await expectLater(dao.apply(const FamilyChangeSet(persons: RowChanges(inserted: [_newPerson]))), throwsA(anything));
      await expectLater(dao.apply(const FamilyChangeSet()), throwsA(anything));
    });
  });
}
