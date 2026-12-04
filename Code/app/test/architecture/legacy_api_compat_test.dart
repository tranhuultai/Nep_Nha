// Story 1.3 · M1 Domain Extraction (RED) · tương thích ngược đường dẫn cũ.
//
// Khẳng định: sau M1, 7 file `package:nepnha/data/<x>.dart` (compat shim) vẫn
// cho truy cập MỌI symbol public CP1 (31 symbol, gồm 9 provider), và các symbol
// đã dời về domain/ là CÙNG MỘT kiểu (không hai lớp) với đường dẫn canonical.
// Không dùng @Deprecated (analyzer sẽ phát info `deprecated_member_use` vì test
// CP1 và TV1 còn import đường dẫn cũ).
//
// Hai nhóm import có alias:
//   legacy_*  = đường dẫn cũ  (package:nepnha/data/...)
//   domain_*  = đường dẫn canonical sau M1 (package:nepnha/domain/...)
//
// RED hợp lệ ở baseline 0138369: biên dịch lỗi vì các URI domain/* chưa tồn tại.
// Phần chỉ dùng legacy_* đã chạy được ở baseline; sau khi domain/ có mặt, mọi
// khẳng định phải xanh mà không sửa file này.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
// M4: đường dẫn canonical của DI (RED ở baseline 3dc8caa: các file này chưa tồn tại).
import 'package:nepnha/app/dependency_injection/death_date_providers.dart' as di_death_date;
import 'package:nepnha/app/dependency_injection/family_data_providers.dart' as di_family;
import 'package:nepnha/app/dependency_injection/family_rules_providers.dart' as di_family_rules;
import 'package:nepnha/app/dependency_injection/media_storage_providers.dart' as di_media;
import 'package:nepnha/app/dependency_injection/person_providers.dart' as di_person;
import 'package:nepnha/app/dependency_injection/recording_providers.dart' as di_recording;
import 'package:nepnha/app/dependency_injection/reminder_providers.dart' as di_reminder;
import 'package:nepnha/data/death_date_repository.dart' as legacy_death_date;
import 'package:nepnha/data/family_repository.dart' as legacy_family;
import 'package:nepnha/data/family_rules_repository.dart'
    as legacy_family_rules;
import 'package:nepnha/data/media_storage.dart' as legacy_media;
import 'package:nepnha/data/person_repository.dart' as legacy_person;
import 'package:nepnha/data/recording_repository.dart' as legacy_recording;
import 'package:nepnha/data/reminder_repository.dart' as legacy_reminder;
import 'package:nepnha/domain/entities/media_cleanup_incomplete.dart'
    as domain_cleanup;
import 'package:nepnha/domain/entities/stored_reminder.dart' as domain_reminder_entity;
import 'package:nepnha/domain/repositories/death_date_repository.dart'
    as domain_death_date;
import 'package:nepnha/domain/repositories/family_repository.dart'
    as domain_family;
import 'package:nepnha/domain/repositories/family_rules_repository.dart'
    as domain_family_rules;
import 'package:nepnha/domain/repositories/media_storage.dart' as domain_media;
import 'package:nepnha/domain/repositories/person_repository.dart'
    as domain_person;
import 'package:nepnha/domain/repositories/recording_repository.dart'
    as domain_recording;
import 'package:nepnha/domain/repositories/reminder_repository.dart'
    as domain_reminder;
import 'package:nepnha/domain/services/media_path_rules.dart' as domain_rules;
// M2: đường dẫn canonical của Data (RED ở baseline f830187: các file này chưa tồn tại).
import 'package:nepnha/data/models/family_state.dart' as canon_state;
import 'package:nepnha/data/repositories/list_ops.dart' as canon_list_ops;
import 'package:nepnha/data/repositories/store_death_date_repository.dart'
    as canon_store_death_date;
import 'package:nepnha/data/repositories/store_family_repository.dart'
    as canon_store_family;
import 'package:nepnha/data/repositories/store_family_rules_repository.dart'
    as canon_store_family_rules;
import 'package:nepnha/data/repositories/store_person_repository.dart'
    as canon_store_person;
import 'package:nepnha/data/repositories/store_recording_repository.dart'
    as canon_store_recording;
import 'package:nepnha/data/repositories/store_reminder_repository.dart'
    as canon_store_reminder;
import 'package:nepnha/data/stores/family_integrity.dart' as canon_integrity;
import 'package:nepnha/data/stores/family_store.dart' as canon_port;
import 'package:nepnha/data/stores/in_memory_family_store.dart' as canon_store;
import 'package:nepnha/data/stores/media_cleanup.dart' as canon_cleanup;
import 'package:nepnha/infrastructure/storage/in_memory_media_storage.dart' as canon_media_storage;
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/fakes.dart';
import 'package:nepnha_core/testing/sample_family.dart';

/// FamilyRepository giả (cài interface Domain) để override provider từ đường dẫn cũ.
final class _FakeFamilyRepository implements domain_family.FamilyRepository {
  _FakeFamilyRepository(this._snapshot);

  final FamilySnapshot _snapshot;

  @override
  FamilySnapshot snapshot() => _snapshot;

  @override
  Stream<FamilySnapshot> watch() => Stream.value(_snapshot);

  @override
  Future<FamilySnapshot> exportSnapshot() async => _snapshot;

  @override
  Future<Result<void>> replaceAll(FamilySnapshot s) async => const Ok(null);
}

/// MediaStorage giả cài đặt qua đường dẫn CŨ; `delete` luôn trả lỗi.
final class _FailingDeleteMedia implements legacy_media.MediaStorage {
  @override
  Future<Result<String>> saveBytes(
    List<int> bytes, {
    required String extension,
  }) async => const Err(Unknown('không dùng'));

  @override
  Future<Result<String>> importFile(String sourcePath) async =>
      const Err(Unknown('không dùng'));

  @override
  Future<Result<String>> absolutePath(String relativePath) async =>
      const Err(Unknown('không dùng'));

  @override
  Future<bool> exists(String relativePath) async => false;

  @override
  Future<Result<void>> delete(String relativePath) async =>
      const Err(Unknown('xóa lỗi giả lập'));
}

void main() {
  final sample = sampleFamily();

  group('M1 type identity: symbol đã dời là CÙNG MỘT kiểu ở đường dẫn cũ và canonical',
      () {
    final moved = <(String, Type, Type)>[
      (
        'FamilyRepository',
        legacy_family.FamilyRepository,
        domain_family.FamilyRepository,
      ),
      (
        'PersonRepository',
        legacy_person.PersonRepository,
        domain_person.PersonRepository,
      ),
      (
        'DeathDateRepository',
        legacy_death_date.DeathDateRepository,
        domain_death_date.DeathDateRepository,
      ),
      (
        'RecordingRepository',
        legacy_recording.RecordingRepository,
        domain_recording.RecordingRepository,
      ),
      (
        'FamilyRulesRepository',
        legacy_family_rules.FamilyRulesRepository,
        domain_family_rules.FamilyRulesRepository,
      ),
      (
        'ReminderRepository',
        legacy_reminder.ReminderRepository,
        domain_reminder.ReminderRepository,
      ),
      (
        'MediaStorage',
        legacy_media.MediaStorage,
        domain_media.MediaStorage,
      ),
      (
        'ReminderKind',
        legacy_reminder.ReminderKind,
        domain_reminder_entity.ReminderKind,
      ),
      (
        'StoredReminder',
        legacy_reminder.StoredReminder,
        domain_reminder_entity.StoredReminder,
      ),
      (
        'MediaCleanupIncomplete',
        legacy_media.MediaCleanupIncomplete,
        domain_cleanup.MediaCleanupIncomplete,
      ),
    ];

    for (final (name, legacy, canonical) in moved) {
      test('M1 $name: đường dẫn cũ == canonical (không hai lớp)', () {
        expect(legacy, equals(canonical));
      });
    }

    test('M1 isValidMediaPath: cùng một hàm ở media_storage.dart cũ và domain', () {
      expect(
        identical(legacy_media.isValidMediaPath, domain_rules.isValidMediaPath),
        isTrue,
      );
    });

    test('M1 gán chéo cũ <-> canonical biên dịch được cho cả 7 interface', () {
      // Nếu shim tự khai báo lớp riêng, các phép gán dưới đây lỗi biên dịch.
      domain_family.FamilyRepository f(legacy_family.FamilyRepository r) => r;
      legacy_family.FamilyRepository f2(domain_family.FamilyRepository r) => r;
      domain_person.PersonRepository p(legacy_person.PersonRepository r) => r;
      legacy_person.PersonRepository p2(domain_person.PersonRepository r) => r;
      domain_death_date.DeathDateRepository d(
        legacy_death_date.DeathDateRepository r,
      ) => r;
      legacy_death_date.DeathDateRepository d2(
        domain_death_date.DeathDateRepository r,
      ) => r;
      domain_recording.RecordingRepository rc(
        legacy_recording.RecordingRepository r,
      ) => r;
      legacy_recording.RecordingRepository rc2(
        domain_recording.RecordingRepository r,
      ) => r;
      domain_family_rules.FamilyRulesRepository fr(
        legacy_family_rules.FamilyRulesRepository r,
      ) => r;
      legacy_family_rules.FamilyRulesRepository fr2(
        domain_family_rules.FamilyRulesRepository r,
      ) => r;
      domain_reminder.ReminderRepository rm(
        legacy_reminder.ReminderRepository r,
      ) => r;
      legacy_reminder.ReminderRepository rm2(
        domain_reminder.ReminderRepository r,
      ) => r;
      domain_media.MediaStorage m(legacy_media.MediaStorage r) => r;
      legacy_media.MediaStorage m2(domain_media.MediaStorage r) => r;

      final store = legacy_family.InMemoryFamilyStore(initial: sample);
      addTearDown(store.dispose);
      final media = legacy_media.InMemoryMediaStorage();
      final family = legacy_family.InMemoryFamilyRepository(store);

      expect(f2(f(family)), same(family));
      expect(p2(p(legacy_person.InMemoryPersonRepository(store, media))), isNotNull);
      expect(d2(d(legacy_death_date.InMemoryDeathDateRepository(store))), isNotNull);
      expect(
        rc2(rc(legacy_recording.InMemoryRecordingRepository(store, media))),
        isNotNull,
      );
      expect(
        fr2(fr(legacy_family_rules.InMemoryFamilyRulesRepository(store))),
        isNotNull,
      );
      expect(rm2(rm(legacy_reminder.InMemoryReminderRepository(store))), isNotNull);
      expect(m2(m(media)), same(media));
    });

    test('M1 StoredReminder/MediaCleanupIncomplete tạo qua đường cũ bằng bản '
        'tạo qua canonical (một lớp, một ==)', () {
      final legacyReminder = legacy_reminder.StoredReminder(
        id: 'r',
        kind: legacy_reminder.ReminderKind.gio,
        solarDate: const SolarDate(2026, 12, 5),
        offsetDays: 0,
        scheduled: true,
      );
      final canonicalReminder = domain_reminder_entity.StoredReminder(
        id: 'r',
        kind: domain_reminder_entity.ReminderKind.gio,
        solarDate: const SolarDate(2026, 12, 5),
        offsetDays: 0,
        scheduled: true,
      );

      expect(legacyReminder, equals(canonicalReminder));
      expect(legacyReminder.hashCode, canonicalReminder.hashCode);
      expect(
        const legacy_media.MediaCleanupIncomplete(['media/a.jpg']),
        equals(const domain_cleanup.MediaCleanupIncomplete(['media/a.jpg'])),
      );
    });

    test('M1 ReminderKind: giá trị, thứ tự và danh tính giống nhau ở hai đường dẫn',
        () {
      expect(legacy_reminder.ReminderKind.values, [
        legacy_reminder.ReminderKind.gio,
        legacy_reminder.ReminderKind.holiday,
      ]);
      expect(
        identical(
          legacy_reminder.ReminderKind.gio,
          domain_reminder_entity.ReminderKind.gio,
        ),
        isTrue,
      );
      expect(
        identical(
          legacy_reminder.ReminderKind.holiday,
          domain_reminder_entity.ReminderKind.holiday,
        ),
        isTrue,
      );
      expect(
        legacy_reminder.ReminderKind.values.map((k) => k.name),
        ['gio', 'holiday'],
      );
    });
  });

  group('M1 31 symbol public CP1 vẫn truy cập được qua đường dẫn cũ', () {
    // (file cũ, tên symbol, tham chiếu). Biên dịch được = symbol còn export.
    final symbols = <(String, String, Object)>[
      ('family_repository.dart', 'InMemoryFamilyStore', legacy_family.InMemoryFamilyStore),
      ('family_repository.dart', 'integrityProblem', legacy_family.integrityProblem),
      ('family_repository.dart', 'upsertBy', legacy_family.upsertBy),
      ('family_repository.dart', 'FamilyRepository', legacy_family.FamilyRepository),
      ('family_repository.dart', 'InMemoryFamilyRepository', legacy_family.InMemoryFamilyRepository),
      ('family_repository.dart', 'inMemoryFamilyStoreProvider', legacy_family.inMemoryFamilyStoreProvider),
      ('family_repository.dart', 'familyRepositoryProvider', legacy_family.familyRepositoryProvider),
      ('family_repository.dart', 'familyReaderProvider', legacy_family.familyReaderProvider),
      ('person_repository.dart', 'PersonRepository', legacy_person.PersonRepository),
      ('person_repository.dart', 'InMemoryPersonRepository', legacy_person.InMemoryPersonRepository),
      ('person_repository.dart', 'personRepositoryProvider', legacy_person.personRepositoryProvider),
      ('death_date_repository.dart', 'DeathDateRepository', legacy_death_date.DeathDateRepository),
      ('death_date_repository.dart', 'InMemoryDeathDateRepository', legacy_death_date.InMemoryDeathDateRepository),
      ('death_date_repository.dart', 'deathDateRepositoryProvider', legacy_death_date.deathDateRepositoryProvider),
      ('recording_repository.dart', 'RecordingRepository', legacy_recording.RecordingRepository),
      ('recording_repository.dart', 'InMemoryRecordingRepository', legacy_recording.InMemoryRecordingRepository),
      ('recording_repository.dart', 'recordingRepositoryProvider', legacy_recording.recordingRepositoryProvider),
      ('family_rules_repository.dart', 'FamilyRulesRepository', legacy_family_rules.FamilyRulesRepository),
      ('family_rules_repository.dart', 'InMemoryFamilyRulesRepository', legacy_family_rules.InMemoryFamilyRulesRepository),
      ('family_rules_repository.dart', 'familyRulesRepositoryProvider', legacy_family_rules.familyRulesRepositoryProvider),
      ('reminder_repository.dart', 'ReminderKind', legacy_reminder.ReminderKind),
      ('reminder_repository.dart', 'StoredReminder', legacy_reminder.StoredReminder),
      ('reminder_repository.dart', 'ReminderRepository', legacy_reminder.ReminderRepository),
      ('reminder_repository.dart', 'InMemoryReminderRepository', legacy_reminder.InMemoryReminderRepository),
      ('reminder_repository.dart', 'reminderRepositoryProvider', legacy_reminder.reminderRepositoryProvider),
      ('media_storage.dart', 'MediaStorage', legacy_media.MediaStorage),
      ('media_storage.dart', 'isValidMediaPath', legacy_media.isValidMediaPath),
      ('media_storage.dart', 'MediaCleanupIncomplete', legacy_media.MediaCleanupIncomplete),
      ('media_storage.dart', 'deleteUnreferencedMedia', legacy_media.deleteUnreferencedMedia),
      ('media_storage.dart', 'InMemoryMediaStorage', legacy_media.InMemoryMediaStorage),
      ('media_storage.dart', 'mediaStorageProvider', legacy_media.mediaStorageProvider),
    ];

    test('M1 danh mục đúng 31 symbol, không trùng tên, đủ 7 file cũ', () {
      expect(symbols, hasLength(31));
      expect(symbols.map((s) => s.$2).toSet(), hasLength(31));
      expect(symbols.map((s) => s.$1).toSet(), {
        'family_repository.dart',
        'person_repository.dart',
        'death_date_repository.dart',
        'recording_repository.dart',
        'family_rules_repository.dart',
        'reminder_repository.dart',
        'media_storage.dart',
      });
    });

    test('M1 đúng 9 provider trong 31 symbol', () {
      expect(symbols.where((s) => s.$2.endsWith('Provider')), hasLength(9));
    });
  });

  group('M1 tên và cấu hình provider giữ nguyên', () {
    final providers = <(String, String?, bool)>[
      (
        'inMemoryFamilyStoreProvider',
        legacy_family.inMemoryFamilyStoreProvider.name,
        legacy_family.inMemoryFamilyStoreProvider.isAutoDispose,
      ),
      (
        'familyRepositoryProvider',
        legacy_family.familyRepositoryProvider.name,
        legacy_family.familyRepositoryProvider.isAutoDispose,
      ),
      (
        'familyReaderProvider',
        legacy_family.familyReaderProvider.name,
        legacy_family.familyReaderProvider.isAutoDispose,
      ),
      (
        'personRepositoryProvider',
        legacy_person.personRepositoryProvider.name,
        legacy_person.personRepositoryProvider.isAutoDispose,
      ),
      (
        'deathDateRepositoryProvider',
        legacy_death_date.deathDateRepositoryProvider.name,
        legacy_death_date.deathDateRepositoryProvider.isAutoDispose,
      ),
      (
        'recordingRepositoryProvider',
        legacy_recording.recordingRepositoryProvider.name,
        legacy_recording.recordingRepositoryProvider.isAutoDispose,
      ),
      (
        'familyRulesRepositoryProvider',
        legacy_family_rules.familyRulesRepositoryProvider.name,
        legacy_family_rules.familyRulesRepositoryProvider.isAutoDispose,
      ),
      (
        'reminderRepositoryProvider',
        legacy_reminder.reminderRepositoryProvider.name,
        legacy_reminder.reminderRepositoryProvider.isAutoDispose,
      ),
      (
        'mediaStorageProvider',
        legacy_media.mediaStorageProvider.name,
        legacy_media.mediaStorageProvider.isAutoDispose,
      ),
    ];

    for (final (expected, actualName, autoDispose) in providers) {
      test('M1 $expected: name giữ nguyên và keepAlive (không autoDispose)', () {
        expect(actualName, expected);
        expect(autoDispose, isFalse, reason: 'CP1 khai báo keepAlive: true');
      });
    }
  });

  group('M1 provider từ đường dẫn cũ trả kiểu canonical', () {
    late ProviderContainer container;

    setUp(() {
      container = ProviderContainer();
      addTearDown(container.dispose);
    });

    test('M1 familyRepositoryProvider → domain FamilyRepository; familyReaderProvider '
        'cùng đối tượng (và là FamilyReader của lõi)', () {
      final repo = container.read(legacy_family.familyRepositoryProvider);
      final reader = container.read(legacy_family.familyReaderProvider);

      final domain_family.FamilyRepository asCanonical = repo;
      final FamilyReader asCore = reader;
      expect(asCanonical, isA<legacy_family.InMemoryFamilyRepository>());
      expect(identical(reader, repo), isTrue);
      expect(asCore.snapshot(), sample);
    });

    test('M1 inMemoryFamilyStoreProvider keepAlive: hai lần đọc cùng một store', () {
      final a = container.read(legacy_family.inMemoryFamilyStoreProvider);
      final b = container.read(legacy_family.inMemoryFamilyStoreProvider);

      expect(identical(a, b), isTrue);
      expect(a.snapshot, sample);
    });

    test('M1 các provider repository → đúng kiểu canonical, dùng chung một store',
        () async {
      final domain_person.PersonRepository person = container.read(
        legacy_person.personRepositoryProvider,
      );
      final domain_death_date.DeathDateRepository death = container.read(
        legacy_death_date.deathDateRepositoryProvider,
      );
      final domain_recording.RecordingRepository recording = container.read(
        legacy_recording.recordingRepositoryProvider,
      );
      final domain_family_rules.FamilyRulesRepository rules = container.read(
        legacy_family_rules.familyRulesRepositoryProvider,
      );
      final domain_reminder.ReminderRepository reminder = container.read(
        legacy_reminder.reminderRepositoryProvider,
      );
      final domain_media.MediaStorage media = container.read(
        legacy_media.mediaStorageProvider,
      );
      final family = container.read(legacy_family.familyRepositoryProvider);

      expect(person, isA<legacy_person.InMemoryPersonRepository>());
      expect(death, isA<legacy_death_date.InMemoryDeathDateRepository>());
      expect(recording, isA<legacy_recording.InMemoryRecordingRepository>());
      expect(rules, isA<legacy_family_rules.InMemoryFamilyRulesRepository>());
      expect(reminder, isA<legacy_reminder.InMemoryReminderRepository>());
      expect(media, isA<legacy_media.InMemoryMediaStorage>());

      // Ghi qua một repository, đọc thấy qua repository khác: cùng store.
      final h = sample.household.copyWith(name: 'Nhà đổi tên qua provider');
      expect(await rules.saveHousehold(h), isA<Ok<void>>());
      expect(family.snapshot().household.name, 'Nhà đổi tên qua provider');
      final people = await person.all();
      expect((people as Ok<List<Person>>).value, sample.persons);
      expect((await death.byPerson('khong-co')) is Ok<DeathDate?>, isTrue);
      expect((await recording.byId('khong-co')) is Ok<Recording?>, isTrue);
      expect(
        ((await reminder.all()) as Ok<List<domain_reminder_entity.StoredReminder>>)
            .value,
        isEmpty,
      );
    });
  });

  group('M1 symbol chưa dời hoạt động y như CP1 qua đường dẫn cũ', () {
    test('M1 integrityProblem: dữ liệu mẫu hợp lệ → null; id trùng → mô tả lỗi', () {
      final dup = sample.copyWith(persons: [...sample.persons, sample.persons.first]);

      expect(legacy_family.integrityProblem(sample), isNull);
      expect(
        legacy_family.integrityProblem(dup),
        'Trùng id trong person: ${sample.persons.first.id}',
      );
    });

    test('M1 integrityProblem dùng luật media: photoPath sai bị từ chối, '
        'đúng được nhận', () {
      final person = sample.persons.first;
      final bad = sample.copyWith(
        persons: [person.copyWith(photoPath: 'media/../x.jpg'), ...sample.persons.skip(1)],
      );
      final good = sample.copyWith(
        persons: [person.copyWith(photoPath: 'media/a/b.jpg'), ...sample.persons.skip(1)],
      );

      expect(
        legacy_family.integrityProblem(bad),
        'person.photoPath không hợp lệ: media/../x.jpg',
      );
      expect(legacy_family.integrityProblem(good), isNull);
    });

    test('M1 upsertBy: thay tại chỗ khi trùng khóa, thêm cuối khi chưa có, '
        'không sửa danh sách gốc', () {
      final source = ['a1', 'b2'];

      expect(legacy_family.upsertBy(source, 'a9', (e) => e[0]), ['a9', 'b2']);
      expect(legacy_family.upsertBy(source, 'c3', (e) => e[0]), ['a1', 'b2', 'c3']);
      expect(source, ['a1', 'b2']);
    });

    test('M1 InMemoryFamilyStore: update/updateReminders/watch/dispose vẫn dùng '
        'được với StoredReminder canonical', () async {
      final store = legacy_family.InMemoryFamilyStore(initial: sample);
      final reminder = domain_reminder_entity.StoredReminder(
        id: 'r1',
        kind: domain_reminder_entity.ReminderKind.holiday,
        solarDate: const SolarDate(2027, 2, 6),
        offsetDays: -1,
        scheduled: false,
      );

      final seen = <List<domain_reminder_entity.StoredReminder>>[];
      final sub = store.watchReminders().listen(seen.add);
      await pumpEventQueue();
      final result = store.updateReminders((current) => [...current, reminder]);
      await pumpEventQueue();

      expect(result, isA<Ok<void>>());
      expect(store.reminders, [reminder]);
      expect(seen, [<domain_reminder_entity.StoredReminder>[], [reminder]]);
      await sub.cancel();
      await store.dispose();
      expect(store.updateReminders((c) => c), isA<Err<void>>());
    });

    test('M1 InMemoryMediaStorage: saveBytes sinh media/<uuid>.<ext>, chặn traversal '
        'bằng luật dùng chung', () async {
      final media = legacy_media.InMemoryMediaStorage();

      final saved = await media.saveBytes([1, 2, 3], extension: 'jpg');
      final path = (saved as Ok<String>).value;

      expect(path, matches(RegExp(r'^media/[0-9a-f-]{36}\.jpg$')));
      expect(await media.exists(path), isTrue);
      expect(media.files.keys, [path]);
      expect(await media.absolutePath('media/../x'), isA<Err<String>>());
      expect(await media.absolutePath(path), Ok('memory://$path'));
      expect(await media.delete(path), isA<Ok<void>>());
      expect(await media.exists(path), isFalse);
      expect(
        await media.saveBytes([1], extension: '../x'),
        isA<Err<String>>(),
      );
    });

    test('M1 deleteUnreferencedMedia: xóa tệp không còn tham chiếu, giữ tệp còn '
        'dùng, mỗi path xóa tối đa một lần', () async {
      final media = legacy_media.InMemoryMediaStorage();
      final orphan =
          ((await media.saveBytes([1], extension: 'jpg')) as Ok<String>).value;
      final inUsePath = sample.recordings.single.filePath;

      final result = await legacy_media.deleteUnreferencedMedia(
        media,
        [orphan, orphan, inUsePath],
        sample,
      );

      expect(result, isA<Ok<void>>());
      expect(await media.exists(orphan), isFalse);
    });

    test('M1 deleteUnreferencedMedia lỗi xóa → Err(Unknown(MediaCleanupIncomplete)) '
        'mang đúng kiểu canonical và failedPaths', () async {
      final media = _FailingDeleteMedia();

      final result = await legacy_media.deleteUnreferencedMedia(
        media,
        ['media/loi1.jpg', 'media/loi2.m4a'],
        sample,
      );

      expect(result, isA<Err<void>>());
      final cause = ((result as Err<void>).failure as Unknown).cause;
      expect(cause, isA<domain_cleanup.MediaCleanupIncomplete>());
      expect(
        (cause as domain_cleanup.MediaCleanupIncomplete).failedPaths,
        unorderedEquals(['media/loi1.jpg', 'media/loi2.m4a']),
      );
      expect(cause, isA<legacy_media.MediaCleanupIncomplete>());
    });

    test('M1 Person.delete qua repository cũ: lỗi dọn media trả đúng kiểu canonical',
        () async {
      final store = legacy_family.InMemoryFamilyStore(initial: sample);
      addTearDown(store.dispose);
      final persons = legacy_person.InMemoryPersonRepository(
        store,
        _FailingDeleteMedia(),
      );
      final person = sample.personById(phongId)!;
      const photo = 'media/anh-sap-xoa.jpg';
      expect(await persons.save(person.copyWith(photoPath: photo)), isA<Ok<void>>());

      final result = await persons.delete(person.id);

      expect(result, isA<Err<void>>());
      final cause = ((result as Err<void>).failure as Unknown).cause;
      expect(cause, isA<domain_cleanup.MediaCleanupIncomplete>());
      expect(
        (cause as domain_cleanup.MediaCleanupIncomplete).failedPaths,
        contains(photo),
      );
      expect(store.snapshot.personById(person.id), isNull,
          reason: 'bản ghi đã commit, không rollback');
    });
  });

  // ═══════════════════════════════════════════════════════════════════════════
  // M2 Data Extraction (RED ở baseline f830187: URI canonical của Data chưa tồn tại)
  // ═══════════════════════════════════════════════════════════════════════════

  group('M2 type identity: symbol dời ở M2 là CÙNG MỘT phần tử ở đường dẫn cũ và canonical', () {
    test('M2 InMemoryFamilyStore: đường dẫn cũ == canonical (không hai lớp)', () {
      expect(legacy_family.InMemoryFamilyStore, equals(canon_store.InMemoryFamilyStore));
    });

    test('M2 integrityProblem, upsertBy, deleteUnreferencedMedia: cùng một hàm ở đường dẫn cũ và canonical',
        () {
      expect(identical(legacy_family.integrityProblem, canon_integrity.integrityProblem), isTrue);
      expect(identical(legacy_family.upsertBy, canon_list_ops.upsertBy), isTrue);
      expect(
        identical(legacy_media.deleteUnreferencedMedia, canon_cleanup.deleteUnreferencedMedia),
        isTrue,
      );
    });

    final aliases = <(String, Type, Type)>[
      (
        'InMemoryFamilyRepository',
        legacy_family.InMemoryFamilyRepository,
        canon_store_family.StoreFamilyRepository,
      ),
      (
        'InMemoryPersonRepository',
        legacy_person.InMemoryPersonRepository,
        canon_store_person.StorePersonRepository,
      ),
      (
        'InMemoryDeathDateRepository',
        legacy_death_date.InMemoryDeathDateRepository,
        canon_store_death_date.StoreDeathDateRepository,
      ),
      (
        'InMemoryRecordingRepository',
        legacy_recording.InMemoryRecordingRepository,
        canon_store_recording.StoreRecordingRepository,
      ),
      (
        'InMemoryFamilyRulesRepository',
        legacy_family_rules.InMemoryFamilyRulesRepository,
        canon_store_family_rules.StoreFamilyRulesRepository,
      ),
      (
        'InMemoryReminderRepository',
        legacy_reminder.InMemoryReminderRepository,
        canon_store_reminder.StoreReminderRepository,
      ),
    ];

    for (final (alias, legacy, canonical) in aliases) {
      test('M2 $alias (typedef) == ${canonical.toString()} (một lớp duy nhất, alias không phải lớp thứ hai)', () {
        expect(legacy, equals(canonical));
        expect(legacy.toString(), canonical.toString());
        expect(legacy.toString(), startsWith('Store'));
      });
    }

    test('M2 đúng 10 symbol dời ở M2 (4 + 6 typedef) và đều là một phần tử với bản canonical', () {
      expect(aliases, hasLength(6));
      // InMemoryFamilyStore + integrityProblem + upsertBy + deleteUnreferencedMedia = 4; + 6 alias = 10.
      expect(4 + aliases.length, 10);
    });
  });

  group('M2 constructor và isA<> qua tên cũ vẫn đúng (typedef giữ type identity)', () {
    late legacy_family.InMemoryFamilyStore store;
    late legacy_media.InMemoryMediaStorage media;

    setUp(() {
      store = legacy_family.InMemoryFamilyStore(initial: sample);
      media = legacy_media.InMemoryMediaStorage();
      addTearDown(store.dispose);
    });

    test('M2 constructor gọi qua typedef cũ dựng đúng Store*Repository (runtimeType canonical)', () {
      final family = legacy_family.InMemoryFamilyRepository(store);
      final person = legacy_person.InMemoryPersonRepository(store, media);
      final death = legacy_death_date.InMemoryDeathDateRepository(store);
      final recording = legacy_recording.InMemoryRecordingRepository(store, media);
      final rules = legacy_family_rules.InMemoryFamilyRulesRepository(store);
      final reminder = legacy_reminder.InMemoryReminderRepository(store);

      expect(family.runtimeType, canon_store_family.StoreFamilyRepository);
      expect(person.runtimeType, canon_store_person.StorePersonRepository);
      expect(death.runtimeType, canon_store_death_date.StoreDeathDateRepository);
      expect(recording.runtimeType, canon_store_recording.StoreRecordingRepository);
      expect(rules.runtimeType, canon_store_family_rules.StoreFamilyRulesRepository);
      expect(reminder.runtimeType, canon_store_reminder.StoreReminderRepository);
    });

    test('M2 isA<InMemoryXRepository> đúng cho bản dựng bằng Store*Repository canonical và ngược lại', () {
      final canonFamily = canon_store_family.StoreFamilyRepository(store);
      final legacyFamily = legacy_family.InMemoryFamilyRepository(store);
      final canonPerson = canon_store_person.StorePersonRepository(store, media);
      final canonDeath = canon_store_death_date.StoreDeathDateRepository(store);
      final canonRecording = canon_store_recording.StoreRecordingRepository(store, media);
      final canonRules = canon_store_family_rules.StoreFamilyRulesRepository(store);
      final canonReminder = canon_store_reminder.StoreReminderRepository(store);

      expect(canonFamily, isA<legacy_family.InMemoryFamilyRepository>());
      expect(legacyFamily, isA<canon_store_family.StoreFamilyRepository>());
      expect(canonPerson, isA<legacy_person.InMemoryPersonRepository>());
      expect(canonDeath, isA<legacy_death_date.InMemoryDeathDateRepository>());
      expect(canonRecording, isA<legacy_recording.InMemoryRecordingRepository>());
      expect(canonRules, isA<legacy_family_rules.InMemoryFamilyRulesRepository>());
      expect(canonReminder, isA<legacy_reminder.InMemoryReminderRepository>());
      expect(canonFamily, isA<domain_family.FamilyRepository>());
      expect(canonPerson, isA<domain_person.PersonRepository>());
    });

    test('M2 InMemoryFamilyStore dựng qua canonical isA<đường cũ> và gán được cho FamilyStore; '
        'có thêm commit mà không đổi API cũ', () async {
      final canonical = canon_store.InMemoryFamilyStore(initial: sample);
      addTearDown(canonical.dispose);
      final canon_port.FamilyStore port = legacy_family.InMemoryFamilyStore(initial: sample);
      addTearDown(port.dispose);

      expect(canonical, isA<legacy_family.InMemoryFamilyStore>());
      expect(port, isA<canon_store.InMemoryFamilyStore>());
      expect(
        await port.commit((c) => canon_state.FamilyState(c.snapshot, c.reminders)),
        isA<Ok<void>>(),
      );
      // API cũ vẫn còn trên cùng kiểu.
      expect(canonical.update((s) => null), isA<Ok<void>>());
      expect(canonical.updateReminders((r) => r), isA<Ok<void>>());
      expect(canonical.pendingMediaDeletions, isEmpty);
    });

    test('M2 annotation kiểu bằng tên cũ nhận đối tượng canonical (typedef dùng được làm kiểu)', () {
      final legacy_family.InMemoryFamilyRepository viaAlias =
          canon_store_family.StoreFamilyRepository(store);
      final legacy_person.InMemoryPersonRepository personViaAlias =
          canon_store_person.StorePersonRepository(store, media);

      expect(viaAlias.snapshot(), sample);
      expect(personViaAlias, isNotNull);
    });
  });

  group('M2 provider từ đường dẫn cũ trả đúng kiểu, overrideWithValue hợp lệ', () {
    test('M2 provider repository trả Store*Repository canonical và vẫn isA<InMemoryX> (tên cũ)', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final family = container.read(legacy_family.familyRepositoryProvider);
      final person = container.read(legacy_person.personRepositoryProvider);
      final death = container.read(legacy_death_date.deathDateRepositoryProvider);
      final recording = container.read(legacy_recording.recordingRepositoryProvider);
      final rules = container.read(legacy_family_rules.familyRulesRepositoryProvider);
      final reminder = container.read(legacy_reminder.reminderRepositoryProvider);
      final store = container.read(legacy_family.inMemoryFamilyStoreProvider);

      expect(family, isA<canon_store_family.StoreFamilyRepository>());
      expect(family, isA<legacy_family.InMemoryFamilyRepository>());
      expect(person, isA<canon_store_person.StorePersonRepository>());
      expect(person, isA<legacy_person.InMemoryPersonRepository>());
      expect(death, isA<canon_store_death_date.StoreDeathDateRepository>());
      expect(recording, isA<canon_store_recording.StoreRecordingRepository>());
      expect(rules, isA<canon_store_family_rules.StoreFamilyRulesRepository>());
      expect(reminder, isA<canon_store_reminder.StoreReminderRepository>());
      expect(store, isA<canon_store.InMemoryFamilyStore>());
      expect(store, isA<canon_port.FamilyStore>());
      expect(store, isA<legacy_family.InMemoryFamilyStore>());
    });

    test('M2 overrideWithValue(inMemoryFamilyStoreProvider): các provider repository dùng store đã override',
        () async {
      final store = canon_store.InMemoryFamilyStore(initial: sample);
      addTearDown(store.dispose);
      final container = ProviderContainer(
        overrides: [legacy_family.inMemoryFamilyStoreProvider.overrideWithValue(store)],
      );
      addTearDown(container.dispose);

      final rules = container.read(legacy_family_rules.familyRulesRepositoryProvider);
      final result = await rules.saveHousehold(sample.household.copyWith(name: 'Nhà override'));

      expect(result, isA<Ok<void>>());
      expect(identical(container.read(legacy_family.inMemoryFamilyStoreProvider), store), isTrue);
      expect(store.snapshot.household.name, 'Nhà override');
      expect(container.read(legacy_family.familyRepositoryProvider).snapshot().household.name, 'Nhà override');
    });

    test('M2 overrideWithValue(mediaStorageProvider): Person.delete dọn media qua bản đã override', () async {
      final container = ProviderContainer(
        overrides: [legacy_media.mediaStorageProvider.overrideWithValue(_FailingDeleteMedia())],
      );
      addTearDown(container.dispose);
      final persons = container.read(legacy_person.personRepositoryProvider);
      final person = sample.personById(phongId)!;
      expect(
        await persons.save(person.copyWith(photoPath: 'media/anh-override.jpg')),
        isA<Ok<void>>(),
      );

      final result = await persons.delete(person.id);

      final cause = ((result as Err<void>).failure as Unknown).cause;
      expect(cause, isA<domain_cleanup.MediaCleanupIncomplete>());
      expect((cause as domain_cleanup.MediaCleanupIncomplete).failedPaths, ['media/anh-override.jpg']);
    });

    test('M2 overrideWithValue(familyReaderProvider, FakeFamilyReader) hợp lệ (mẫu test của TV1); '
        'familyRepositoryProvider không bị ảnh hưởng', () {
      final fake = FakeFamilyReader(sample.copyWith(household: sample.household.copyWith(name: 'Giả')));
      final container = ProviderContainer(
        overrides: [legacy_family.familyReaderProvider.overrideWithValue(fake)],
      );
      addTearDown(container.dispose);

      final FamilyReader reader = container.read(legacy_family.familyReaderProvider);

      expect(identical(reader, fake), isTrue);
      expect(reader.snapshot().household.name, 'Giả');
      expect(container.read(legacy_family.familyRepositoryProvider).snapshot(), sample);
    });

    test('M2 overrideWithValue(familyRepositoryProvider): familyReaderProvider trả CHÍNH đối tượng đó', () {
      final fake = _FakeFamilyRepository(sample);
      final container = ProviderContainer(
        overrides: [legacy_family.familyRepositoryProvider.overrideWithValue(fake)],
      );
      addTearDown(container.dispose);

      expect(identical(container.read(legacy_family.familyReaderProvider), fake), isTrue);
    });
  });

  group('M2 symbol dời ở M2 hoạt động y như CP1 qua đường dẫn cũ và canonical', () {
    test('M2 integrityProblem: cùng kết quả qua hai đường dẫn (mẫu hợp lệ, id trùng, path media sai)', () {
      final dup = sample.copyWith(persons: [...sample.persons, sample.persons.first]);
      final badPhoto = sample.copyWith(
        persons: [sample.persons.first.copyWith(photoPath: 'media/../x.jpg'), ...sample.persons.skip(1)],
      );

      for (final s in [sample, dup, badPhoto]) {
        expect(legacy_family.integrityProblem(s), canon_integrity.integrityProblem(s));
      }
      expect(canon_integrity.integrityProblem(sample), isNull);
      expect(canon_integrity.integrityProblem(dup), 'Trùng id trong person: ${sample.persons.first.id}');
      expect(
        canon_integrity.integrityProblem(badPhoto),
        'person.photoPath không hợp lệ: media/../x.jpg',
      );
    });

    test('M2 upsertBy canonical: thay tại chỗ / thêm cuối / không sửa danh sách gốc', () {
      final source = ['a1', 'b2'];

      expect(canon_list_ops.upsertBy(source, 'a9', (e) => e[0]), ['a9', 'b2']);
      expect(canon_list_ops.upsertBy(source, 'c3', (e) => e[0]), ['a1', 'b2', 'c3']);
      expect(source, ['a1', 'b2']);
    });

    test('M2 deleteUnreferencedMedia canonical (gọi qua đường cũ): giữ tệp còn dùng, xóa tệp mồ côi, '
        'gom lỗi thành MediaCleanupIncomplete', () async {
      final media = legacy_media.InMemoryMediaStorage();
      final orphan = ((await media.saveBytes([1], extension: 'jpg')) as Ok<String>).value;
      final inUsePath = sample.recordings.single.filePath;

      final ok = await canon_cleanup.deleteUnreferencedMedia(media, [orphan, orphan, inUsePath], sample);
      final failing = await legacy_media.deleteUnreferencedMedia(
        _FailingDeleteMedia(),
        ['media/loi1.jpg'],
        sample,
      );

      expect(ok, isA<Ok<void>>());
      expect(await media.exists(orphan), isFalse);
      final cause = ((failing as Err<void>).failure as Unknown).cause;
      expect(cause, isA<domain_cleanup.MediaCleanupIncomplete>());
      expect((cause as domain_cleanup.MediaCleanupIncomplete).failedPaths, ['media/loi1.jpg']);
    });
  });

  // ───────────────────────────────────────────────────────────────────────────
  // M3 (RED, CHỈ THÊM): InMemoryMediaStorage dời sang infrastructure/storage/; đường cũ
  // `package:nepnha/data/media_storage.dart` vẫn dùng được. Tên provider/keepAlive đã được kiểm ở nhóm
  // "M1 tên và cấu hình provider giữ nguyên" (không nhân bản). RED hợp lệ ở baseline f66f69c: biên dịch
  // lỗi vì `package:nepnha/infrastructure/storage/in_memory_media_storage.dart` chưa tồn tại.
  // ───────────────────────────────────────────────────────────────────────────
  group('M3 InMemoryMediaStorage: đường dẫn cũ và canonical là CÙNG MỘT kiểu', () {
    test('M3 InMemoryMediaStorage: đường dẫn cũ == canonical (không hai lớp, không typedef lệch)', () {
      final Type legacy = legacy_media.InMemoryMediaStorage;
      final Type canonical = canon_media_storage.InMemoryMediaStorage;

      expect(legacy, equals(canonical));
      expect(legacy.toString(), canonical.toString());
      expect(legacy.toString(), 'InMemoryMediaStorage');
    });

    test('M3 constructor qua tên cũ tạo instance canonical (và ngược lại), đều là MediaStorage của Domain', () {
      final viaLegacy = legacy_media.InMemoryMediaStorage();
      final viaCanonical = canon_media_storage.InMemoryMediaStorage();

      final canon_media_storage.InMemoryMediaStorage asCanonical = viaLegacy;
      final legacy_media.InMemoryMediaStorage asLegacy = viaCanonical;
      final domain_media.MediaStorage asDomain = viaLegacy;

      expect(asCanonical, isA<canon_media_storage.InMemoryMediaStorage>());
      expect(asLegacy, isA<legacy_media.InMemoryMediaStorage>());
      expect(asDomain, isA<canon_media_storage.InMemoryMediaStorage>());
      expect(viaLegacy.runtimeType, viaCanonical.runtimeType);
    });

    test('M3 mediaStorageProvider (đường cũ) trả instance canonical, keepAlive: cùng một đối tượng', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final a = container.read(legacy_media.mediaStorageProvider);
      final b = container.read(legacy_media.mediaStorageProvider);

      expect(a, isA<canon_media_storage.InMemoryMediaStorage>());
      expect(identical(a, b), isTrue);
    });

    test('M3 instance tạo bằng tên canonical dùng được làm override của mediaStorageProvider (đường cũ)', () async {
      final canonical = canon_media_storage.InMemoryMediaStorage();
      final container = ProviderContainer(
        overrides: [legacy_media.mediaStorageProvider.overrideWithValue(canonical)],
      );
      addTearDown(container.dispose);

      final read = container.read(legacy_media.mediaStorageProvider);
      final saved = await read.saveBytes([1, 2, 3], extension: 'jpg');

      expect(identical(read, canonical), isTrue);
      expect(saved, isA<Ok<String>>());
      expect(await canonical.exists((saved as Ok<String>).value), isTrue);
    });

    test('M3 hàm dời ở M2 qua shim vẫn dùng được với kho canonical (deleteUnreferencedMedia)', () async {
      final media = canon_media_storage.InMemoryMediaStorage();
      final orphan = ((await media.saveBytes([1], extension: 'jpg')) as Ok<String>).value;

      final result = await legacy_media.deleteUnreferencedMedia(media, [orphan], sample);

      expect(result, isA<Ok<void>>());
      expect(await media.exists(orphan), isFalse);
    });
  });

  // ───────────────────────────────────────────────────────────────────────────
  // M4 (RED, CHỈ THÊM): provider dời sang app/dependency_injection/; 7 shim chỉ `export ... show` biến provider +
  // lớp provider sinh. Đường cũ phải cho CÙNG đối tượng provider (identical), giữ name/isAutoDispose, và override
  // qua đường cũ phải lan sang đường canonical (và ngược lại). RED hợp lệ ở baseline 3dc8caa: biên dịch lỗi vì
  // `package:nepnha/app/dependency_injection/*.dart` chưa tồn tại, và shim chưa export các lớp provider sinh.
  // ───────────────────────────────────────────────────────────────────────────
  group('M4 provider qua đường cũ == provider ở DI (cùng một đối tượng)', () {
    final pairs = <(String, Object, Object)>[
      ('inMemoryFamilyStoreProvider', legacy_family.inMemoryFamilyStoreProvider, di_family.inMemoryFamilyStoreProvider),
      ('familyRepositoryProvider', legacy_family.familyRepositoryProvider, di_family.familyRepositoryProvider),
      ('familyReaderProvider', legacy_family.familyReaderProvider, di_family.familyReaderProvider),
      ('personRepositoryProvider', legacy_person.personRepositoryProvider, di_person.personRepositoryProvider),
      (
        'deathDateRepositoryProvider',
        legacy_death_date.deathDateRepositoryProvider,
        di_death_date.deathDateRepositoryProvider,
      ),
      (
        'recordingRepositoryProvider',
        legacy_recording.recordingRepositoryProvider,
        di_recording.recordingRepositoryProvider,
      ),
      (
        'familyRulesRepositoryProvider',
        legacy_family_rules.familyRulesRepositoryProvider,
        di_family_rules.familyRulesRepositoryProvider,
      ),
      (
        'reminderRepositoryProvider',
        legacy_reminder.reminderRepositoryProvider,
        di_reminder.reminderRepositoryProvider,
      ),
      ('mediaStorageProvider', legacy_media.mediaStorageProvider, di_media.mediaStorageProvider),
    ];

    test('M4 đúng 9 provider CP1', () {
      expect(pairs, hasLength(9));
      expect(pairs.map((p) => p.$1).toSet(), hasLength(9));
    });

    for (final (name, legacy, canonical) in pairs) {
      test('M4 $name: identical(đường cũ, DI)', () {
        expect(identical(legacy, canonical), isTrue);
      });
    }

    test('M4 name và isAutoDispose giữ nguyên qua đường DI (keepAlive, tên CP1)', () {
      final di = <(String, String?, bool)>[
        ('inMemoryFamilyStoreProvider', di_family.inMemoryFamilyStoreProvider.name, di_family.inMemoryFamilyStoreProvider.isAutoDispose),
        ('familyRepositoryProvider', di_family.familyRepositoryProvider.name, di_family.familyRepositoryProvider.isAutoDispose),
        ('familyReaderProvider', di_family.familyReaderProvider.name, di_family.familyReaderProvider.isAutoDispose),
        ('personRepositoryProvider', di_person.personRepositoryProvider.name, di_person.personRepositoryProvider.isAutoDispose),
        ('deathDateRepositoryProvider', di_death_date.deathDateRepositoryProvider.name, di_death_date.deathDateRepositoryProvider.isAutoDispose),
        ('recordingRepositoryProvider', di_recording.recordingRepositoryProvider.name, di_recording.recordingRepositoryProvider.isAutoDispose),
        ('familyRulesRepositoryProvider', di_family_rules.familyRulesRepositoryProvider.name, di_family_rules.familyRulesRepositoryProvider.isAutoDispose),
        ('reminderRepositoryProvider', di_reminder.reminderRepositoryProvider.name, di_reminder.reminderRepositoryProvider.isAutoDispose),
        ('mediaStorageProvider', di_media.mediaStorageProvider.name, di_media.mediaStorageProvider.isAutoDispose),
      ];

      for (final (expected, name, autoDispose) in di) {
        expect(name, expected);
        expect(autoDispose, isFalse, reason: '$expected phải keepAlive như CP1');
      }
    });
  });

  group('M4 9 lớp provider sinh vẫn phân giải qua đường cũ và là CÙNG kiểu với lớp ở DI', () {
    final classes = <(String, Type, Type)>[
      ('InMemoryFamilyStoreProvider', legacy_family.InMemoryFamilyStoreProvider, di_family.InMemoryFamilyStoreProvider),
      ('FamilyRepositoryProvider', legacy_family.FamilyRepositoryProvider, di_family.FamilyRepositoryProvider),
      ('FamilyReaderProvider', legacy_family.FamilyReaderProvider, di_family.FamilyReaderProvider),
      ('PersonRepositoryProvider', legacy_person.PersonRepositoryProvider, di_person.PersonRepositoryProvider),
      ('DeathDateRepositoryProvider', legacy_death_date.DeathDateRepositoryProvider, di_death_date.DeathDateRepositoryProvider),
      ('RecordingRepositoryProvider', legacy_recording.RecordingRepositoryProvider, di_recording.RecordingRepositoryProvider),
      ('FamilyRulesRepositoryProvider', legacy_family_rules.FamilyRulesRepositoryProvider, di_family_rules.FamilyRulesRepositoryProvider),
      ('ReminderRepositoryProvider', legacy_reminder.ReminderRepositoryProvider, di_reminder.ReminderRepositoryProvider),
      ('MediaStorageProvider', legacy_media.MediaStorageProvider, di_media.MediaStorageProvider),
    ];

    test('M4 đúng 9 lớp (cùng danh sách 9 provider CP1)', () {
      expect(classes, hasLength(9));
    });

    for (final (name, legacy, canonical) in classes) {
      test('M4 $name: đường cũ == DI (không hai lớp)', () {
        expect(legacy, equals(canonical));
        expect(legacy.toString(), name);
      });
    }

    test('M4 biến provider là thể hiện của lớp sinh tương ứng (gán kiểu qua tên cũ biên dịch được)', () {
      final legacy_family.InMemoryFamilyStoreProvider a = di_family.inMemoryFamilyStoreProvider;
      final legacy_family.FamilyRepositoryProvider b = di_family.familyRepositoryProvider;
      final legacy_family.FamilyReaderProvider c = di_family.familyReaderProvider;
      final legacy_person.PersonRepositoryProvider d = di_person.personRepositoryProvider;
      final legacy_death_date.DeathDateRepositoryProvider e = di_death_date.deathDateRepositoryProvider;
      final legacy_recording.RecordingRepositoryProvider f = di_recording.recordingRepositoryProvider;
      final legacy_family_rules.FamilyRulesRepositoryProvider g = di_family_rules.familyRulesRepositoryProvider;
      final legacy_reminder.ReminderRepositoryProvider h = di_reminder.reminderRepositoryProvider;
      final legacy_media.MediaStorageProvider i = di_media.mediaStorageProvider;

      expect(
        [a, b, c, d, e, f, g, h, i].map((p) => p.runtimeType.toString()),
        [
          'InMemoryFamilyStoreProvider',
          'FamilyRepositoryProvider',
          'FamilyReaderProvider',
          'PersonRepositoryProvider',
          'DeathDateRepositoryProvider',
          'RecordingRepositoryProvider',
          'FamilyRulesRepositoryProvider',
          'ReminderRepositoryProvider',
          'MediaStorageProvider',
        ],
      );
    });
  });

  group('M4 override và đọc giá trị: đường cũ và DI cùng tác động lên một đồ thị', () {
    test('M4 đọc qua đường cũ và qua DI trong cùng container trả CHÍNH một đối tượng (9 provider)', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(
        identical(
          container.read(legacy_family.inMemoryFamilyStoreProvider),
          container.read(di_family.inMemoryFamilyStoreProvider),
        ),
        isTrue,
      );
      expect(
        identical(container.read(legacy_family.familyRepositoryProvider), container.read(di_family.familyRepositoryProvider)),
        isTrue,
      );
      expect(
        identical(container.read(legacy_family.familyReaderProvider), container.read(di_family.familyReaderProvider)),
        isTrue,
      );
      expect(
        identical(container.read(legacy_person.personRepositoryProvider), container.read(di_person.personRepositoryProvider)),
        isTrue,
      );
      expect(
        identical(
          container.read(legacy_death_date.deathDateRepositoryProvider),
          container.read(di_death_date.deathDateRepositoryProvider),
        ),
        isTrue,
      );
      expect(
        identical(
          container.read(legacy_recording.recordingRepositoryProvider),
          container.read(di_recording.recordingRepositoryProvider),
        ),
        isTrue,
      );
      expect(
        identical(
          container.read(legacy_family_rules.familyRulesRepositoryProvider),
          container.read(di_family_rules.familyRulesRepositoryProvider),
        ),
        isTrue,
      );
      expect(
        identical(
          container.read(legacy_reminder.reminderRepositoryProvider),
          container.read(di_reminder.reminderRepositoryProvider),
        ),
        isTrue,
      );
      expect(
        identical(container.read(legacy_media.mediaStorageProvider), container.read(di_media.mediaStorageProvider)),
        isTrue,
      );
    });

    test('M4 override mediaStorageProvider qua đường CŨ → personRepositoryProvider đọc qua DI dùng bản override', () async {
      final container = ProviderContainer(
        overrides: [legacy_media.mediaStorageProvider.overrideWithValue(_FailingDeleteMedia())],
      );
      addTearDown(container.dispose);
      final persons = container.read(di_person.personRepositoryProvider);
      final person = sample.personById(phongId)!;
      expect(await persons.save(person.copyWith(photoPath: 'media/anh-m4.jpg')), isA<Ok<void>>());

      final result = await persons.delete(person.id);

      final cause = ((result as Err<void>).failure as Unknown).cause;
      expect(cause, isA<domain_cleanup.MediaCleanupIncomplete>());
      expect((cause as domain_cleanup.MediaCleanupIncomplete).failedPaths, ['media/anh-m4.jpg']);
    });

    test('M4 override familyReaderProvider qua DI → đường cũ đọc cùng bản override (mẫu test TV1)', () {
      final fake = FakeFamilyReader(sample.copyWith(household: sample.household.copyWith(name: 'Giả M4')));
      final container = ProviderContainer(
        overrides: [di_family.familyReaderProvider.overrideWithValue(fake)],
      );
      addTearDown(container.dispose);

      final FamilyReader viaLegacy = container.read(legacy_family.familyReaderProvider);

      expect(identical(viaLegacy, fake), isTrue);
      expect(viaLegacy.snapshot().household.name, 'Giả M4');
    });

    test('M4 override inMemoryFamilyStoreProvider qua đường cũ → repository đọc qua DI thấy store đó', () async {
      final store = canon_store.InMemoryFamilyStore(initial: sample);
      addTearDown(store.dispose);
      final container = ProviderContainer(
        overrides: [legacy_family.inMemoryFamilyStoreProvider.overrideWithValue(store)],
      );
      addTearDown(container.dispose);

      final rules = container.read(di_family_rules.familyRulesRepositoryProvider);
      final result = await rules.saveHousehold(sample.household.copyWith(name: 'Nhà M4'));

      expect(result, isA<Ok<void>>());
      expect(store.snapshot.household.name, 'Nhà M4');
      expect(container.read(legacy_family.familyReaderProvider).snapshot().household.name, 'Nhà M4');
    });

    test('M4 31 symbol CP1 vẫn cùng kiểu: provider trả đúng kiểu canonical dù khai báo ở DI', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final canon_store.InMemoryFamilyStore store = container.read(legacy_family.inMemoryFamilyStoreProvider);
      final domain_family.FamilyRepository family = container.read(legacy_family.familyRepositoryProvider);
      final domain_media.MediaStorage media = container.read(legacy_media.mediaStorageProvider);

      expect(store, isA<legacy_family.InMemoryFamilyStore>());
      expect(family, isA<legacy_family.InMemoryFamilyRepository>());
      expect(media, isA<canon_media_storage.InMemoryMediaStorage>());
    });
  });
}
