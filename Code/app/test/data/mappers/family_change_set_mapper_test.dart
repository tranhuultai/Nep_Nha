// Story 1.3 · CP2-C (RED) · AC#3 · Mapper diff trước → sau: FamilyState → FamilyChangeSet.
//
// Nguồn: TV2-CP2-PREP.md §3 (CP2-C: "diff trước→sau theo PK, thứ tự FK, giữ thứ tự rowid"),
// PKG-D1-CP2-drift-plan.md §3 (W1 snapshot-diff: DELETE/UPDATE/INSERT theo PK, không REPLACE).
//
// API mà tv2-data-backend PHẢI cung cấp (QA chốt chữ ký; test này, dao_test.dart và hai test store
// dùng đúng chữ ký này):
//
//   lib/data/models/family_change_set.dart  (Dart thuần; chỉ import nepnha_core, domain, family_state)
//     /// Thay đổi một bảng. Khóa chính: `id`; riêng death_date là `personId`.
//     final class RowChanges<T> {
//       const RowChanges({
//         this.deleted = const <String>[],   // khóa chính của hàng bị xóa
//         this.updated = const [],           // hàng cùng khóa, nội dung đổi (theo thứ tự list SAU)
//         this.inserted = const [],          // hàng mới (theo thứ tự list SAU, luôn ở cuối)
//       });
//       bool get isEmpty;                    // cả ba rỗng
//     }
//     final class FamilyChangeSet {
//       const FamilyChangeSet({
//         this.household,                    // Household?  khác null = UPDATE hàng household (cùng id)
//         this.familyRules,                  // FamilyRules? khác null = UPDATE hàng family_rules
//         this.customRules = const RowChanges<CustomRule>(),
//         this.persons = const RowChanges<Person>(),
//         this.marriages = const RowChanges<Marriage>(),
//         this.deathDates = const RowChanges<DeathDate>(),
//         this.dateSources = const RowChanges<DateSource>(),
//         this.recordings = const RowChanges<Recording>(),
//         this.reminders = const RowChanges<StoredReminder>(),
//       }) : replacement = null;
//       /// Chế độ thay toàn bộ: xóa mọi hàng rồi chèn lại [state] theo đúng thứ tự list
//       /// (dùng khi DB trống, replaceAll, hoặc thứ tự hàng không thể giữ bằng diff tăng dần).
//       FamilyChangeSet.replaceAll(FamilyState state);   // replacement = state, mọi trường khác rỗng/null
//       final FamilyState? replacement;
//       bool get isEmpty;                    // replacement == null và mọi trường rỗng/null
//     }
//
//   lib/data/mappers/family_change_set_mapper.dart
//     FamilyChangeSet diffFamilyState(FamilyState before, FamilyState after);
//
// Quy tắc diff (khóa = PK; so sánh bằng ==, không bằng identical):
//  - Chế độ TĂNG DẦN chỉ hợp lệ khi với MỌI bảng: sau = (trước trừ `deleted`, hàng `updated` thay tại chỗ)
//    + `inserted` nối ở cuối. Khi đó thứ tự rowid của DB (UPDATE tại chỗ, INSERT thêm cuối) khớp list sau.
//  - Vi phạm (đảo thứ tự, chèn giữa, đổi household.id…) → trả `FamilyChangeSet.replaceAll(after)`.
//  - Không có khác biệt → `FamilyChangeSet()` rỗng (`isEmpty`).
//
// RED hợp lệ: hai URI trên chưa tồn tại → lỗi biên dịch uri_does_not_exist.
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/data/mappers/family_change_set_mapper.dart';
import 'package:nepnha/data/models/family_change_set.dart';
import 'package:nepnha/data/models/family_state.dart';
import 'package:nepnha/domain/entities/stored_reminder.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import '../data_test_helpers.dart';

const _gioKhangId = '1a2b3c4d-0001-4000-8000-000000000001';
const _holidayId = '1a2b3c4d-0002-4000-8000-000000000002';
const _holiday2Id = '1a2b3c4d-0003-4000-8000-000000000003';
const _newMarriageId = '1a2b3c4d-0004-4000-8000-000000000004';
const _newSourceId = '1a2b3c4d-0005-4000-8000-000000000005';
const _newRecId = '1a2b3c4d-0006-4000-8000-000000000006';
const _newRuleId = '1a2b3c4d-0007-4000-8000-000000000007';
const _khangMarriageId = '30b47ebd-6990-4dd6-bfba-b4025425de7d';
const _sampleRecId = '16fa222f-08f6-4a0a-8e3b-2c81270c6f98';

final _gioKhang = StoredReminder(
  id: _gioKhangId,
  kind: ReminderKind.gio,
  personId: khangId,
  solarDate: SolarDate(2027, 2, 8),
  offsetDays: 0,
  scheduled: false,
);
final _holiday = StoredReminder(
  id: _holidayId,
  kind: ReminderKind.holiday,
  solarDate: SolarDate(2027, 2, 6),
  offsetDays: -1,
  scheduled: false,
);
final _holiday2 = StoredReminder(
  id: _holiday2Id,
  kind: ReminderKind.holiday,
  solarDate: SolarDate(2027, 4, 5),
  offsetDays: 0,
  scheduled: true,
);

FamilyState _base() => FamilyState(sampleFamily(), [_gioKhang, _holiday]);

FamilyState _withSnapshot(FamilyState s, FamilySnapshot Function(FamilySnapshot) edit) =>
    FamilyState(edit(s.snapshot), s.reminders);

const _newPerson = Person(id: newPersonId, fullName: 'Người mới', gender: Gender.female);

Person _unlink(Person p, String removedId) {
  if (p.fatherId != removedId && p.motherId != removedId) return p;
  return rebuildPerson(
    p,
    fatherId: p.fatherId == removedId ? null : p.fatherId,
    motherId: p.motherId == removedId ? null : p.motherId,
  );
}

/// Mô phỏng lambda xóa người của Store*PersonRepository (Q2: xóa cả nhắc của người đó).
FamilyState _deletePerson(FamilyState c, String id) {
  final s = c.snapshot;
  return FamilyState(
    s.copyWith(
      persons: [
        for (final p in s.persons)
          if (p.id != id) _unlink(p, id),
      ],
      marriages: s.marriages.where((m) => m.personAId != id && m.personBId != id).toList(),
      deathDates: s.deathDates.where((d) => d.personId != id).toList(),
      dateSources: s.dateSources.where((d) => d.personId != id).toList(),
      recordings: s.recordings.where((r) => r.tellerId != id && r.subjectId != id).toList(),
    ),
    c.reminders.where((r) => r.personId != id).toList(),
  );
}

/// Trình thông dịch ChangeSet trên bộ nhớ (đúng ngữ nghĩa mà DAO phải thực hiện trên DB).
FamilyState _apply(FamilyState before, FamilyChangeSet cs) {
  final replacement = cs.replacement;
  if (replacement != null) return replacement;
  List<T> rows<T>(List<T> list, RowChanges<T> ch, String Function(T) key) {
    final deleted = ch.deleted.toSet();
    final updated = {for (final u in ch.updated) key(u): u};
    return [
      for (final r in list)
        if (!deleted.contains(key(r))) updated[key(r)] ?? r,
      ...ch.inserted,
    ];
  }

  final s = before.snapshot;
  return FamilyState(
    FamilySnapshot(
      household: cs.household ?? s.household,
      persons: rows(s.persons, cs.persons, (e) => e.id),
      marriages: rows(s.marriages, cs.marriages, (e) => e.id),
      deathDates: rows(s.deathDates, cs.deathDates, (e) => e.personId),
      dateSources: rows(s.dateSources, cs.dateSources, (e) => e.id),
      recordings: rows(s.recordings, cs.recordings, (e) => e.id),
      familyRules: cs.familyRules ?? s.familyRules,
      customRules: rows(s.customRules, cs.customRules, (e) => e.id),
    ),
    rows(before.reminders, cs.reminders, (e) => e.id),
  );
}

void _expectSameState(FamilyState actual, FamilyState expected) {
  expect(actual.snapshot, equals(expected.snapshot));
  expect(actual.reminders, equals(expected.reminders));
}

void _expectOnlyPersons(FamilyChangeSet cs) {
  expect(cs.household, isNull);
  expect(cs.familyRules, isNull);
  expect(cs.customRules.isEmpty, isTrue);
  expect(cs.marriages.isEmpty, isTrue);
  expect(cs.deathDates.isEmpty, isTrue);
  expect(cs.dateSources.isEmpty, isTrue);
  expect(cs.recordings.isEmpty, isTrue);
  expect(cs.reminders.isEmpty, isTrue);
  expect(cs.replacement, isNull);
}

void main() {
  group('AC#3 diff trạng thái trước → sau', () {
    test('AC#3 hai trạng thái bằng giá trị (instance khác) → ChangeSet rỗng, không replacement', () {
      final cs = diffFamilyState(_base(), _base());

      expect(cs.isEmpty, isTrue);
      expect(cs.replacement, isNull);
      expect(cs.persons.isEmpty, isTrue);
    });

    test('AC#3 FamilyChangeSet() và RowChanges() mặc định là rỗng', () {
      expect(const FamilyChangeSet().isEmpty, isTrue);
      expect(const RowChanges<Person>().isEmpty, isTrue);
      expect(
        const RowChanges<Person>(inserted: [_newPerson]).isEmpty,
        isFalse,
      );
      expect(const RowChanges<Person>(deleted: ['x']).isEmpty, isFalse);
    });

    test('AC#3 sửa một người → persons.updated đúng một bản mới; mọi bảng khác rỗng', () {
      final before = _base();
      final edited = before.snapshot.personById(khangId)!.copyWith(hometown: 'Huế');
      final after = _withSnapshot(
        before,
        (s) => s.copyWith(persons: [for (final p in s.persons) p.id == khangId ? edited : p]),
      );

      final cs = diffFamilyState(before, after);

      expect(cs.persons.updated, equals([edited]));
      expect(cs.persons.deleted, isEmpty);
      expect(cs.persons.inserted, isEmpty);
      _expectOnlyPersons(cs);
      expect(cs.isEmpty, isFalse);
    });

    test('AC#3 thêm người ở cuối → persons.inserted; không updated/deleted', () {
      final before = _base();
      final after = _withSnapshot(
        before,
        (s) => s.copyWith(persons: [...s.persons, _newPerson]),
      );

      final cs = diffFamilyState(before, after);

      expect(cs.persons.inserted, equals([_newPerson]));
      expect(cs.persons.updated, isEmpty);
      expect(cs.persons.deleted, isEmpty);
      _expectOnlyPersons(cs);
    });

    test('AC#3 thêm nhiều hàng ở cuối giữ nguyên thứ tự list sau (con có thể đứng trước cha: defer FK)', () {
      final before = _base();
      final child = const Person(id: newPerson2Id, fullName: 'Con', fatherId: newPersonId);
      final after = _withSnapshot(
        before,
        (s) => s.copyWith(persons: [...s.persons, child, _newPerson]),
      );

      final cs = diffFamilyState(before, after);

      expect(cs.persons.inserted, equals([child, _newPerson]));
    });

    test('AC#3 xóa người (khóa = id) → persons.deleted', () {
      final before = _base();
      final after = _withSnapshot(
        before,
        (s) => s.copyWith(persons: s.persons.where((p) => p.id != phongId).toList()),
      );

      final cs = diffFamilyState(before, after);

      expect(cs.persons.deleted, equals([phongId]));
      expect(cs.persons.updated, isEmpty);
      expect(cs.persons.inserted, isEmpty);
    });

    test('AC#3 xóa cha (lambda của repository): cha bị xóa, con được bỏ liên kết (updated), '
        'bảng con và nhắc của cha bị xóa theo khóa của từng bảng', () {
      final before = _base();

      final cs = diffFamilyState(before, _deletePerson(before, khangId));

      expect(cs.persons.deleted, equals([khangId]));
      expect(
        cs.persons.updated.map((p) => p.id).toList(),
        equals([minhId, hanhId, namId]),
        reason: 'thứ tự list sau',
      );
      for (final p in cs.persons.updated) {
        expect(p.fatherId, isNull, reason: 'father_id NULL khi cha bị xóa');
        expect(p.motherId, hoaId);
      }
      expect(cs.persons.inserted, isEmpty);
      expect(cs.marriages.deleted, equals([_khangMarriageId]));
      expect(cs.deathDates.deleted, equals([khangId]), reason: 'khóa death_date là personId');
      expect(cs.dateSources.deleted, isEmpty);
      expect(cs.recordings.deleted, equals([_sampleRecId]));
      expect(cs.reminders.deleted, equals([_gioKhangId]));
      expect(cs.household, isNull);
      expect(cs.familyRules, isNull);
      expect(cs.replacement, isNull);
    });

    test('AC#3 death_date: sửa → updated; thêm → inserted; xóa → deleted theo personId', () {
      final before = _base();
      final changedKhang = before.snapshot.deathDates
          .firstWhere((d) => d.personId == khangId)
          .copyWith(verified: false);
      const added = DeathDate(personId: minhId, estimatedYear: 2030);
      final after = _withSnapshot(
        before,
        (s) => s.copyWith(
          deathDates: [
            for (final d in s.deathDates)
              if (d.personId != locId) d.personId == khangId ? changedKhang : d,
            added,
          ],
        ),
      );

      final cs = diffFamilyState(before, after);

      expect(cs.deathDates.deleted, equals([locId]));
      expect(cs.deathDates.updated, equals([changedKhang]));
      expect(cs.deathDates.inserted, equals([added]));
    });

    test('AC#3 marriage, date_source, recording, custom_rule: thêm/sửa/xóa theo id', () {
      final before = _base();
      const marriage = Marriage(id: _newMarriageId, personAId: khangId, personBId: senId, orderIndex: 2);
      const source = DateSource(id: _newSourceId, personId: khangId, kind: DateSourceKind.oral);
      final rec = before.snapshot.recordings.single.copyWith(durationSeconds: 99);
      final newRec = rec.copyWith(id: _newRecId);
      const rule = CustomRule(
        id: _newRuleId,
        householdId: '08476c27-1a7f-43a9-beeb-40a98dba50f4',
        title: 't',
        body: 'b',
      );
      final oldRule = before.snapshot.customRules.single;
      final after = _withSnapshot(
        before,
        (s) => s.copyWith(
          marriages: [for (final m in s.marriages) if (m.id != _khangMarriageId) m, marriage],
          dateSources: [...s.dateSources.skip(1), source],
          recordings: [rec, newRec],
          customRules: [rule],
        ),
      );

      final cs = diffFamilyState(before, after);

      expect(cs.marriages.deleted, equals([_khangMarriageId]));
      expect(cs.marriages.inserted, equals([marriage]));
      expect(cs.dateSources.deleted, equals([before.snapshot.dateSources.first.id]));
      expect(cs.dateSources.inserted, equals([source]));
      expect(cs.recordings.updated, equals([rec]));
      expect(cs.recordings.inserted, equals([newRec]));
      expect(cs.customRules.deleted, equals([oldRule.id]));
      expect(cs.customRules.inserted, equals([rule]));
      expect(cs.replacement, isNull);
    });

    test('AC#3 household và family_rules đổi (cùng id) → trường tương ứng khác null; không đổi thì null', () {
      final before = _base();
      final household = before.snapshot.household.copyWith(name: 'Nhà đã đổi tên');
      final rules = before.snapshot.familyRules.copyWith(reminderHour: 9);

      final onlyHousehold = diffFamilyState(
        before,
        _withSnapshot(before, (s) => s.copyWith(household: household)),
      );
      final onlyRules = diffFamilyState(
        before,
        _withSnapshot(before, (s) => s.copyWith(familyRules: rules)),
      );

      expect(onlyHousehold.household, equals(household));
      expect(onlyHousehold.familyRules, isNull);
      expect(onlyHousehold.persons.isEmpty, isTrue);
      expect(onlyHousehold.replacement, isNull);
      expect(onlyRules.familyRules, equals(rules));
      expect(onlyRules.household, isNull);
      expect(onlyRules.replacement, isNull);
    });

    test('AC#3 nhắc: thêm cuối → inserted; đổi scheduled → updated; bỏ → deleted theo id', () {
      final before = _base();
      final toggled = _holiday.copyWith(scheduled: true);

      final cs = diffFamilyState(
        before,
        FamilyState(before.snapshot, [toggled, _holiday2]),
      );

      expect(cs.reminders.deleted, equals([_gioKhangId]));
      expect(cs.reminders.updated, equals([toggled]));
      expect(cs.reminders.inserted, equals([_holiday2]));
      expect(cs.persons.isEmpty, isTrue);
      expect(cs.replacement, isNull);
    });

    test('AC#3 hỗn hợp xóa + sửa + thêm trong một lần vẫn ở chế độ tăng dần', () {
      final before = _base();
      final edited = before.snapshot.personById(hoaId)!.copyWith(biography: 'Bà nội');
      final after = _withSnapshot(
        before,
        (s) => s.copyWith(
          persons: [
            for (final p in s.persons)
              if (p.id != maiId) p.id == hoaId ? edited : p,
            _newPerson,
          ],
        ),
      );

      final cs = diffFamilyState(before, after);

      expect(cs.replacement, isNull);
      expect(cs.persons.deleted, equals([maiId]));
      expect(cs.persons.updated, equals([edited]));
      expect(cs.persons.inserted, equals([_newPerson]));
    });

    test('AC#3 updated theo thứ tự list sau', () {
      final before = _base();
      final a = before.snapshot.personById(anId)!.copyWith(hometown: 'A');
      final k = before.snapshot.personById(khangId)!.copyWith(hometown: 'K');
      final after = _withSnapshot(
        before,
        (s) => s.copyWith(
          persons: [
            for (final p in s.persons)
              p.id == anId
                  ? a
                  : p.id == khangId
                  ? k
                  : p,
          ],
        ),
      );

      final cs = diffFamilyState(before, after);

      expect(cs.persons.updated, equals([k, a]), reason: 'Khang đứng trước An trong list');
    });
  });

  group('AC#3 thứ tự hàng không giữ được bằng diff tăng dần → replaceAll', () {
    void expectReplacement(FamilyState before, FamilyState after) {
      final cs = diffFamilyState(before, after);
      expect(cs.replacement, isNotNull);
      _expectSameState(cs.replacement!, after);
      expect(cs.isEmpty, isFalse);
      expect(cs.household, isNull);
      expect(cs.familyRules, isNull);
      expect(cs.persons.isEmpty, isTrue);
      expect(cs.marriages.isEmpty, isTrue);
      expect(cs.deathDates.isEmpty, isTrue);
      expect(cs.dateSources.isEmpty, isTrue);
      expect(cs.recordings.isEmpty, isTrue);
      expect(cs.customRules.isEmpty, isTrue);
      expect(cs.reminders.isEmpty, isTrue);
    }

    test('AC#3 đảo thứ tự người', () {
      final before = _base();
      expectReplacement(
        before,
        _withSnapshot(before, (s) => s.copyWith(persons: s.persons.reversed.toList())),
      );
    });

    test('AC#3 chèn người vào GIỮA list', () {
      final before = _base();
      expectReplacement(
        before,
        _withSnapshot(
          before,
          (s) => s.copyWith(persons: [s.persons.first, _newPerson, ...s.persons.skip(1)]),
        ),
      );
    });

    test('AC#3 đảo thứ tự hôn nhân', () {
      final before = _base();
      expectReplacement(
        before,
        _withSnapshot(before, (s) => s.copyWith(marriages: s.marriages.reversed.toList())),
      );
    });

    test('AC#3 đảo thứ tự nhắc', () {
      final before = FamilyState(sampleFamily(), [_gioKhang, _holiday]);
      expectReplacement(before, FamilyState(before.snapshot, [_holiday, _gioKhang]));
    });

    test('AC#3 đổi household.id (cả bộ quy ước theo) → replaceAll', () {
      final before = _base();
      const otherId = '99999999-aaaa-4aaa-8aaa-999999999999';
      expectReplacement(
        before,
        _withSnapshot(
          before,
          (s) => s.copyWith(
            household: s.household.copyWith(id: otherId),
            familyRules: s.familyRules.copyWith(householdId: otherId),
            customRules: [for (final c in s.customRules) c.copyWith(householdId: otherId)],
          ),
        ),
      );
    });

    test('AC#3 FamilyChangeSet.replaceAll(state) giữ nguyên state, không rỗng; ChangeSet mặc định thì rỗng', () {
      final state = _base();

      final cs = FamilyChangeSet.replaceAll(state);

      expect(cs.replacement, same(state));
      expect(cs.isEmpty, isFalse);
      expect(const FamilyChangeSet().replacement, isNull);
    });
  });

  group('AC#3 bất biến: áp ChangeSet lên trạng thái trước tái tạo đúng trạng thái sau', () {
    final scenarios = <String, FamilyState Function(FamilyState)>{
      'không đổi': (b) => b,
      'sửa quê Khang': (b) => _withSnapshot(
        b,
        (s) => s.copyWith(
          persons: [for (final p in s.persons) p.id == khangId ? p.copyWith(hometown: 'Huế') : p],
        ),
      ),
      'xóa Khang kiểu lambda store': (b) => _deletePerson(b, khangId),
      'xóa Minh rồi người cuối': (b) => _deletePerson(_deletePerson(b, minhId), phongId),
      'thêm người, hôn nhân (2 vợ), nguồn, ghi âm, nhắc': (b) => FamilyState(
        b.snapshot.copyWith(
          persons: [...b.snapshot.persons, _newPerson],
          marriages: [
            ...b.snapshot.marriages,
            const Marriage(id: _newMarriageId, personAId: khangId, personBId: newPersonId, orderIndex: 2),
          ],
          dateSources: [
            ...b.snapshot.dateSources,
            const DateSource(id: _newSourceId, personId: newPersonId, kind: DateSourceKind.document),
          ],
        ),
        [...b.reminders, _holiday2],
      ),
      'đổi tên nhà và quy ước': (b) => _withSnapshot(
        b,
        (s) => s.copyWith(
          household: s.household.copyWith(name: 'Nhà mới'),
          familyRules: s.familyRules.copyWith(tienThuongEnabled: false),
        ),
      ),
      'chỉ nhắc đổi': (b) => FamilyState(b.snapshot, [_holiday.copyWith(scheduled: true)]),
      'đảo người (replaceAll)': (b) =>
          _withSnapshot(b, (s) => s.copyWith(persons: s.persons.reversed.toList())),
      'xóa hết nhắc': (b) => FamilyState(b.snapshot, const []),
    };
    scenarios.forEach((name, build) {
      test('AC#3 $name', () {
        final before = _base();
        final after = build(before);

        final restored = _apply(before, diffFamilyState(before, after));

        _expectSameState(restored, after);
      });
    });

    test('AC#3 diff không sửa đầu vào', () {
      final before = _base();
      final after = _deletePerson(before, khangId);

      diffFamilyState(before, after);

      _expectSameState(before, _base());
      expect(after.snapshot.persons, hasLength(24));
    });
  });
}
