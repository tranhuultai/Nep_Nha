// Story 1.3 · CP2-B (RED) · AC#1 · Schema drift `family.db` (10 bảng, schemaVersion 1).
//
// Nguồn spec: PKG-D1-CP2-drift-plan.md §5.1 (bảng/cột/PK/FK + ON DELETE/CHECK/index, dòng 81–92),
// architecture.md §5, TV2-CP2-PREP.md §2-A, §3 (CP2-B), Q2 (reminder.person_id CASCADE). AC#1 nguyên văn:
// "Schema drift có đủ bảng ở architecture.md §5 (...); `schemaVersion = 1`; không có cột sức khỏe hay nguyên
// nhân mất."
//
// API mà tv2-data-backend PHẢI cung cấp:
//   lib/infrastructure/database/family_database.dart
//     class FamilyDatabase extends _$FamilyDatabase {   // @DriftDatabase(tables: [10 bảng])
//       FamilyDatabase(QueryExecutor executor);          // test: NativeDatabase.memory()
//       int get schemaVersion => 1;                      // beforeOpen: PRAGMA foreign_keys = ON
//     }
// (kế thừa GeneratedDatabase: test dùng `customSelect`, `customStatement`, `close`, `schemaVersion`.)
// Tên bảng/cột SQL là snake_case số ít đúng §5.1 (đặt qua tên lớp Table/getter hoặc `@override tableName`).
//
// Test chạy trên DB in-memory thật (sqlite_master, PRAGMA), không mock. Phần kiểm CHECK/FK dùng SQL thô để
// không phụ thuộc DAO/repository (CP2-C).
//
// RED hợp lệ: `family_database.dart` chưa tồn tại => tệp không biên dịch được cho tới khi data-backend viết xong.
import 'dart:io';

import 'package:drift/drift.dart' show DriftWrappedException;
import 'package:drift/native.dart' show NativeDatabase, SqliteException;
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/infrastructure/database/family_database.dart';

/// Cột kỳ vọng: kiểu SQLite, NOT NULL, thuộc khóa chính (PKG-D1-CP2 §5.1).
typedef _Col = ({String type, bool notNull, bool pk});

_Col _text({bool pk = false}) => (type: 'TEXT', notNull: true, pk: pk);
_Col _textN() => (type: 'TEXT', notNull: false, pk: false);
_Col _int() => (type: 'INTEGER', notNull: true, pk: false);
_Col _intN() => (type: 'INTEGER', notNull: false, pk: false);

/// §5.1 — cột từng bảng. `bool` lưu INTEGER NN; enum/ngày/UTC/JSON lưu TEXT.
final Map<String, Map<String, _Col>> _expectedColumns = {
  'household': {
    'id': _text(pk: true),
    'name': _text(),
    'region_default': _text(),
    'created_at': _text(),
  },
  'person': {
    'id': _text(pk: true),
    'full_name': _text(),
    'is_unknown_name': _int(),
    'gender': _text(),
    'father_id': _textN(),
    'mother_id': _textN(),
    'birth_order': _intN(),
    'birth_year': _intN(),
    'hometown': _textN(),
    'burial_place': _textN(),
    'biography': _textN(),
    'photo_path': _textN(),
    'is_living': _int(),
    'is_self': _int(),
    'needs_info': _int(),
  },
  'marriage': {
    'id': _text(pk: true),
    'person_a_id': _text(),
    'person_b_id': _text(),
    'order_index': _int(),
  },
  'death_date': {
    'person_id': _text(pk: true),
    'solar_date': _textN(),
    'lunar_year': _intN(),
    'lunar_month': _intN(),
    'lunar_day': _intN(),
    'lunar_leap': _intN(),
    'estimated_year': _intN(),
    'region': _textN(),
    'calendar_tz': _textN(),
    'status': _text(),
    'verified': _int(),
    'confirmed_by': _textN(),
    'confirmed_at': _textN(),
  },
  'date_source': {
    'id': _text(pk: true),
    'person_id': _text(),
    'kind': _text(),
    'note': _textN(),
  },
  'recording': {
    'id': _text(pk: true),
    'teller_id': _text(),
    'subject_id': _text(),
    'prompt_id': _textN(),
    'file_path': _text(),
    'consent_recorded': _int(),
    'duration_s': _int(),
    'created_at': _text(),
  },
  'family_rules': {
    'household_id': _text(pk: true),
    'tien_thuong_enabled': _int(),
    'day30_rule': _textN(),
    'leap_month_rule': _textN(),
    'reminder_hour': _int(),
    'holidays_enabled': _text(),
  },
  'custom_rule': {
    'id': _text(pk: true),
    'household_id': _text(),
    'title': _text(),
    'body': _text(),
  },
  'reminder': {
    'id': _text(pk: true),
    'kind': _text(),
    'person_id': _textN(),
    'solar_date': _text(),
    'offset_days': _int(),
    'scheduled': _int(),
  },
  // §5.1: `meta` không khai báo PK (rowid), đúng 1 dòng do store đảm bảo.
  'meta': {
    'schema_version': _int(),
    'last_backup_at': _textN(),
  },
};

/// §5.1 — FK: (bảng, cột) -> (bảng đích, ON DELETE). Q2: reminder.person_id CASCADE.
final Map<String, Map<String, ({String table, String onDelete})>> _expectedForeignKeys = {
  'household': {},
  'person': {
    'father_id': (table: 'person', onDelete: 'SET NULL'),
    'mother_id': (table: 'person', onDelete: 'SET NULL'),
  },
  'marriage': {
    'person_a_id': (table: 'person', onDelete: 'CASCADE'),
    'person_b_id': (table: 'person', onDelete: 'CASCADE'),
  },
  'death_date': {'person_id': (table: 'person', onDelete: 'CASCADE')},
  'date_source': {'person_id': (table: 'person', onDelete: 'CASCADE')},
  'recording': {
    'teller_id': (table: 'person', onDelete: 'CASCADE'),
    'subject_id': (table: 'person', onDelete: 'CASCADE'),
  },
  'family_rules': {'household_id': (table: 'household', onDelete: 'CASCADE')},
  'custom_rule': {'household_id': (table: 'household', onDelete: 'CASCADE')},
  'reminder': {'person_id': (table: 'person', onDelete: 'CASCADE')},
  'meta': {},
};

/// §5.1 — cột phải đứng đầu ít nhất một index của bảng (cột khóa ngoại + `reminder.solar_date`).
const Map<String, List<String>> _expectedIndexedColumns = {
  'person': ['father_id', 'mother_id'],
  'marriage': ['person_a_id', 'person_b_id'],
  'date_source': ['person_id'],
  'recording': ['teller_id', 'subject_id'],
  'reminder': ['person_id', 'solar_date'],
};

/// AC#1: không cột sức khỏe hay nguyên nhân mất (NFR-011).
final RegExp _forbiddenColumn = RegExp('suc_khoe|benh|health|cause|nguyen_nhan', caseSensitive: false);

const String _ts = '2026-12-05T00:00:00.000Z';

void main() {
  late FamilyDatabase db;

  setUp(() {
    db = FamilyDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  Future<List<Map<String, Object?>>> rows(String sql) async {
    final result = await db.customSelect(sql).get();
    return [for (final r in result) r.data];
  }

  Future<int> count(String table, [String where = '1=1']) async {
    final r = await rows('SELECT COUNT(*) AS c FROM $table WHERE $where');
    return r.single['c']! as int;
  }

  Future<void> exec(String sql, [List<Object?> args = const []]) => db.customStatement(sql, args);

  Future<void> person(String id, {String? fatherId, String? motherId, String? photoPath}) => exec(
        'INSERT INTO person (id, full_name, is_unknown_name, gender, father_id, mother_id, photo_path, '
        'is_living, is_self, needs_info) VALUES (?, ?, 0, ?, ?, ?, ?, 1, 0, 0)',
        [id, 'Người $id', 'unknown', fatherId, motherId, photoPath],
      );

  Future<void> household(String id) => exec(
        'INSERT INTO household (id, name, region_default, created_at) VALUES (?, ?, ?, ?)',
        [id, 'Nhà $id', 'north', _ts],
      );

  Future<void> familyRules(String householdId, {int reminderHour = 7}) => exec(
        'INSERT INTO family_rules (household_id, tien_thuong_enabled, reminder_hour, holidays_enabled) '
        'VALUES (?, 0, ?, ?)',
        [householdId, reminderHour, '[]'],
      );

  Future<void> recording(String id, String teller, String subject, String filePath) => exec(
        'INSERT INTO recording (id, teller_id, subject_id, file_path, consent_recorded, duration_s, created_at) '
        'VALUES (?, ?, ?, ?, 1, 30, ?)',
        [id, teller, subject, filePath, _ts],
      );

  Future<void> deathDate(
    String personId, {
    int? lunarYear,
    int? lunarMonth,
    int? lunarDay,
    int? lunarLeap,
  }) => exec(
        'INSERT INTO death_date (person_id, lunar_year, lunar_month, lunar_day, lunar_leap, status, verified) '
        "VALUES (?, ?, ?, ?, ?, 'none', 0)",
        [personId, lunarYear, lunarMonth, lunarDay, lunarLeap],
      );

  Future<void> reminder(String id, {String? personId, String kind = 'gio'}) => exec(
        'INSERT INTO reminder (id, kind, person_id, solar_date, offset_days, scheduled) '
        "VALUES (?, ?, ?, '2027-01-01', -1, 0)",
        [id, kind, personId],
      );

  /// Khẳng định [body] ném lỗi SQLite chứa [fragment] (DriftWrappedException được bóc lấy `cause`).
  Future<void> expectSqliteFailure(Future<void> Function() body, String fragment) async {
    Object? caught;
    try {
      await body();
    } catch (e) {
      caught = e is DriftWrappedException ? e.cause : e;
    }
    expect(caught, isA<SqliteException>(), reason: 'mong đợi SqliteException chứa "$fragment"');
    expect((caught! as SqliteException).message, contains(fragment));
  }

  group('AC#1 bảng và phiên bản', () {
    test('AC#1 sqlite_master có đúng 10 bảng của architecture §5', () async {
      final r = await rows(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'",
      );

      expect(
        {for (final row in r) row['name']! as String},
        {
          'household',
          'person',
          'marriage',
          'death_date',
          'date_source',
          'recording',
          'family_rules',
          'custom_rule',
          'reminder',
          'meta',
        },
      );
      expect(r, hasLength(10));
    });

    test('AC#1 schemaVersion = 1 và PRAGMA user_version = 1', () async {
      expect(db.schemaVersion, 1);

      final r = await rows('PRAGMA user_version');

      expect(r.single['user_version'], 1);
    });

    test('AC#1 PRAGMA foreign_keys = 1 (bật ngay khi mở, ADR-003)', () async {
      final r = await rows('PRAGMA foreign_keys');

      expect(r.single['foreign_keys'], 1);
    });

    test('AC#1 không INSERT OR REPLACE / insertOrReplace trong lib/infrastructure/database (REPLACE đổi rowid + kích hoạt CASCADE)',
        () {
      final dir = Directory('lib/infrastructure/database');
      expect(dir.existsSync(), isTrue, reason: 'cwd phải là Code/app (${Directory.current.path})');
      final sources = [
        for (final e in dir.listSync(recursive: true, followLinks: false))
          if (e is File && e.path.endsWith('.dart') && !e.path.endsWith('.g.dart')) e,
      ];
      expect(
        sources.map((f) => f.path.replaceAll(r'\', '/')).any((p) => p.endsWith('family_database.dart')),
        isTrue,
        reason: 'chống pass rỗng: phải quét được family_database.dart',
      );
      final forbidden = RegExp(r'INSERT\s+OR\s+REPLACE|REPLACE\s+INTO|insertOrReplace', caseSensitive: false);

      final hits = <String>[];
      for (final f in sources) {
        final lines = f.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (forbidden.hasMatch(lines[i])) hits.add('${f.path}:${i + 1}: ${lines[i].trim()}');
        }
      }

      expect(hits, isEmpty, reason: hits.join('\n'));
    });
  });

  group('AC#1 cột từng bảng (PRAGMA table_info) khớp §5.1', () {
    for (final entry in _expectedColumns.entries) {
      final table = entry.key;
      test('AC#1 bảng $table có đúng tập cột, kiểu, NOT NULL, PK', () async {
        final info = await rows('PRAGMA table_info($table)');

        final actual = <String, _Col>{
          for (final c in info)
            c['name']! as String: (
              type: (c['type']! as String).toUpperCase(),
              notNull: (c['notnull']! as int) == 1,
              pk: (c['pk']! as int) > 0,
            ),
        };

        expect(actual.keys.toSet(), entry.value.keys.toSet(), reason: 'tập cột của $table');
        for (final col in entry.value.entries) {
          expect(actual[col.key], col.value, reason: '$table.${col.key}');
        }
      });
    }

    test('AC#1 không cột nào khớp suc_khoe|benh|health|cause|nguyen_nhan (NFR-011)', () async {
      final offending = <String>[];
      for (final table in _expectedColumns.keys) {
        final info = await rows('PRAGMA table_info($table)');
        for (final c in info) {
          final name = c['name']! as String;
          if (_forbiddenColumn.hasMatch(name)) offending.add('$table.$name');
        }
      }

      expect(offending, isEmpty);
    });

    test('AC#1 (đối chứng) regex cấm thật sự bắt cột sức khỏe/nguyên nhân mất', () {
      for (final bad in ['suc_khoe', 'benh_ly', 'health_note', 'cause_of_death', 'nguyen_nhan_mat', 'Health']) {
        expect(_forbiddenColumn.hasMatch(bad), isTrue, reason: bad);
      }
      for (final ok in ['full_name', 'burial_place', 'biography', 'confirmed_by']) {
        expect(_forbiddenColumn.hasMatch(ok), isFalse, reason: ok);
      }
    });
  });

  group('AC#1 khóa ngoại và ON DELETE (PRAGMA foreign_key_list)', () {
    for (final entry in _expectedForeignKeys.entries) {
      final table = entry.key;
      test('AC#1 bảng $table có đúng FK + ON DELETE theo §5.1/Q2', () async {
        final list = await rows('PRAGMA foreign_key_list($table)');

        final actual = <String, ({String table, String onDelete})>{
          for (final fk in list)
            fk['from']! as String: (
              table: fk['table']! as String,
              onDelete: (fk['on_delete']! as String).toUpperCase(),
            ),
        };

        expect(actual, entry.value, reason: 'FK của $table');
      });
    }

    test('AC#1 FK đích đúng cột khóa chính `id` của bảng cha', () async {
      for (final table in _expectedForeignKeys.keys) {
        final list = await rows('PRAGMA foreign_key_list($table)');
        for (final fk in list) {
          expect(fk['to'], 'id', reason: '$table.${fk['from']} -> ${fk['table']}');
        }
      }
    });
  });

  group('AC#1 index (§5.1)', () {
    for (final entry in _expectedIndexedColumns.entries) {
      test('AC#1 bảng ${entry.key} có index dẫn đầu bởi ${entry.value.join(', ')}', () async {
        final indexes = await rows('PRAGMA index_list(${entry.key})');
        final leading = <String>{};
        for (final idx in indexes) {
          final cols = await rows("PRAGMA index_info('${idx['name']}')");
          final first = cols.firstWhere((c) => c['seqno'] == 0, orElse: () => const {});
          if (first.isNotEmpty) leading.add(first['name']! as String);
        }

        for (final column in entry.value) {
          expect(leading, contains(column), reason: '${entry.key}.$column cần index (có: $leading)');
        }
      });
    }
  });

  group('AC#1 CHECK constraint (hành vi thật, SQL thô)', () {
    test('AC#1 person.photo_path: NULL và media/... hợp lệ', () async {
      await person('p1');
      await person('p2', photoPath: 'media/anh/p2.jpg');

      expect(await count('person'), 2);
    });

    test('AC#1 person.photo_path không bắt đầu bằng media/ bị CHECK từ chối', () async {
      for (final bad in ['/data/user/0/anh.jpg', r'C:\Users\anh.jpg', '../media/x.jpg', 'anh.jpg', 'file:///media/x', '']) {
        await expectSqliteFailure(() => person('bad', photoPath: bad), 'CHECK');
      }
      expect(await count('person'), 0);
    });

    test('AC#1 recording.file_path: media/... hợp lệ', () async {
      await person('a');
      await person('b');

      await recording('r1', 'a', 'b', 'media/ghi-am/r1.m4a');

      expect(await count('recording'), 1);
    });

    test('AC#1 recording.file_path không bắt đầu bằng media/ bị CHECK từ chối', () async {
      await person('a');
      await person('b');
      for (final bad in ['/storage/emulated/0/r.m4a', r'D:\r.m4a', '../r.m4a', 'r.m4a', '']) {
        await expectSqliteFailure(() => recording('r', 'a', 'b', bad), 'CHECK');
      }
      expect(await count('recording'), 0);
    });

    test('AC#1 death_date: 4 cột lunar cùng NULL hoặc cùng có', () async {
      await person('none');
      await person('all');
      await deathDate('none');
      await deathDate('all', lunarYear: 2026, lunarMonth: 7, lunarDay: 15, lunarLeap: 0);

      expect(await count('death_date'), 2);
    });

    test('AC#1 death_date: lunar có một phần (3/4, 1/4) bị CHECK từ chối', () async {
      await person('x');
      final partial = <Map<String, int?>>[
        {'y': 2026},
        {'m': 7},
        {'d': 15},
        {'l': 0},
        {'y': 2026, 'm': 7, 'd': 15}, // thiếu lunar_leap
        {'m': 7, 'd': 15, 'l': 0}, // thiếu lunar_year
      ];
      for (final p in partial) {
        await expectSqliteFailure(
          () => deathDate('x', lunarYear: p['y'], lunarMonth: p['m'], lunarDay: p['d'], lunarLeap: p['l']),
          'CHECK',
        );
      }
      expect(await count('death_date'), 0);
    });

    test('AC#1 family_rules.reminder_hour: 0 và 23 hợp lệ', () async {
      await household('h0');
      await household('h23');

      await familyRules('h0', reminderHour: 0);
      await familyRules('h23', reminderHour: 23);

      expect(await count('family_rules'), 2);
    });

    test('AC#1 family_rules.reminder_hour ngoài 0–23 bị CHECK từ chối', () async {
      await household('h');
      for (final bad in [-1, 24, 99]) {
        await expectSqliteFailure(() => familyRules('h', reminderHour: bad), 'CHECK');
      }
      expect(await count('family_rules'), 0);
    });
  });

  group('AC#1 FK hoạt động thật (foreign_keys bật)', () {
    test('AC#1 chèn tham chiếu tới person không tồn tại bị từ chối (marriage, date_source, reminder)', () async {
      await person('real');

      await expectSqliteFailure(
        () => exec(
          'INSERT INTO marriage (id, person_a_id, person_b_id, order_index) VALUES (?, ?, ?, 0)',
          ['m1', 'real', 'ghost'],
        ),
        'FOREIGN KEY',
      );
      await expectSqliteFailure(
        () => exec(
          "INSERT INTO date_source (id, person_id, kind) VALUES ('s1', 'ghost', 'oral')",
        ),
        'FOREIGN KEY',
      );
      await expectSqliteFailure(() => reminder('rm1', personId: 'ghost'), 'FOREIGN KEY');
    });

    test('AC#1 xóa cha/mẹ -> father_id/mother_id của con về NULL, con còn nguyên (SET NULL)', () async {
      await person('cha');
      await person('me');
      await person('con', fatherId: 'cha', motherId: 'me');

      await exec("DELETE FROM person WHERE id = 'cha'");

      var r = await rows("SELECT father_id, mother_id FROM person WHERE id = 'con'");
      expect(r.single['father_id'], isNull);
      expect(r.single['mother_id'], 'me');

      await exec("DELETE FROM person WHERE id = 'me'");

      r = await rows("SELECT father_id, mother_id FROM person WHERE id = 'con'");
      expect(r.single['father_id'], isNull);
      expect(r.single['mother_id'], isNull);
      expect(await count('person'), 1);
    });

    test('AC#1 xóa person cascade marriage, death_date, date_source, recording, reminder (Q2); giữ dữ liệu người khác', () async {
      await person('x');
      await person('y');
      await person('z');
      await exec(
        'INSERT INTO marriage (id, person_a_id, person_b_id, order_index) VALUES '
        "('m1', 'x', 'y', 0), ('m2', 'z', 'x', 1), ('m3', 'y', 'z', 0)",
      );
      await deathDate('x');
      await deathDate('y');
      await exec("INSERT INTO date_source (id, person_id, kind) VALUES ('s1', 'x', 'oral'), ('s2', 'y', 'oral')");
      await recording('r1', 'x', 'y', 'media/r1.m4a'); // x là người kể
      await recording('r2', 'y', 'x', 'media/r2.m4a'); // x là đối tượng
      await recording('r3', 'y', 'z', 'media/r3.m4a');
      await reminder('gio-x', personId: 'x');
      await reminder('gio-y', personId: 'y');
      await reminder('le', kind: 'holiday'); // person_id NULL

      await exec("DELETE FROM person WHERE id = 'x'");

      expect(await count('marriage'), 1, reason: 'chỉ còn m3 (y-z)');
      expect(await count('marriage', "id = 'm3'"), 1);
      expect(await count('death_date'), 1);
      expect(await count('death_date', "person_id = 'y'"), 1);
      expect(await count('date_source'), 1);
      expect(await count('date_source', "id = 's2'"), 1);
      expect(await count('recording'), 1, reason: 'chỉ còn r3');
      expect(await count('recording', "id = 'r3'"), 1);
      expect(await count('reminder'), 2, reason: 'gio-x mất; gio-y và nhắc lễ (person_id NULL) còn');
      expect(await count('reminder', "id = 'gio-x'"), 0);
      expect(await count('person'), 2);
    });

    test('AC#1 xóa household cascade family_rules và custom_rule', () async {
      await household('h1');
      await household('h2');
      await familyRules('h1');
      await familyRules('h2');
      await exec(
        "INSERT INTO custom_rule (id, household_id, title, body) VALUES ('c1', 'h1', 't', 'b'), ('c2', 'h2', 't', 'b')",
      );

      await exec("DELETE FROM household WHERE id = 'h1'");

      expect(await count('family_rules'), 1);
      expect(await count('family_rules', "household_id = 'h2'"), 1);
      expect(await count('custom_rule'), 1);
      expect(await count('custom_rule', "id = 'c2'"), 1);
    });
  });
}
