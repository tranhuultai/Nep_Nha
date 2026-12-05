// Story 1.3 · CP2-D (RED) · AC#5 (khung migration v1→v2) · family.db: onCreate, onUpgrade, chặn hạ cấp.
//
// Nguồn: TV2-CP2-PREP.md §3 (CP2-D), PKG-D1-CP2-drift-plan.md (Q5 a: test-only; hạ cấp → lỗi), ADR-003.
//
// API mà tv2-data-backend PHẢI cung cấp (QA chốt chữ ký):
//
//   lib/infrastructure/database/migrations/family_migrations.dart   (import drift, nepnha_core nếu cần)
//     /// Bước nâng cấp bổ sung do lớp con/test cung cấp (ở v1 production: không dùng).
//     typedef FamilyUpgradeStep = Future<void> Function(Migrator m, int from, int to);
//
//     /// Ném khi file CSDL do bản app mới hơn tạo (user_version `from` > schemaVersion `to` của app).
//     final class FamilySchemaTooNew implements Exception {
//       const FamilySchemaTooNew({required this.from, required this.to});
//       final int from; final int to;
//     }
//
//     /// [db].schemaVersion là phiên bản đích.
//     ///  - onCreate: `m.createAll()` rồi chèn ĐÚNG MỘT hàng `meta(schema_version = db.schemaVersion)`.
//     ///  - onUpgrade(from, to): `from > to` → ném `FamilySchemaTooNew(from: from, to: to)` TRƯỚC mọi việc khác
//     ///    (drift gọi onUpgrade cả khi hạ cấp — đã kiểm chứng ở drift 2.35.4: exception gốc được giữ nguyên,
//     ///    user_version không đổi). Ngược lại chạy các bậc `if (from < 2) …` (rỗng ở v1), rồi [onUpgradeStep]
//     ///    nếu có, rồi `UPDATE meta SET schema_version = to`. Bước nào ném → ném lại (user_version không đổi).
//     ///  - beforeOpen: `PRAGMA foreign_keys = ON` (chạy SAU onCreate/onUpgrade, mỗi lần mở).
//     MigrationStrategy buildFamilyMigration(GeneratedDatabase db, {FamilyUpgradeStep? onUpgradeStep});
//
//   lib/infrastructure/database/family_database.dart
//     `FamilyDatabase.migration` => buildFamilyMigration(this)  (schemaVersion vẫn 1; lớp con test ghi đè
//     `schemaVersion` và `migration` để mô phỏng v2/v5).
//
//   Ở ranh giới lớp: `PersistentFamilyStore.open(dao)` trên file quá mới → `Err(Unknown(FamilySchemaTooNew))`,
//   không ném, không đổi dữ liệu. (PKG-D1-CP2 §Lỗi nhắc `SchemaTooNew`; store.open hiện luôn bọc Unknown nên
//   test chốt Unknown + cause; việc map sang SchemaTooNew là việc của bootstrap CP2-E, ngoài test này.)
//
// RED hợp lệ: `migrations/family_migrations.dart` chưa tồn tại → lỗi biên dịch uri_does_not_exist.
import 'dart:io';

import 'package:drift/drift.dart' show GeneratedDatabase, MigrationStrategy;
import 'package:drift/native.dart' show NativeDatabase;
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/data/models/family_change_set.dart';
import 'package:nepnha/data/models/family_state.dart';
import 'package:nepnha/data/stores/persistent_family_store.dart';
import 'package:nepnha/domain/entities/stored_reminder.dart';
import 'package:nepnha/infrastructure/database/family_dao.dart';
import 'package:nepnha/infrastructure/database/family_database.dart';
import 'package:nepnha/infrastructure/database/migrations/family_migrations.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import '../../data/data_test_helpers.dart';

const _holidayId = '1a2b3c4d-0003-4000-8000-000000000003';

final _reminder = StoredReminder(
  id: _holidayId,
  kind: ReminderKind.holiday,
  solarDate: SolarDate(2027, 2, 6),
  offsetDays: -1,
  scheduled: false,
);

const _expectedTables = {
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
};

/// Lớp con test: mô phỏng phiên bản schema khác bằng cùng cơ chế migration của production.
final class _VersionedDb extends FamilyDatabase {
  _VersionedDb(super.executor, this._version, {this.step});

  final int _version;

  /// Việc làm thêm trong bước nâng cấp (sau khi đã ghi lại lượt gọi).
  final Future<void> Function(_VersionedDb db)? step;

  /// Mọi lượt hook `onUpgradeStep` được gọi: (from, to).
  final List<(int, int)> stepCalls = [];

  @override
  int get schemaVersion => _version;

  @override
  MigrationStrategy get migration => buildFamilyMigration(
    this,
    onUpgradeStep: (m, from, to) async {
      stepCalls.add((from, to));
      await step?.call(this);
    },
  );
}

Future<int> _userVersion(GeneratedDatabase db) async =>
    (await db.customSelect('PRAGMA user_version').getSingle()).read<int>('user_version');

Future<int> _foreignKeys(GeneratedDatabase db) async =>
    (await db.customSelect('PRAGMA foreign_keys').getSingle()).read<int>('foreign_keys');

Future<List<int>> _metaVersions(GeneratedDatabase db) async => [
  for (final r in await db.customSelect('SELECT schema_version FROM meta').get()) r.read<int>('schema_version'),
];

Future<Set<String>> _tables(GeneratedDatabase db) async => {
  for (final r in await db
      .customSelect("SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'")
      .get())
    r.read<String>('name'),
};

Matcher _isErrTooNew({required int from, required int to}) => isA<Err<Object?>>().having(
  (e) => e.failure,
  'failure',
  isA<Unknown>().having(
    (u) => u.cause,
    'cause',
    isA<FamilySchemaTooNew>().having((c) => c.from, 'from', from).having((c) => c.to, 'to', to),
  ),
);

void main() {
  late Directory dir;
  late File file;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('Nếp Nhà migration ');
    file = File('${dir.path}${Platform.pathSeparator}$familyDatabaseFileName');
  });
  tearDown(() async {
    try {
      await dir.delete(recursive: true);
    } on FileSystemException {
      // Windows có thể còn giữ tệp một lúc; thư mục tạm sẽ được dọn sau.
    }
  });

  /// Tạo tệp family.db v1 THẬT (lớp production) có sampleFamily() + một nhắc, rồi đóng.
  Future<void> seedV1File() async {
    final dao = FamilyDao(FamilyDatabase(NativeDatabase(file)));
    await dao.apply(FamilyChangeSet.replaceAll(FamilyState(sampleFamily(), [_reminder])));
    await dao.close();
  }

  /// Tạo tệp có schema/user_version [version] (lớp con test) có sampleFamily(), rồi đóng.
  Future<void> seedVersionedFile(int version) async {
    final dao = FamilyDao(_VersionedDb(NativeDatabase(file), version));
    await dao.apply(FamilyChangeSet.replaceAll(FamilyState(sampleFamily(), const [])));
    await dao.close();
  }

  group('AC#5 onCreate', () {
    test('AC#5 DB mới (in-memory): đủ 10 bảng, user_version = 1, đúng một hàng meta(schema_version=1), '
        'foreign_keys bật', () async {
      final db = FamilyDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      expect(await _tables(db), equals(_expectedTables));
      expect(await _userVersion(db), 1);
      expect(await _metaVersions(db), equals([1]));
      expect(await _foreignKeys(db), 1);
      expect(
        (await db.customSelect('SELECT last_backup_at FROM meta').getSingle()).data['last_backup_at'],
        isNull,
      );
    });

    test('AC#5 onCreate ghi meta = schemaVersion của lớp (DB mới tạo ngay ở v2 → meta 2, hook nâng cấp không chạy)',
        () async {
      final db = _VersionedDb(NativeDatabase.memory(), 2);
      addTearDown(db.close);

      expect(await _tables(db), equals(_expectedTables));
      expect(await _userVersion(db), 2);
      expect(await _metaVersions(db), equals([2]));
      expect(db.stepCalls, isEmpty);
    });

    test('AC#5 tạo tệp rồi mở lại cùng phiên bản: onCreate không chạy lại (vẫn một hàng meta, dữ liệu còn)',
        () async {
      await seedV1File();

      final db = FamilyDatabase(NativeDatabase(file));
      addTearDown(db.close);

      expect(await _metaVersions(db), equals([1]));
      expect(await _userVersion(db), 1);
      expect(await _foreignKeys(db), 1);
      final store = okValue(await PersistentFamilyStore.open(FamilyDao(db)));
      expect(store.snapshot, equals(sampleFamily()));
    });
  });

  group('AC#5 onUpgrade (khung v1→v2)', () {
    test('AC#5 tệp v1 có dữ liệu → mở bằng lớp v2: hook đúng một lần với (from 1, to 2), dữ liệu còn nguyên '
        '(25 người + nhắc), meta = 2, user_version = 2', () async {
      await seedV1File();

      final db = _VersionedDb(
        NativeDatabase(file),
        2,
        step: (d) => d.customStatement('CREATE TABLE migration_probe (id INTEGER PRIMARY KEY)'),
      );
      final dao = FamilyDao(db);
      final store = okValue(await PersistentFamilyStore.open(dao));
      addTearDown(store.dispose);

      expect(db.stepCalls, equals([(1, 2)]));
      expect(store.snapshot, equals(sampleFamily()));
      expect(store.snapshot.persons, hasLength(25));
      expect(store.reminders, equals([_reminder]));
      expect(await _userVersion(db), 2);
      expect(await _metaVersions(db), equals([2]));
      expect(await _tables(db), equals({..._expectedTables, 'migration_probe'}));
    });

    test('AC#5 sau nâng cấp PRAGMA foreign_keys vẫn bật và khóa ngoại thật sự được ép', () async {
      await seedV1File();
      final db = _VersionedDb(NativeDatabase(file), 2);
      addTearDown(db.close);

      expect(await _foreignKeys(db), 1);
      await expectLater(
        db.customStatement(
          "INSERT INTO marriage (id, person_a_id, person_b_id, order_index) "
          "VALUES ('1a2b3c4d-0999-4000-8000-000000000999', '$missingId', '$khangId', 1)",
        ),
        throwsA(anything),
        reason: 'khóa ngoại phải được ép sau migrate',
      );
    });

    test('AC#5 mở lại tệp đã lên v2: hook KHÔNG chạy lại; meta vẫn 2; dữ liệu còn', () async {
      await seedV1File();
      final first = _VersionedDb(NativeDatabase(file), 2);
      expect(await _metaVersions(first), equals([2]));
      expect(first.stepCalls, equals([(1, 2)]));
      await first.close();

      final second = _VersionedDb(NativeDatabase(file), 2);
      final store = okValue(await PersistentFamilyStore.open(FamilyDao(second)));
      addTearDown(store.dispose);

      expect(second.stepCalls, isEmpty);
      expect(await _metaVersions(second), equals([2]));
      expect(store.snapshot, equals(sampleFamily()));
    });

    test('AC#5 nâng cấp nhảy bậc v1→v3: hook một lần với (1, 3); meta = 3', () async {
      await seedV1File();

      final db = _VersionedDb(NativeDatabase(file), 3);
      addTearDown(db.close);

      expect(await _userVersion(db), 3);
      expect(db.stepCalls, equals([(1, 3)]));
      expect(await _metaVersions(db), equals([3]));
    });

    test('AC#5 bước nâng cấp ném: mở thất bại (Err, không ném), user_version vẫn 1, mở lại bằng v1 còn '
        'đủ dữ liệu', () async {
      await seedV1File();

      final failing = _VersionedDb(NativeDatabase(file), 2, step: (_) => throw StateError('bước v2 hỏng'));
      final failingDao = FamilyDao(failing);
      final result = await PersistentFamilyStore.open(failingDao);
      await failingDao.close();

      expect(result, isErrUnknown());
      expect(failing.stepCalls, equals([(1, 2)]));

      final v1 = FamilyDatabase(NativeDatabase(file));
      final store = okValue(await PersistentFamilyStore.open(FamilyDao(v1)));
      addTearDown(store.dispose);
      expect(await _userVersion(v1), 1);
      expect(await _metaVersions(v1), equals([1]), reason: 'meta chỉ cập nhật SAU khi mọi bước thành công');
      expect(store.snapshot, equals(sampleFamily()));
      expect(store.reminders, equals([_reminder]));
    });
  });

  group('AC#5 chặn hạ cấp (file do bản app mới hơn tạo)', () {
    test('AC#5 file user_version 5 mở bằng app schema 1 → store.open = Err(Unknown(FamilySchemaTooNew 5→1)), '
        'không ném', () async {
      await seedVersionedFile(5);
      final dao = FamilyDao(FamilyDatabase(NativeDatabase(file)));

      final result = await PersistentFamilyStore.open(dao);
      await dao.close();

      expect(result, _isErrTooNew(from: 5, to: 1));
    });

    test('AC#5 hạ cấp bị chặn TRƯỚC bước nâng cấp: hook không được gọi', () async {
      await seedVersionedFile(5);
      final db = _VersionedDb(NativeDatabase(file), 2);
      final dao = FamilyDao(db);

      final result = await PersistentFamilyStore.open(dao);
      await dao.close();

      expect(result, _isErrTooNew(from: 5, to: 2));
      expect(db.stepCalls, isEmpty);
    });

    test('AC#5 sau khi bị chặn dữ liệu nguyên vẹn: user_version vẫn 5, meta vẫn 5, mọi bảng còn, '
        'snapshot = sampleFamily()', () async {
      await seedVersionedFile(5);
      final blocked = FamilyDao(FamilyDatabase(NativeDatabase(file)));
      expect(await PersistentFamilyStore.open(blocked), _isErrTooNew(from: 5, to: 1));
      await blocked.close();

      final v5 = _VersionedDb(NativeDatabase(file), 5);
      final store = okValue(await PersistentFamilyStore.open(FamilyDao(v5)));
      addTearDown(store.dispose);

      expect(await _userVersion(v5), 5);
      expect(await _metaVersions(v5), equals([5]));
      expect(await _tables(v5), equals(_expectedTables));
      expect(store.snapshot, equals(sampleFamily()));
      expect(v5.stepCalls, isEmpty);
    });

    test('AC#5 mở bị chặn nhiều lần liên tiếp vẫn Err ổn định và không làm hỏng tệp', () async {
      await seedVersionedFile(5);

      for (var i = 0; i < 3; i++) {
        final dao = FamilyDao(FamilyDatabase(NativeDatabase(file)));
        expect(await PersistentFamilyStore.open(dao), _isErrTooNew(from: 5, to: 1), reason: 'lần ${i + 1}');
        await dao.close();
      }

      final v5 = _VersionedDb(NativeDatabase(file), 5);
      final store = okValue(await PersistentFamilyStore.open(FamilyDao(v5)));
      addTearDown(store.dispose);
      expect(store.snapshot, equals(sampleFamily()));
    });
  });
}
