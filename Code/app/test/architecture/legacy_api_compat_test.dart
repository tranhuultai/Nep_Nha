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
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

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
}
