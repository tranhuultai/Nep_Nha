// Story 1.3 · CP2-E (RED) · AC#2 AC#4 AC#5 · bootstrap composition root: family.db + media trên đĩa → overrides.
//
// Nguồn: TV2-CP2-PREP.md §2-A (M-3 mặc định release, M-4 Q7 A), §3 CP2-E; PKG-D1-CP2-drift-plan.md (Q4, Q7, Q8');
// CLEAN-ARCHITECTURE-MVVM-PLAN.md §3.1, §4 (ma trận DI ⁴⁵), team-rules §4a.
//
// ── API mà tv2-flutter-developer PHẢI cung cấp (QA chốt chữ ký; chỉ 4 file được ghi) ───────────────────────────
//
// 1) lib/app/dependency_injection/bootstrap.dart   (KHÔNG import package:flutter, path_provider, uuid, drift;
//    chỉ được thêm `dart:io` — luật kiến trúc đã đổi phạm vi đúng cho file này, xem dependency_rules_test.dart)
//
//      import 'dart:io' show Directory;
//      import 'package:nepnha/data/models/family_state.dart';
//      import 'package:nepnha_core/nepnha_core.dart';
//      import 'package:riverpod_annotation/riverpod_annotation.dart' show Override;
//
//      /// Mở `<dataDirectory>/family.db` (openFamilyDatabase → FamilyDao), seed khi DB trống hẳn, nạp
//      /// PersistentFamilyStore, dựng FileMediaStorage(dataDirectory) (tệp ở `<dataDirectory>/media/`).
//      /// Thành công: ĐÚNG 2 override — familyStoreProvider (PersistentFamilyStore) và mediaStorageProvider
//      /// (FileMediaStorage). Override của familyStoreProvider PHẢI `ref.onDispose(store.dispose)` (dùng
//      /// `overrideWith`, không `overrideWithValue`): dispose ProviderContainer ⇒ đóng DB. Không ném bao giờ.
//      ///  - [demoSeed] != null (main.dart chỉ truyền ở debug): `PersistentFamilyStore.seedIfEmpty(dao, demoSeed)`.
//      ///  - [demoSeed] == null (release): seed mặc định M-3 với id = [newUuid]():
//      ///      Household(id, name: '', regionDefault: Region.north);
//      ///      FamilyRules(householdId: id, tienThuongEnabled: false, day30Rule: null, leapMonthRule: null,
//      ///                  reminderHour: 7, holidaysEnabled: []); KHÔNG person/marriage/... mẫu; reminders [].
//      ///  - DB không trống ⇒ KHÔNG seed lại (dữ liệu giữ, kể cả khi [demoSeed] khác).
//      ///  - Lỗi (FamilySchemaTooNew → Err(SchemaTooNew()); mọi lỗi khác: mở/IO/dữ liệu hỏng/seed không hợp lệ/
//      ///    newUuid ném → Err(Unknown(cause))). Khi Err: ĐÓNG DB đã mở, không tạo `media/`, không ghi đè
//      ///    family.db đang có, không để lại tệp lạ.
//      Future<Result<List<Override>>> bootstrap({
//        required Directory dataDirectory,
//        required String Function() newUuid,
//        FamilyState? demoSeed,
//      });
//
//    (Cờ "seed debug" của spec được mã hóa bằng `demoSeed != null`; không có tham số bool riêng.)
//
// 2) lib/app/dependency_injection/family_data_providers.dart  (thêm MỘT biến top-level KHÔNG phải provider —
//    số provider vẫn 10, tên/identity không đổi):
//
//      /// Phát hiện build release (không dùng package:flutter, luật DI). Test gán lại để chạy nhánh release.
//      bool Function() isReleaseBuild = _detectReleaseBuild;
//      bool _detectReleaseBuild() => const bool.fromEnvironment('dart.vm.product');
//
//    `familyStoreProvider` (Q8'): nếu `isReleaseBuild()` ⇒ ném StateError (không dựng InMemoryFamilyStore, không
//    đọc inMemoryFamilyStoreProvider) với thông điệp chứa "familyStoreProvider" và "override"; ngược lại giữ hành
//    vi cũ (= inMemoryFamilyStoreProvider). `lib/app/dependency_injection/media_storage_providers.dart` import
//    isReleaseBuild từ file trên; `mediaStorageProvider` tương tự (thông điệp chứa "mediaStorageProvider" và
//    "override"), debug giữ InMemoryMediaStorage. Khi có override (ProviderScope) thân provider không chạy.
//
// 3) lib/main.dart (Q7 A; nằm ngoài DI nên được dùng kDebugMode, path_provider, sampleFamily, uuid):
//      Future<void> main() async {
//        WidgetsFlutterBinding.ensureInitialized();
//        final result = await bootstrap(
//          dataDirectory: await getApplicationSupportDirectory(),
//          newUuid: const Uuid().v4,
//          demoSeed: kDebugMode ? FamilyState(sampleFamily(), const []) : null,
//        );
//        runApp(buildRoot(result));
//      }
//      /// Ok ⇒ ProviderScope(overrides: <đúng danh sách bootstrap trả>, child: NepNhaApp());
//      /// Err ⇒ BootstrapErrorApp(failure: ...). Không bao giờ rơi về in-memory.
//      Widget buildRoot(Result<List<Override>> bootstrapResult);
//      /// Màn lỗi tối giản (một MaterialApp riêng, tiếng Việt, người lớn tuổi): chỉ hiện `failureMessage(failure)`;
//      /// không hiện `Unknown.cause`/đường dẫn; chữ ≥ 18 sp; không tràn ở co chữ 2.0 trên màn 320 dp.
//      class BootstrapErrorApp extends StatelessWidget {
//        const BootstrapErrorApp({super.key, required this.failure}); final NepNhaFailure failure; }
//
// RED hợp lệ: bootstrap.dart, isReleaseBuild, buildRoot, BootstrapErrorApp chưa tồn tại → lỗi biên dịch.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Size;

import 'package:drift/native.dart' show NativeDatabase;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart' show TextSpan;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/app/dependency_injection/bootstrap.dart';
import 'package:nepnha/app/dependency_injection/death_date_providers.dart';
import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/app/dependency_injection/family_rules_providers.dart';
import 'package:nepnha/app/dependency_injection/media_storage_providers.dart';
import 'package:nepnha/app/dependency_injection/person_providers.dart';
import 'package:nepnha/app/dependency_injection/recording_providers.dart';
import 'package:nepnha/app/dependency_injection/reminder_providers.dart';
import 'package:nepnha/app/failure_messages.dart';
import 'package:nepnha/app/strings_common_vi.dart';
import 'package:nepnha/data/models/family_state.dart';
import 'package:nepnha/data/stores/family_store.dart';
import 'package:nepnha/data/stores/persistent_family_store.dart';
import 'package:nepnha/domain/entities/stored_reminder.dart';
import 'package:nepnha/infrastructure/database/family_database.dart';
import 'package:nepnha/infrastructure/storage/file_media_storage.dart';
import 'package:nepnha/main.dart' show BootstrapErrorApp, buildRoot;
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

const _fixedId = 'c0ffee00-1111-4222-8333-444455556666';
const _otherId = 'c0ffee00-7777-4888-9999-aaaabbbbcccc';
const _holidayId = '1a2b3c4d-0003-4000-8000-000000000003';

/// Nguồn UUID giả: đếm số lần gọi, luôn trả [id].
final class _Uuids {
  _Uuids([this.id = _fixedId]);

  final String id;
  int calls = 0;

  String call() {
    calls++;
    return id;
  }
}

/// Lớp con test: mô phỏng tệp family.db do bản app MỚI HƠN tạo (user_version 5 > schemaVersion 1 của app).
final class _V5Db extends FamilyDatabase {
  _V5Db(super.executor);

  @override
  int get schemaVersion => 5;
}

/// Ghi tên các provider được dựng trong container (để chứng minh in-memory không bao giờ được dựng).
final class _BuiltProviders extends ProviderObserver {
  final List<String> names = [];

  @override
  void didAddProvider(ProviderObserverContext context, Object? value) {
    names.add(context.provider.name ?? '${context.provider.runtimeType}');
  }
}

/// Một phiên app: container với overrides của bootstrap; đóng đúng một lần.
final class _App {
  _App(this.container, this.store, this.built);

  final ProviderContainer container;
  final FamilyStore store;
  final _BuiltProviders built;
  bool _closed = false;

  Future<void> close() async {
    if (!_closed) {
      _closed = true;
      container.dispose();
    }
    await store.dispose(); // idempotent; chờ DB đóng xong.
  }
}

final _holiday = StoredReminder(
  id: _holidayId,
  kind: ReminderKind.holiday,
  solarDate: const SolarDate(2027, 2, 6),
  offsetDays: -1,
  scheduled: false,
);

/// Demo hợp lệ nhưng KHÁC sampleFamily (id household khác, không người): phát hiện việc seed đè.
FamilyState _otherDemo() => FamilyState(
  FamilySnapshot(
    household: const Household(id: _otherId, name: 'Nhà khác', regionDefault: Region.south),
    persons: const [],
    marriages: const [],
    deathDates: const [],
    dateSources: const [],
    recordings: const [],
    familyRules: FamilyRules(
      householdId: _otherId,
      tienThuongEnabled: true,
      reminderHour: 9,
      holidaysEnabled: const [],
    ),
    customRules: const [],
  ),
  const [],
);

/// Snapshot mặc định release theo M-3 cho household [id].
FamilySnapshot _m3Default(String id) => FamilySnapshot(
  household: Household(id: id, name: '', regionDefault: Region.north),
  persons: const [],
  marriages: const [],
  deathDates: const [],
  dateSources: const [],
  recordings: const [],
  familyRules: FamilyRules(
    householdId: id,
    tienThuongEnabled: false,
    reminderHour: 7,
    holidaysEnabled: const [],
  ),
  customRules: const [],
);

/// Danh sách tương đối (dấu `/`) của mọi tệp/thư mục dưới [dir], đã sắp xếp.
List<String> _listing(Directory dir) {
  final root = dir.path.length + 1;
  return [
    for (final e in dir.listSync(recursive: true, followLinks: false)) e.path.substring(root).replaceAll(r'\', '/'),
  ]..sort();
}

Matcher _isErr<F extends NepNhaFailure>() =>
    isA<Err<Object?>>().having((e) => e.failure, 'failure', isA<F>());

void main() {
  final sample = sampleFamily();
  late Directory dir;
  late bool Function() originalReleaseCheck;
  final apps = <_App>[];

  /// Gọi bootstrap thật trên [dir] (hoặc [at]) rồi dựng container với overrides trả về.
  Future<_App> boot({
    FamilyState? demo,
    Directory? at,
    _Uuids? uuids,
    String Function()? newUuid,
  }) async {
    final result = await bootstrap(
      dataDirectory: at ?? dir,
      newUuid: newUuid ?? (uuids ?? _Uuids()).call,
      demoSeed: demo,
    );
    expect(result, isA<Ok<List<Override>>>(), reason: '$result');
    final built = _BuiltProviders();
    final container = ProviderContainer(
      overrides: (result as Ok<List<Override>>).value,
      observers: [built],
    );
    final app = _App(container, container.read(familyStoreProvider), built);
    apps.add(app);
    return app;
  }

  setUp(() async {
    originalReleaseCheck = isReleaseBuild;
    dir = await Directory.systemTemp.createTemp('Nếp Nhà bootstrap ');
  });

  tearDown(() async {
    isReleaseBuild = originalReleaseCheck;
    for (final app in apps) {
      await app.close();
    }
    apps.clear();
    try {
      await dir.delete(recursive: true);
    } on FileSystemException {
      // Windows có thể còn giữ tệp một lúc; thư mục tạm sẽ được dọn sau. Ca "dispose giải phóng DB" tự kiểm.
    }
  });

  // ═══════════════════════════════════════════════════════════════════════════
  // AC#5 · seed debug, mở lần 2, mặc định release (M-3)
  // ═══════════════════════════════════════════════════════════════════════════
  group('AC#5 bootstrap: seed và mở lại', () {
    test('AC#5 DB trống + demo (sampleFamily, 25 người) → store snapshot đúng 25 người; family.db có trên đĩa', () async {
      final app = await boot(demo: FamilyState(sample, const []));

      final store = app.container.read(familyStoreProvider);
      expect(sample.persons, hasLength(25), reason: 'điều kiện đầu: dữ liệu mẫu có 25 người');
      expect(store.snapshot.persons, hasLength(25));
      expect(store.snapshot, sample);
      expect(store.reminders, isEmpty);
      expect(app.container.read(familyReaderProvider).snapshot(), sample);
      expect(File('${dir.path}${Platform.pathSeparator}$familyDatabaseFileName').existsSync(), isTrue);
    });

    test('AC#5 mở lần 2 cùng thư mục KHÔNG seed lại: số người, id household và thay đổi trước đó còn nguyên '
        '(kể cả khi lần 2 truyền demo khác)', () async {
      final first = await boot(demo: FamilyState(sample, const []));
      final c1 = first.container;
      expect(
        await c1.read(personRepositoryProvider).save(sample.personById(khangId)!.copyWith(hometown: 'Huế CP2E')),
        isA<Ok<void>>(),
      );
      expect(await c1.read(reminderRepositoryProvider).save(_holiday), isA<Ok<void>>());
      expect(
        await c1.read(familyRulesRepositoryProvider).saveHousehold(sample.household.copyWith(name: 'Nhà đã đổi tên')),
        isA<Ok<void>>(),
      );
      await first.close();

      final second = await boot(demo: _otherDemo());

      final snapshot = second.container.read(familyStoreProvider).snapshot;
      expect(snapshot.persons, hasLength(25), reason: 'không seed lại: demo khác (0 người) không được đè');
      expect(snapshot.household.id, sample.household.id);
      expect(snapshot.household.id, isNot(_otherId));
      expect(snapshot.household.name, 'Nhà đã đổi tên');
      expect(snapshot.personById(khangId)!.hometown, 'Huế CP2E');
      expect(second.container.read(familyStoreProvider).reminders.map((r) => r.id), [_holidayId]);
    });

    test('AC#5 không demo (release) → mặc định M-3: household UUID mới, tên rỗng, miền Bắc, giờ nhắc 7, '
        'không tiên thường, không quy tắc ngày 30/tháng nhuận, không ngày lễ, KHÔNG gia phả mẫu', () async {
      final uuids = _Uuids();

      final app = await boot(uuids: uuids);

      final store = app.container.read(familyStoreProvider);
      expect(store.snapshot, _m3Default(_fixedId));
      expect(store.snapshot.household.id, _fixedId, reason: 'id lấy từ newUuid()');
      expect(store.snapshot.household.name, '');
      expect(store.snapshot.household.regionDefault, Region.north);
      expect(store.snapshot.familyRules.tienThuongEnabled, isFalse);
      expect(store.snapshot.familyRules.day30Rule, isNull);
      expect(store.snapshot.familyRules.leapMonthRule, isNull);
      expect(store.snapshot.familyRules.reminderHour, 7);
      expect(store.snapshot.familyRules.holidaysEnabled, isEmpty);
      expect(store.snapshot.persons, isEmpty);
      expect(store.snapshot.marriages, isEmpty);
      expect(store.snapshot.customRules, isEmpty);
      expect(store.reminders, isEmpty);
      expect(uuids.calls, greaterThanOrEqualTo(1));
    });

    test('AC#5 mặc định M-3 ghi xuống đúng cột family.db (đọc lại bằng SQL) và mở lần 2 không tạo household mới', () async {
      final first = await boot();
      await first.close();

      final db = openFamilyDatabase(dir);
      try {
        final households = await db.customSelect('SELECT id, name, region_default FROM household').get();
        final rules = await db
            .customSelect(
              'SELECT household_id, tien_thuong_enabled, day30_rule, leap_month_rule, reminder_hour, '
              'holidays_enabled FROM family_rules',
            )
            .get();
        expect(households, hasLength(1));
        expect(households.single.data['id'], _fixedId);
        expect(households.single.data['name'], '');
        expect(households.single.data['region_default'], 'north');
        expect(rules, hasLength(1));
        expect(rules.single.data['household_id'], _fixedId);
        expect(rules.single.data['tien_thuong_enabled'], 0);
        expect(rules.single.data['day30_rule'], isNull);
        expect(rules.single.data['leap_month_rule'], isNull);
        expect(rules.single.data['reminder_hour'], 7);
        expect(jsonDecode(rules.single.data['holidays_enabled'] as String), isEmpty);
        for (final table in const ['person', 'marriage', 'death_date', 'date_source', 'recording', 'custom_rule', 'reminder']) {
          final count = await db.customSelect('SELECT COUNT(*) AS n FROM $table').getSingle();
          expect(count.data['n'], 0, reason: 'release không seed $table');
        }
      } finally {
        await db.close();
      }

      final second = await boot(uuids: _Uuids(_otherId));

      expect(second.container.read(familyStoreProvider).snapshot, _m3Default(_fixedId));
    });
  });

  // ═══════════════════════════════════════════════════════════════════════════
  // AC#2 AC#4 · overrides đúng 2 provider, đúng kiểu; media dưới thư mục dữ liệu
  // ═══════════════════════════════════════════════════════════════════════════
  group('AC#2 AC#4 bootstrap: overrides', () {
    test('AC#2 trả ĐÚNG 2 override; familyStoreProvider = PersistentFamilyStore, mediaStorageProvider = '
        'FileMediaStorage; mọi repository dùng chúng và InMemoryFamilyStore không bao giờ được dựng', () async {
      final result = await bootstrap(dataDirectory: dir, newUuid: _Uuids().call, demoSeed: FamilyState(sample, const []));
      expect(result, isA<Ok<List<Override>>>(), reason: '$result');
      expect((result as Ok<List<Override>>).value, hasLength(2));
      final built = _BuiltProviders();
      final container = ProviderContainer(overrides: result.value, observers: [built]);
      final app = _App(container, container.read(familyStoreProvider), built);
      apps.add(app);

      final FamilyStore store = container.read(familyStoreProvider);
      expect(store, isA<PersistentFamilyStore>());
      expect(container.read(mediaStorageProvider), isA<FileMediaStorage>());
      container
        ..read(familyRepositoryProvider)
        ..read(familyReaderProvider)
        ..read(personRepositoryProvider)
        ..read(deathDateRepositoryProvider)
        ..read(recordingRepositoryProvider)
        ..read(familyRulesRepositoryProvider)
        ..read(reminderRepositoryProvider);
      expect(identical(container.read(familyStoreProvider), store), isTrue);
      expect(built.names, isNot(contains('inMemoryFamilyStoreProvider')), reason: 'không fallback in-memory');
      // Ghi qua repository DI chạm đúng store persistent (đọc lại thấy cùng đối tượng/snapshot).
      expect(
        await container.read(personRepositoryProvider).save(sample.personById(khangId)!.copyWith(hometown: 'Đà Nẵng CP2E')),
        isA<Ok<void>>(),
      );
      expect(store.snapshot.personById(khangId)!.hometown, 'Đà Nẵng CP2E');
      expect(container.read(familyReaderProvider).snapshot(), same(store.snapshot));
    });

    test('AC#4 FileMediaStorage nằm dưới thư mục dữ liệu: saveBytes tạo tệp <dir>/media/…, DB chỉ lưu đường dẫn media/…',
        () async {
      final app = await boot(demo: FamilyState(sample, const []));
      final media = app.container.read(mediaStorageProvider);

      final saved = await media.saveBytes([1, 2, 3], extension: 'jpg');

      expect(saved, isA<Ok<String>>(), reason: '$saved');
      final relative = (saved as Ok<String>).value;
      expect(relative, startsWith('media/'));
      expect(File('${dir.path}${Platform.pathSeparator}media${Platform.pathSeparator}${relative.substring('media/'.length)}').existsSync(),
          isTrue);
      final absolute = (await media.absolutePath(relative) as Ok<String>).value;
      expect(absolute, startsWith(dir.absolute.path));
    });
  });

  // ═══════════════════════════════════════════════════════════════════════════
  // Lỗi: Err (không ném), thông điệp tiếng Việt, không để lại dấu vết
  // ═══════════════════════════════════════════════════════════════════════════
  group('bootstrap lỗi → Err, không ném, không dấu vết', () {
    test('AC#5 thư mục dữ liệu không dùng được (đường dẫn là một TỆP) → Err(Unknown), thông điệp tiếng Việt, '
        'không tạo tệp/thư mục lạ', () async {
      final notADirectory = File('${dir.path}${Platform.pathSeparator}khong_phai_thu_muc')..writeAsStringSync('x');
      final before = _listing(dir);

      final result = await bootstrap(
        dataDirectory: Directory(notADirectory.path),
        newUuid: _Uuids().call,
        demoSeed: FamilyState(sample, const []),
      );

      expect(result, _isErr<Unknown>());
      expect(failureMessage((result as Err<Object?>).failure), CommonStrings.failureUnknown);
      expect(_listing(dir), before, reason: 'không tạo family.db/media/tệp tạm ở đâu cả');
      expect(notADirectory.readAsStringSync(), 'x', reason: 'không đụng tệp sẵn có');
    });

    test('AC#5 family.db do bản app MỚI HƠN tạo (user_version 5 > 1) → Err(SchemaTooNew) với thông điệp tiếng Việt; '
        'tệp nguyên vẹn, không media/, không tệp lạ', () async {
      final file = File('${dir.path}${Platform.pathSeparator}$familyDatabaseFileName');
      final future = _V5Db(NativeDatabase(file));
      await future.customSelect('SELECT 1').get(); // mở → onCreate (user_version = 5)
      await future.close();
      final before = _listing(dir);

      final result = await bootstrap(
        dataDirectory: dir,
        newUuid: _Uuids().call,
        demoSeed: FamilyState(sample, const []),
      );

      expect(result, _isErr<SchemaTooNew>());
      expect(failureMessage((result as Err<Object?>).failure), CommonStrings.failureSchemaTooNew);
      expect(_listing(dir), before, reason: 'chỉ còn family.db; không media/, không *-journal');
      final check = _V5Db(NativeDatabase(file));
      try {
        final version = await check.customSelect('PRAGMA user_version').getSingle();
        expect(version.data['user_version'], 5, reason: 'không hạ cấp/không đổi user_version');
        final metas = await check.customSelect('SELECT schema_version FROM meta').get();
        expect([for (final r in metas) r.data['schema_version']], [5]);
        final households = await check.customSelect('SELECT COUNT(*) AS n FROM household').getSingle();
        expect(households.data['n'], 0, reason: 'không seed vào DB của bản mới hơn');
      } finally {
        await check.close();
      }
    });

    test('AC#5 family.db hỏng (không phải SQLite) → Err(Unknown); KHÔNG ghi đè/xóa tệp hỏng', () async {
      final file = File('${dir.path}${Platform.pathSeparator}$familyDatabaseFileName');
      final garbage = List<int>.filled(4096, 0x41);
      file.writeAsBytesSync(garbage);
      final before = _listing(dir);

      final result = await bootstrap(
        dataDirectory: dir,
        newUuid: _Uuids().call,
        demoSeed: FamilyState(sample, const []),
      );

      expect(result, _isErr<Unknown>());
      expect(failureMessage((result as Err<Object?>).failure), CommonStrings.failureUnknown);
      expect(file.readAsBytesSync(), garbage, reason: 'dữ liệu người dùng không được tự ý ghi đè');
      expect(_listing(dir), before);
    });

    test('AC#5 family.db có 2 household (dữ liệu hỏng logic) → Err(Unknown), không seed, không sửa dữ liệu', () async {
      final first = await boot(demo: FamilyState(sample, const []));
      await first.close();
      final raw = openFamilyDatabase(dir);
      try {
        await raw.customStatement(
          'INSERT INTO household (id, name, region_default, created_at) '
          "VALUES ('$_otherId', 'Thừa', 'south', '2026-01-01T00:00:00.000Z')",
        );
      } finally {
        await raw.close();
      }

      final result = await bootstrap(dataDirectory: dir, newUuid: _Uuids().call, demoSeed: _otherDemo());

      expect(result, _isErr<Unknown>());
      final check = openFamilyDatabase(dir);
      try {
        final persons = await check.customSelect('SELECT COUNT(*) AS n FROM person').getSingle();
        expect(persons.data['n'], 25, reason: 'dữ liệu cũ nguyên vẹn');
      } finally {
        await check.close();
      }
    });

    test('AC#5 demo vi phạm toàn vẹn → Err(Unknown), không ném; DB đã đóng nên bootstrap hợp lệ ngay sau đó '
        'trên cùng thư mục vẫn Ok', () async {
      final bad = FamilyState(
        sample.copyWith(
          persons: [
            ...sample.persons,
            const Person(id: 'ffffffff-0000-4000-8000-000000000001', fullName: 'Mồ côi', fatherId: 'khong-ton-tai'),
          ],
        ),
        const [],
      );

      final failed = await bootstrap(dataDirectory: dir, newUuid: _Uuids().call, demoSeed: bad);

      expect(failed, _isErr<Unknown>());
      final app = await boot(demo: FamilyState(sample, const []));
      expect(app.container.read(familyStoreProvider).snapshot, sample);
    });

    test('AC#5 newUuid ném (release) → Err(Unknown), không ném ra ngoài', () async {
      final result = await bootstrap(
        dataDirectory: dir,
        newUuid: () => throw StateError('hết nguồn UUID'),
      );

      expect(result, _isErr<Unknown>());
      expect(failureMessage((result as Err<Object?>).failure), CommonStrings.failureUnknown);
    });
  });

  // ═══════════════════════════════════════════════════════════════════════════
  // Vòng đời: dispose container giải phóng DB
  // ═══════════════════════════════════════════════════════════════════════════
  group('bootstrap vòng đời', () {
    test('AC#5 dispose ProviderContainer đóng store/DB: ghi sau đó → Err(Unknown); xóa được thư mục dữ liệu '
        '(không còn giữ tệp); mở lại ngay cùng thư mục được', () async {
      final app = await boot(demo: FamilyState(sample, const []));
      final store = app.store;
      expect(await store.commit((s) => s), isA<Ok<void>>(), reason: 'điều kiện đầu: store còn mở');

      app.container.dispose();
      await store.dispose(); // đã được container yêu cầu; chờ đóng xong

      expect(await store.commit((s) => FamilyState(s.snapshot, [...s.reminders, _holiday])), _isErr<Unknown>());
      await app.close();
      apps.remove(app);
      final reopened = await boot();
      expect(reopened.container.read(familyStoreProvider).snapshot, sample);
      await reopened.close();
      apps.remove(reopened);
      await dir.delete(recursive: true); // Windows ném nếu còn giữ family.db
      expect(dir.existsSync(), isFalse);
    });
  });

  // ═══════════════════════════════════════════════════════════════════════════
  // Q3 · quét media mồ côi trước runApp
  // ═══════════════════════════════════════════════════════════════════════════
  group('Q3 bootstrap dọn tệp media mồ côi', () {
    test('xóa tệp không được snapshot tham chiếu và giữ tệp ảnh đang được tham chiếu', () async {
      final media = FileMediaStorage(dir);
      final orphan = ((await media.saveBytes([1], extension: 'jpg')) as Ok<String>).value;
      final referenced = ((await media.saveBytes([2], extension: 'jpg')) as Ok<String>).value;
      final people = sample.persons.toList()
        ..[0] = sample.persons.first.copyWith(photoPath: referenced);
      final demo = FamilyState(sample.copyWith(persons: people), const []);

      await boot(demo: demo);

      expect(await media.exists(orphan), isFalse, reason: 'tệp không có trong snapshot phải được dọn');
      expect(await media.exists(referenced), isTrue, reason: 'tệp được snapshot tham chiếu phải còn');
    });
  });

  // ═══════════════════════════════════════════════════════════════════════════
  // Q8' · release dùng persistent, không in-memory
  // ═══════════════════════════════════════════════════════════════════════════
  group("Q8' release + bootstrap", () {
    test('AC#2 isReleaseBuild() == true và có overrides của bootstrap → store persistent + media đĩa, KHÔNG ném, '
        'KHÔNG dựng InMemoryFamilyStore', () async {
      isReleaseBuild = () => true;

      final app = await boot(); // không demo, như release thật

      expect(app.container.read(familyStoreProvider), isA<PersistentFamilyStore>());
      expect(app.container.read(mediaStorageProvider), isA<FileMediaStorage>());
      expect(app.container.read(familyReaderProvider).snapshot(), _m3Default(_fixedId));
      expect(app.built.names, isNot(contains('inMemoryFamilyStoreProvider')));
    });
  });

  // ═══════════════════════════════════════════════════════════════════════════
  // main.dart: buildRoot / BootstrapErrorApp (Q7 A)
  // ═══════════════════════════════════════════════════════════════════════════
  group('Q7 A main.dart: buildRoot và màn lỗi', () {
    testWidgets('buildRoot(Err(SchemaTooNew)) → BootstrapErrorApp hiện đúng thông điệp tiếng Việt, chữ ≥ 18 sp, '
        'không tràn ở co chữ 2.0 trên màn 320 dp', (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(320, 480);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(() {
        tester.view.reset();
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });
      final root = buildRoot(const Err(SchemaTooNew()));
      expect(root, isA<BootstrapErrorApp>());

      await tester.pumpWidget(root);

      final message = failureMessage(const SchemaTooNew());
      expect(find.text(message), findsOneWidget);
      final paragraph = tester.renderObject<RenderParagraph>(find.text(message));
      expect((paragraph.text as TextSpan).style?.fontSize, greaterThanOrEqualTo(18));
      expect(tester.takeException(), isNull, reason: 'không tràn/lỗi layout ở co chữ 2.0');
    });

    testWidgets('buildRoot(Err(Unknown(cause))) hiện thông điệp chung, KHÔNG lộ cause/đường dẫn', (tester) async {
      await tester.pumpWidget(buildRoot(const Err(Unknown('C:\\Users\\bi-mat\\family.db: SQLITE_CANTOPEN'))));

      expect(find.text(CommonStrings.failureUnknown), findsOneWidget);
      expect(find.textContaining('SQLITE'), findsNothing);
      expect(find.textContaining('bi-mat'), findsNothing);
    });

    test('buildRoot(Ok(overrides)) → ProviderScope giữ NGUYÊN danh sách override của bootstrap (không màn lỗi)', () async {
      final result = await bootstrap(dataDirectory: dir, newUuid: _Uuids().call, demoSeed: FamilyState(sample, const []));
      final overrides = (result as Ok<List<Override>>).value;

      final root = buildRoot(result);

      expect(root, isA<ProviderScope>());
      expect(root, isNot(isA<BootstrapErrorApp>()));
      expect((root as ProviderScope).overrides, orderedEquals(overrides));
      // Container dựng từ overrides này cũng phải đóng được DB (kiểm sở hữu của override).
      final container = ProviderContainer(overrides: overrides);
      final store = container.read(familyStoreProvider);
      apps.add(_App(container, store, _BuiltProviders()));
    });
  });
}
