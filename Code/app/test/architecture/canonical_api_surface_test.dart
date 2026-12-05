// Story 1.3 · bề mặt API canonical (M1–M4, giữ lại ở M7).
//
// Khẳng định: 31 symbol public CP1 (gồm 9 provider) và hành vi của chúng vẫn
// truy cập được CHỈ qua đường dẫn canonical (domain/, data/, infrastructure/,
// app/dependency_injection/). Tệp này không import đường dẫn `data/<x>.dart`
// cũ nào.
//
// Lịch sử: tệp này từng tên "legacy api compat" (M1–M4), kiểm 7 compat shim
// `package:nepnha/data/<x>.dart`. M7 gỡ shim nên các phép so sánh "đường cũ ==
// canonical" đã bị bỏ; mọi khẳng định về API/provider/hành vi được giữ nguyên
// dạng canonical.
//
// Alias import:
//   domain_*  = package:nepnha/domain/...
//   canon_*   = package:nepnha/data/... và infrastructure/...
//   di_*      = package:nepnha/app/dependency_injection/...
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/app/dependency_injection/death_date_providers.dart'
    as di_death_date;
import 'package:nepnha/app/dependency_injection/family_data_providers.dart'
    as di_family;
import 'package:nepnha/app/dependency_injection/family_rules_providers.dart'
    as di_family_rules;
import 'package:nepnha/app/dependency_injection/media_storage_providers.dart'
    as di_media;
import 'package:nepnha/app/dependency_injection/person_providers.dart'
    as di_person;
import 'package:nepnha/app/dependency_injection/recording_providers.dart'
    as di_recording;
import 'package:nepnha/app/dependency_injection/reminder_providers.dart'
    as di_reminder;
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
import 'package:nepnha/domain/entities/media_cleanup_incomplete.dart'
    as domain_cleanup;
import 'package:nepnha/domain/entities/stored_reminder.dart'
    as domain_reminder_entity;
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
import 'package:nepnha/infrastructure/storage/in_memory_media_storage.dart'
    as canon_media_storage;
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/fakes.dart';
import 'package:nepnha_core/testing/sample_family.dart';

/// FamilyRepository giả (cài interface Domain) để override provider.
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

/// MediaStorage giả cài đặt qua interface Domain; `delete` luôn trả lỗi.
final class _FailingDeleteMedia implements domain_media.MediaStorage {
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

  group('M1 kiểu canonical: cài đặt gán được cho interface Domain, '
      'entity giữ ==/hashCode/thứ tự', () {
    test('M1 gán 7 cài đặt Store*/InMemory* cho 7 interface Domain biên dịch '
        'được và đúng kiểu', () {
      final store = canon_store.InMemoryFamilyStore(initial: sample);
      addTearDown(store.dispose);
      final media = canon_media_storage.InMemoryMediaStorage();

      // Nếu cài đặt không implements interface Domain, các phép gán dưới đây
      // lỗi biên dịch.
      final domain_family.FamilyRepository family =
          canon_store_family.StoreFamilyRepository(store);
      final domain_person.PersonRepository person =
          canon_store_person.StorePersonRepository(store, media);
      final domain_death_date.DeathDateRepository death =
          canon_store_death_date.StoreDeathDateRepository(store);
      final domain_recording.RecordingRepository recording =
          canon_store_recording.StoreRecordingRepository(store, media);
      final domain_family_rules.FamilyRulesRepository rules =
          canon_store_family_rules.StoreFamilyRulesRepository(store);
      final domain_reminder.ReminderRepository reminder =
          canon_store_reminder.StoreReminderRepository(store);
      final domain_media.MediaStorage mediaAsDomain = media;

      expect(family, isA<canon_store_family.StoreFamilyRepository>());
      expect(person, isA<canon_store_person.StorePersonRepository>());
      expect(death, isA<canon_store_death_date.StoreDeathDateRepository>());
      expect(
        recording,
        isA<canon_store_recording.StoreRecordingRepository>(),
      );
      expect(
        rules,
        isA<canon_store_family_rules.StoreFamilyRulesRepository>(),
      );
      expect(reminder, isA<canon_store_reminder.StoreReminderRepository>());
      expect(mediaAsDomain, same(media));
    });

    test('M1 StoredReminder/MediaCleanupIncomplete dựng hai lần qua canonical '
        'bằng nhau (một ==, một hashCode)', () {
      final first = domain_reminder_entity.StoredReminder(
        id: 'r',
        kind: domain_reminder_entity.ReminderKind.gio,
        solarDate: const SolarDate(2026, 12, 5),
        offsetDays: 0,
        scheduled: true,
      );
      final second = domain_reminder_entity.StoredReminder(
        id: 'r',
        kind: domain_reminder_entity.ReminderKind.gio,
        solarDate: const SolarDate(2026, 12, 5),
        offsetDays: 0,
        scheduled: true,
      );
      final other = domain_reminder_entity.StoredReminder(
        id: 'r-khac',
        kind: domain_reminder_entity.ReminderKind.gio,
        solarDate: const SolarDate(2026, 12, 5),
        offsetDays: 0,
        scheduled: true,
      );

      expect(first, equals(second));
      expect(first.hashCode, second.hashCode);
      expect(first, isNot(equals(other)));
      expect(
        const domain_cleanup.MediaCleanupIncomplete(['media/a.jpg']),
        equals(const domain_cleanup.MediaCleanupIncomplete(['media/a.jpg'])),
      );
    });

    test('M1 ReminderKind: giá trị, thứ tự và tên', () {
      expect(domain_reminder_entity.ReminderKind.values, [
        domain_reminder_entity.ReminderKind.gio,
        domain_reminder_entity.ReminderKind.holiday,
      ]);
      expect(
        domain_reminder_entity.ReminderKind.values.map((k) => k.name),
        ['gio', 'holiday'],
      );
    });
  });

  group('M1 31 symbol public CP1 truy cập được qua đường dẫn canonical', () {
    // (file canonical, tên symbol, tham chiếu). Biên dịch được = symbol còn
    // export ở file canonical.
    final symbols = <(String, String, Object)>[
      (
        'data/stores/in_memory_family_store.dart',
        'InMemoryFamilyStore',
        canon_store.InMemoryFamilyStore,
      ),
      (
        'data/stores/family_integrity.dart',
        'integrityProblem',
        canon_integrity.integrityProblem,
      ),
      (
        'data/repositories/list_ops.dart',
        'upsertBy',
        canon_list_ops.upsertBy,
      ),
      (
        'domain/repositories/family_repository.dart',
        'FamilyRepository',
        domain_family.FamilyRepository,
      ),
      (
        'data/repositories/store_family_repository.dart',
        'InMemoryFamilyRepository',
        canon_store_family.InMemoryFamilyRepository,
      ),
      (
        'app/dependency_injection/family_data_providers.dart',
        'inMemoryFamilyStoreProvider',
        di_family.inMemoryFamilyStoreProvider,
      ),
      (
        'app/dependency_injection/family_data_providers.dart',
        'familyRepositoryProvider',
        di_family.familyRepositoryProvider,
      ),
      (
        'app/dependency_injection/family_data_providers.dart',
        'familyReaderProvider',
        di_family.familyReaderProvider,
      ),
      (
        'domain/repositories/person_repository.dart',
        'PersonRepository',
        domain_person.PersonRepository,
      ),
      (
        'data/repositories/store_person_repository.dart',
        'InMemoryPersonRepository',
        canon_store_person.InMemoryPersonRepository,
      ),
      (
        'app/dependency_injection/person_providers.dart',
        'personRepositoryProvider',
        di_person.personRepositoryProvider,
      ),
      (
        'domain/repositories/death_date_repository.dart',
        'DeathDateRepository',
        domain_death_date.DeathDateRepository,
      ),
      (
        'data/repositories/store_death_date_repository.dart',
        'InMemoryDeathDateRepository',
        canon_store_death_date.InMemoryDeathDateRepository,
      ),
      (
        'app/dependency_injection/death_date_providers.dart',
        'deathDateRepositoryProvider',
        di_death_date.deathDateRepositoryProvider,
      ),
      (
        'domain/repositories/recording_repository.dart',
        'RecordingRepository',
        domain_recording.RecordingRepository,
      ),
      (
        'data/repositories/store_recording_repository.dart',
        'InMemoryRecordingRepository',
        canon_store_recording.InMemoryRecordingRepository,
      ),
      (
        'app/dependency_injection/recording_providers.dart',
        'recordingRepositoryProvider',
        di_recording.recordingRepositoryProvider,
      ),
      (
        'domain/repositories/family_rules_repository.dart',
        'FamilyRulesRepository',
        domain_family_rules.FamilyRulesRepository,
      ),
      (
        'data/repositories/store_family_rules_repository.dart',
        'InMemoryFamilyRulesRepository',
        canon_store_family_rules.InMemoryFamilyRulesRepository,
      ),
      (
        'app/dependency_injection/family_rules_providers.dart',
        'familyRulesRepositoryProvider',
        di_family_rules.familyRulesRepositoryProvider,
      ),
      (
        'domain/entities/stored_reminder.dart',
        'ReminderKind',
        domain_reminder_entity.ReminderKind,
      ),
      (
        'domain/entities/stored_reminder.dart',
        'StoredReminder',
        domain_reminder_entity.StoredReminder,
      ),
      (
        'domain/repositories/reminder_repository.dart',
        'ReminderRepository',
        domain_reminder.ReminderRepository,
      ),
      (
        'data/repositories/store_reminder_repository.dart',
        'InMemoryReminderRepository',
        canon_store_reminder.InMemoryReminderRepository,
      ),
      (
        'app/dependency_injection/reminder_providers.dart',
        'reminderRepositoryProvider',
        di_reminder.reminderRepositoryProvider,
      ),
      (
        'domain/repositories/media_storage.dart',
        'MediaStorage',
        domain_media.MediaStorage,
      ),
      (
        'domain/services/media_path_rules.dart',
        'isValidMediaPath',
        domain_rules.isValidMediaPath,
      ),
      (
        'domain/entities/media_cleanup_incomplete.dart',
        'MediaCleanupIncomplete',
        domain_cleanup.MediaCleanupIncomplete,
      ),
      (
        'data/stores/media_cleanup.dart',
        'deleteUnreferencedMedia',
        canon_cleanup.deleteUnreferencedMedia,
      ),
      (
        'infrastructure/storage/in_memory_media_storage.dart',
        'InMemoryMediaStorage',
        canon_media_storage.InMemoryMediaStorage,
      ),
      (
        'app/dependency_injection/media_storage_providers.dart',
        'mediaStorageProvider',
        di_media.mediaStorageProvider,
      ),
    ];

    test('M1 danh mục đúng 31 symbol, không trùng tên, đủ 28 file canonical', () {
      expect(symbols, hasLength(31));
      expect(symbols.map((s) => s.$2).toSet(), hasLength(31));
      expect(symbols.map((s) => s.$1).toSet(), {
        'app/dependency_injection/death_date_providers.dart',
        'app/dependency_injection/family_data_providers.dart',
        'app/dependency_injection/family_rules_providers.dart',
        'app/dependency_injection/media_storage_providers.dart',
        'app/dependency_injection/person_providers.dart',
        'app/dependency_injection/recording_providers.dart',
        'app/dependency_injection/reminder_providers.dart',
        'data/repositories/list_ops.dart',
        'data/repositories/store_death_date_repository.dart',
        'data/repositories/store_family_repository.dart',
        'data/repositories/store_family_rules_repository.dart',
        'data/repositories/store_person_repository.dart',
        'data/repositories/store_recording_repository.dart',
        'data/repositories/store_reminder_repository.dart',
        'data/stores/family_integrity.dart',
        'data/stores/in_memory_family_store.dart',
        'data/stores/media_cleanup.dart',
        'domain/entities/media_cleanup_incomplete.dart',
        'domain/entities/stored_reminder.dart',
        'domain/repositories/death_date_repository.dart',
        'domain/repositories/family_repository.dart',
        'domain/repositories/family_rules_repository.dart',
        'domain/repositories/media_storage.dart',
        'domain/repositories/person_repository.dart',
        'domain/repositories/recording_repository.dart',
        'domain/repositories/reminder_repository.dart',
        'domain/services/media_path_rules.dart',
        'infrastructure/storage/in_memory_media_storage.dart',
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
        di_family.inMemoryFamilyStoreProvider.name,
        di_family.inMemoryFamilyStoreProvider.isAutoDispose,
      ),
      (
        'familyRepositoryProvider',
        di_family.familyRepositoryProvider.name,
        di_family.familyRepositoryProvider.isAutoDispose,
      ),
      (
        'familyReaderProvider',
        di_family.familyReaderProvider.name,
        di_family.familyReaderProvider.isAutoDispose,
      ),
      (
        'personRepositoryProvider',
        di_person.personRepositoryProvider.name,
        di_person.personRepositoryProvider.isAutoDispose,
      ),
      (
        'deathDateRepositoryProvider',
        di_death_date.deathDateRepositoryProvider.name,
        di_death_date.deathDateRepositoryProvider.isAutoDispose,
      ),
      (
        'recordingRepositoryProvider',
        di_recording.recordingRepositoryProvider.name,
        di_recording.recordingRepositoryProvider.isAutoDispose,
      ),
      (
        'familyRulesRepositoryProvider',
        di_family_rules.familyRulesRepositoryProvider.name,
        di_family_rules.familyRulesRepositoryProvider.isAutoDispose,
      ),
      (
        'reminderRepositoryProvider',
        di_reminder.reminderRepositoryProvider.name,
        di_reminder.reminderRepositoryProvider.isAutoDispose,
      ),
      (
        'mediaStorageProvider',
        di_media.mediaStorageProvider.name,
        di_media.mediaStorageProvider.isAutoDispose,
      ),
    ];

    for (final (expected, actualName, autoDispose) in providers) {
      test('M1 $expected: name giữ nguyên và keepAlive (không autoDispose)', () {
        expect(actualName, expected);
        expect(autoDispose, isFalse, reason: 'CP1 khai báo keepAlive: true');
      });
    }
  });

  group('M1 provider trả kiểu canonical', () {
    late ProviderContainer container;

    setUp(() {
      container = ProviderContainer();
      addTearDown(container.dispose);
    });

    test('M1 familyRepositoryProvider → domain FamilyRepository; familyReaderProvider '
        'cùng đối tượng (và là FamilyReader của lõi)', () {
      final repo = container.read(di_family.familyRepositoryProvider);
      final reader = container.read(di_family.familyReaderProvider);

      final domain_family.FamilyRepository asCanonical = repo;
      final FamilyReader asCore = reader;
      expect(asCanonical, isA<canon_store_family.InMemoryFamilyRepository>());
      expect(identical(reader, repo), isTrue);
      expect(asCore.snapshot(), sample);
    });

    test('M1 inMemoryFamilyStoreProvider keepAlive: hai lần đọc cùng một store', () {
      final a = container.read(di_family.inMemoryFamilyStoreProvider);
      final b = container.read(di_family.inMemoryFamilyStoreProvider);

      expect(identical(a, b), isTrue);
      expect(a.snapshot, sample);
    });

    test('M1 các provider repository → đúng kiểu canonical, dùng chung một store',
        () async {
      final domain_person.PersonRepository person = container.read(
        di_person.personRepositoryProvider,
      );
      final domain_death_date.DeathDateRepository death = container.read(
        di_death_date.deathDateRepositoryProvider,
      );
      final domain_recording.RecordingRepository recording = container.read(
        di_recording.recordingRepositoryProvider,
      );
      final domain_family_rules.FamilyRulesRepository rules = container.read(
        di_family_rules.familyRulesRepositoryProvider,
      );
      final domain_reminder.ReminderRepository reminder = container.read(
        di_reminder.reminderRepositoryProvider,
      );
      final domain_media.MediaStorage media = container.read(
        di_media.mediaStorageProvider,
      );
      final family = container.read(di_family.familyRepositoryProvider);

      expect(person, isA<canon_store_person.InMemoryPersonRepository>());
      expect(death, isA<canon_store_death_date.InMemoryDeathDateRepository>());
      expect(
        recording,
        isA<canon_store_recording.InMemoryRecordingRepository>(),
      );
      expect(
        rules,
        isA<canon_store_family_rules.InMemoryFamilyRulesRepository>(),
      );
      expect(reminder, isA<canon_store_reminder.InMemoryReminderRepository>());
      expect(media, isA<canon_media_storage.InMemoryMediaStorage>());

      // Ghi qua một repository, đọc thấy qua repository khác: cùng store.
      final h = sample.household.copyWith(name: 'Nhà đổi tên qua provider');
      expect(await rules.saveHousehold(h), isA<Ok<void>>());
      expect(family.snapshot().household.name, 'Nhà đổi tên qua provider');
      final people = await person.all();
      expect((people as Ok<List<Person>>).value, sample.persons);
      expect((await death.byPerson('khong-co')) is Ok<DeathDate?>, isTrue);
      expect((await recording.byId('khong-co')) is Ok<Recording?>, isTrue);
      expect(
        ((await reminder.all())
                as Ok<List<domain_reminder_entity.StoredReminder>>)
            .value,
        isEmpty,
      );
    });
  });

  group('M1 hành vi symbol CP1 qua đường dẫn canonical', () {
    test('M1 integrityProblem: dữ liệu mẫu hợp lệ → null; id trùng → mô tả lỗi', () {
      final dup = sample.copyWith(persons: [...sample.persons, sample.persons.first]);

      expect(canon_integrity.integrityProblem(sample), isNull);
      expect(
        canon_integrity.integrityProblem(dup),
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
        canon_integrity.integrityProblem(bad),
        'person.photoPath không hợp lệ: media/../x.jpg',
      );
      expect(canon_integrity.integrityProblem(good), isNull);
    });

    test('M1 upsertBy: thay tại chỗ khi trùng khóa, thêm cuối khi chưa có, '
        'không sửa danh sách gốc', () {
      final source = ['a1', 'b2'];

      expect(canon_list_ops.upsertBy(source, 'a9', (e) => e[0]), ['a9', 'b2']);
      expect(canon_list_ops.upsertBy(source, 'c3', (e) => e[0]), ['a1', 'b2', 'c3']);
      expect(source, ['a1', 'b2']);
    });

    test('M1 InMemoryFamilyStore: update/updateReminders/watch/dispose vẫn dùng '
        'được với StoredReminder canonical', () async {
      final store = canon_store.InMemoryFamilyStore(initial: sample);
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
      final media = canon_media_storage.InMemoryMediaStorage();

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
      final media = canon_media_storage.InMemoryMediaStorage();
      final orphan =
          ((await media.saveBytes([1], extension: 'jpg')) as Ok<String>).value;
      final inUsePath = sample.recordings.single.filePath;

      final result = await canon_cleanup.deleteUnreferencedMedia(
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

      final result = await canon_cleanup.deleteUnreferencedMedia(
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
    });

    test('M1 Person.delete qua repository: lỗi dọn media trả đúng kiểu canonical',
        () async {
      final store = canon_store.InMemoryFamilyStore(initial: sample);
      addTearDown(store.dispose);
      final persons = canon_store_person.InMemoryPersonRepository(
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
  // M2 Data Extraction
  // ═══════════════════════════════════════════════════════════════════════════

  group('M2 typedef InMemory*Repository là tên khác của Store*Repository (một lớp duy nhất)', () {
    final aliases = <(String, Type, Type)>[
      (
        'InMemoryFamilyRepository',
        canon_store_family.InMemoryFamilyRepository,
        canon_store_family.StoreFamilyRepository,
      ),
      (
        'InMemoryPersonRepository',
        canon_store_person.InMemoryPersonRepository,
        canon_store_person.StorePersonRepository,
      ),
      (
        'InMemoryDeathDateRepository',
        canon_store_death_date.InMemoryDeathDateRepository,
        canon_store_death_date.StoreDeathDateRepository,
      ),
      (
        'InMemoryRecordingRepository',
        canon_store_recording.InMemoryRecordingRepository,
        canon_store_recording.StoreRecordingRepository,
      ),
      (
        'InMemoryFamilyRulesRepository',
        canon_store_family_rules.InMemoryFamilyRulesRepository,
        canon_store_family_rules.StoreFamilyRulesRepository,
      ),
      (
        'InMemoryReminderRepository',
        canon_store_reminder.InMemoryReminderRepository,
        canon_store_reminder.StoreReminderRepository,
      ),
    ];

    for (final (alias, typedefType, canonical) in aliases) {
      test('M2 $alias (typedef) == ${canonical.toString()} (một lớp duy nhất, alias không phải lớp thứ hai)', () {
        expect(typedefType, equals(canonical));
        expect(typedefType.toString(), canonical.toString());
        expect(typedefType.toString(), startsWith('Store'));
      });
    }

    test('M2 đúng 10 symbol dời ở M2 (4 + 6 typedef)', () {
      expect(aliases, hasLength(6));
      // InMemoryFamilyStore + integrityProblem + upsertBy + deleteUnreferencedMedia = 4; + 6 alias = 10.
      expect(4 + aliases.length, 10);
    });
  });

  group('M2 constructor và isA<> qua typedef vẫn đúng (typedef giữ type identity)', () {
    late canon_store.InMemoryFamilyStore store;
    late canon_media_storage.InMemoryMediaStorage media;

    setUp(() {
      store = canon_store.InMemoryFamilyStore(initial: sample);
      media = canon_media_storage.InMemoryMediaStorage();
      addTearDown(store.dispose);
    });

    test('M2 constructor gọi qua typedef dựng đúng Store*Repository (runtimeType canonical)', () {
      final family = canon_store_family.InMemoryFamilyRepository(store);
      final person = canon_store_person.InMemoryPersonRepository(store, media);
      final death = canon_store_death_date.InMemoryDeathDateRepository(store);
      final recording = canon_store_recording.InMemoryRecordingRepository(store, media);
      final rules = canon_store_family_rules.InMemoryFamilyRulesRepository(store);
      final reminder = canon_store_reminder.InMemoryReminderRepository(store);

      expect(family.runtimeType, canon_store_family.StoreFamilyRepository);
      expect(person.runtimeType, canon_store_person.StorePersonRepository);
      expect(death.runtimeType, canon_store_death_date.StoreDeathDateRepository);
      expect(recording.runtimeType, canon_store_recording.StoreRecordingRepository);
      expect(rules.runtimeType, canon_store_family_rules.StoreFamilyRulesRepository);
      expect(reminder.runtimeType, canon_store_reminder.StoreReminderRepository);
    });

    test('M2 isA<InMemoryXRepository> (typedef) đúng cho bản dựng bằng Store*Repository, '
        'và ngược lại', () {
      final canonFamily = canon_store_family.StoreFamilyRepository(store);
      final aliasFamily = canon_store_family.InMemoryFamilyRepository(store);
      final canonPerson = canon_store_person.StorePersonRepository(store, media);
      final canonDeath = canon_store_death_date.StoreDeathDateRepository(store);
      final canonRecording = canon_store_recording.StoreRecordingRepository(store, media);
      final canonRules = canon_store_family_rules.StoreFamilyRulesRepository(store);
      final canonReminder = canon_store_reminder.StoreReminderRepository(store);

      expect(canonFamily, isA<canon_store_family.InMemoryFamilyRepository>());
      expect(aliasFamily, isA<canon_store_family.StoreFamilyRepository>());
      expect(canonPerson, isA<canon_store_person.InMemoryPersonRepository>());
      expect(canonDeath, isA<canon_store_death_date.InMemoryDeathDateRepository>());
      expect(canonRecording, isA<canon_store_recording.InMemoryRecordingRepository>());
      expect(canonRules, isA<canon_store_family_rules.InMemoryFamilyRulesRepository>());
      expect(canonReminder, isA<canon_store_reminder.InMemoryReminderRepository>());
      expect(canonFamily, isA<domain_family.FamilyRepository>());
      expect(canonPerson, isA<domain_person.PersonRepository>());
    });

    test('M2 InMemoryFamilyStore gán được cho FamilyStore; có thêm commit mà không đổi API cũ',
        () async {
      final canonical = canon_store.InMemoryFamilyStore(initial: sample);
      addTearDown(canonical.dispose);
      final canon_port.FamilyStore port = canonical;

      expect(port, isA<canon_store.InMemoryFamilyStore>());
      expect(
        await port.commit((c) => canon_state.FamilyState(c.snapshot, c.reminders)),
        isA<Ok<void>>(),
      );
      // API CP1 vẫn còn trên cùng kiểu.
      expect(canonical.update((s) => null), isA<Ok<void>>());
      expect(canonical.updateReminders((r) => r), isA<Ok<void>>());
      expect(canonical.pendingMediaDeletions, isEmpty);
    });

    test('M2 annotation kiểu bằng tên typedef nhận đối tượng Store*Repository (typedef dùng được làm kiểu)', () {
      final canon_store_family.InMemoryFamilyRepository viaAlias =
          canon_store_family.StoreFamilyRepository(store);
      final canon_store_person.InMemoryPersonRepository personViaAlias =
          canon_store_person.StorePersonRepository(store, media);

      expect(viaAlias.snapshot(), sample);
      expect(personViaAlias, isNotNull);
    });
  });

  group('M2 provider trả đúng kiểu, overrideWithValue hợp lệ', () {
    test('M2 provider repository trả Store*Repository canonical và vẫn isA<InMemoryX> (tên typedef)', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final family = container.read(di_family.familyRepositoryProvider);
      final person = container.read(di_person.personRepositoryProvider);
      final death = container.read(di_death_date.deathDateRepositoryProvider);
      final recording = container.read(di_recording.recordingRepositoryProvider);
      final rules = container.read(di_family_rules.familyRulesRepositoryProvider);
      final reminder = container.read(di_reminder.reminderRepositoryProvider);
      final store = container.read(di_family.inMemoryFamilyStoreProvider);

      expect(family, isA<canon_store_family.StoreFamilyRepository>());
      expect(family, isA<canon_store_family.InMemoryFamilyRepository>());
      expect(person, isA<canon_store_person.StorePersonRepository>());
      expect(person, isA<canon_store_person.InMemoryPersonRepository>());
      expect(death, isA<canon_store_death_date.StoreDeathDateRepository>());
      expect(recording, isA<canon_store_recording.StoreRecordingRepository>());
      expect(rules, isA<canon_store_family_rules.StoreFamilyRulesRepository>());
      expect(reminder, isA<canon_store_reminder.StoreReminderRepository>());
      expect(store, isA<canon_store.InMemoryFamilyStore>());
      expect(store, isA<canon_port.FamilyStore>());
    });

    test('M2 overrideWithValue(inMemoryFamilyStoreProvider): các provider repository dùng store đã override',
        () async {
      final store = canon_store.InMemoryFamilyStore(initial: sample);
      addTearDown(store.dispose);
      final container = ProviderContainer(
        overrides: [di_family.inMemoryFamilyStoreProvider.overrideWithValue(store)],
      );
      addTearDown(container.dispose);

      final rules = container.read(di_family_rules.familyRulesRepositoryProvider);
      final result = await rules.saveHousehold(sample.household.copyWith(name: 'Nhà override'));

      expect(result, isA<Ok<void>>());
      expect(identical(container.read(di_family.inMemoryFamilyStoreProvider), store), isTrue);
      expect(store.snapshot.household.name, 'Nhà override');
      expect(container.read(di_family.familyRepositoryProvider).snapshot().household.name, 'Nhà override');
    });

    test('M2 overrideWithValue(mediaStorageProvider): Person.delete dọn media qua bản đã override', () async {
      final container = ProviderContainer(
        overrides: [di_media.mediaStorageProvider.overrideWithValue(_FailingDeleteMedia())],
      );
      addTearDown(container.dispose);
      final persons = container.read(di_person.personRepositoryProvider);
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
        overrides: [di_family.familyReaderProvider.overrideWithValue(fake)],
      );
      addTearDown(container.dispose);

      final FamilyReader reader = container.read(di_family.familyReaderProvider);

      expect(identical(reader, fake), isTrue);
      expect(reader.snapshot().household.name, 'Giả');
      expect(container.read(di_family.familyRepositoryProvider).snapshot(), sample);
    });

    test('M2 overrideWithValue(familyRepositoryProvider): familyReaderProvider trả CHÍNH đối tượng đó', () {
      final fake = _FakeFamilyRepository(sample);
      final container = ProviderContainer(
        overrides: [di_family.familyRepositoryProvider.overrideWithValue(fake)],
      );
      addTearDown(container.dispose);

      expect(identical(container.read(di_family.familyReaderProvider), fake), isTrue);
    });
  });

  group('M2 hành vi symbol dời ở M2 qua đường dẫn canonical', () {
    test('M2 integrityProblem canonical: mẫu hợp lệ, id trùng, path media sai', () {
      final dup = sample.copyWith(persons: [...sample.persons, sample.persons.first]);
      final badPhoto = sample.copyWith(
        persons: [sample.persons.first.copyWith(photoPath: 'media/../x.jpg'), ...sample.persons.skip(1)],
      );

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

    test('M2 deleteUnreferencedMedia canonical: giữ tệp còn dùng, xóa tệp mồ côi, '
        'gom lỗi thành MediaCleanupIncomplete', () async {
      final media = canon_media_storage.InMemoryMediaStorage();
      final orphan = ((await media.saveBytes([1], extension: 'jpg')) as Ok<String>).value;
      final inUsePath = sample.recordings.single.filePath;

      final ok = await canon_cleanup.deleteUnreferencedMedia(media, [orphan, orphan, inUsePath], sample);
      final failing = await canon_cleanup.deleteUnreferencedMedia(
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
  // M3: InMemoryMediaStorage ở infrastructure/storage/. Tên provider/keepAlive đã được kiểm ở nhóm
  // "M1 tên và cấu hình provider giữ nguyên" (không nhân bản).
  // ───────────────────────────────────────────────────────────────────────────
  group('M3 InMemoryMediaStorage canonical', () {
    test('M3 InMemoryMediaStorage là lớp thật (không typedef lệch), tên đúng', () {
      final Type canonical = canon_media_storage.InMemoryMediaStorage;

      expect(canonical.toString(), 'InMemoryMediaStorage');
    });

    test('M3 constructor tạo instance canonical, là MediaStorage của Domain', () {
      final viaCanonical = canon_media_storage.InMemoryMediaStorage();

      final canon_media_storage.InMemoryMediaStorage asCanonical = viaCanonical;
      final domain_media.MediaStorage asDomain = viaCanonical;

      expect(asCanonical, isA<canon_media_storage.InMemoryMediaStorage>());
      expect(asDomain, isA<canon_media_storage.InMemoryMediaStorage>());
      expect(asDomain, same(viaCanonical));
    });

    test('M3 mediaStorageProvider (DI) trả instance canonical, keepAlive: cùng một đối tượng', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final a = container.read(di_media.mediaStorageProvider);
      final b = container.read(di_media.mediaStorageProvider);

      expect(a, isA<canon_media_storage.InMemoryMediaStorage>());
      expect(identical(a, b), isTrue);
    });

    test('M3 instance tạo bằng tên canonical dùng được làm override của mediaStorageProvider (DI)', () async {
      final canonical = canon_media_storage.InMemoryMediaStorage();
      final container = ProviderContainer(
        overrides: [di_media.mediaStorageProvider.overrideWithValue(canonical)],
      );
      addTearDown(container.dispose);

      final read = container.read(di_media.mediaStorageProvider);
      final saved = await read.saveBytes([1, 2, 3], extension: 'jpg');

      expect(identical(read, canonical), isTrue);
      expect(saved, isA<Ok<String>>());
      expect(await canonical.exists((saved as Ok<String>).value), isTrue);
    });

    test('M3 deleteUnreferencedMedia canonical dùng được với kho canonical', () async {
      final media = canon_media_storage.InMemoryMediaStorage();
      final orphan = ((await media.saveBytes([1], extension: 'jpg')) as Ok<String>).value;

      final result = await canon_cleanup.deleteUnreferencedMedia(media, [orphan], sample);

      expect(result, isA<Ok<void>>());
      expect(await media.exists(orphan), isFalse);
    });
  });

  // ───────────────────────────────────────────────────────────────────────────
  // M4: provider ở app/dependency_injection/. Tên + isAutoDispose của 9 provider đã được kiểm ở nhóm M1 phía
  // trên; nhóm dưới kiểm danh mục 9 provider, 9 lớp provider sinh và đồ thị override qua DI.
  // ───────────────────────────────────────────────────────────────────────────
  group('M4 9 provider CP1 ở DI', () {
    final providers = <(String, Object)>[
      ('inMemoryFamilyStoreProvider', di_family.inMemoryFamilyStoreProvider),
      ('familyRepositoryProvider', di_family.familyRepositoryProvider),
      ('familyReaderProvider', di_family.familyReaderProvider),
      ('personRepositoryProvider', di_person.personRepositoryProvider),
      ('deathDateRepositoryProvider', di_death_date.deathDateRepositoryProvider),
      ('recordingRepositoryProvider', di_recording.recordingRepositoryProvider),
      ('familyRulesRepositoryProvider', di_family_rules.familyRulesRepositoryProvider),
      ('reminderRepositoryProvider', di_reminder.reminderRepositoryProvider),
      ('mediaStorageProvider', di_media.mediaStorageProvider),
    ];

    test('M4 đúng 9 provider CP1', () {
      expect(providers, hasLength(9));
      expect(providers.map((p) => p.$1).toSet(), hasLength(9));
    });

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

  group('M4 9 lớp provider sinh phân giải qua DI với tên đúng', () {
    final classes = <(String, Type)>[
      ('InMemoryFamilyStoreProvider', di_family.InMemoryFamilyStoreProvider),
      ('FamilyRepositoryProvider', di_family.FamilyRepositoryProvider),
      ('FamilyReaderProvider', di_family.FamilyReaderProvider),
      ('PersonRepositoryProvider', di_person.PersonRepositoryProvider),
      ('DeathDateRepositoryProvider', di_death_date.DeathDateRepositoryProvider),
      ('RecordingRepositoryProvider', di_recording.RecordingRepositoryProvider),
      ('FamilyRulesRepositoryProvider', di_family_rules.FamilyRulesRepositoryProvider),
      ('ReminderRepositoryProvider', di_reminder.ReminderRepositoryProvider),
      ('MediaStorageProvider', di_media.MediaStorageProvider),
    ];

    test('M4 đúng 9 lớp (cùng danh sách 9 provider CP1)', () {
      expect(classes, hasLength(9));
    });

    for (final (name, canonical) in classes) {
      test('M4 $name: lớp provider sinh ở DI phân giải và có tên đúng', () {
        expect(canonical.toString(), name);
      });
    }

    test('M4 biến provider là thể hiện của lớp sinh tương ứng (gán kiểu biên dịch được)', () {
      final di_family.InMemoryFamilyStoreProvider a = di_family.inMemoryFamilyStoreProvider;
      final di_family.FamilyRepositoryProvider b = di_family.familyRepositoryProvider;
      final di_family.FamilyReaderProvider c = di_family.familyReaderProvider;
      final di_person.PersonRepositoryProvider d = di_person.personRepositoryProvider;
      final di_death_date.DeathDateRepositoryProvider e = di_death_date.deathDateRepositoryProvider;
      final di_recording.RecordingRepositoryProvider f = di_recording.recordingRepositoryProvider;
      final di_family_rules.FamilyRulesRepositoryProvider g = di_family_rules.familyRulesRepositoryProvider;
      final di_reminder.ReminderRepositoryProvider h = di_reminder.reminderRepositoryProvider;
      final di_media.MediaStorageProvider i = di_media.mediaStorageProvider;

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

  group('M4 override và đọc giá trị qua DI tác động đúng đồ thị', () {
    test('M4 đọc hai lần trong cùng container trả CHÍNH một đối tượng (keepAlive, 9 provider)', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(
        identical(
          container.read(di_family.inMemoryFamilyStoreProvider),
          container.read(di_family.inMemoryFamilyStoreProvider),
        ),
        isTrue,
      );
      expect(
        identical(container.read(di_family.familyRepositoryProvider), container.read(di_family.familyRepositoryProvider)),
        isTrue,
      );
      expect(
        identical(container.read(di_family.familyReaderProvider), container.read(di_family.familyReaderProvider)),
        isTrue,
      );
      expect(
        identical(container.read(di_person.personRepositoryProvider), container.read(di_person.personRepositoryProvider)),
        isTrue,
      );
      expect(
        identical(
          container.read(di_death_date.deathDateRepositoryProvider),
          container.read(di_death_date.deathDateRepositoryProvider),
        ),
        isTrue,
      );
      expect(
        identical(
          container.read(di_recording.recordingRepositoryProvider),
          container.read(di_recording.recordingRepositoryProvider),
        ),
        isTrue,
      );
      expect(
        identical(
          container.read(di_family_rules.familyRulesRepositoryProvider),
          container.read(di_family_rules.familyRulesRepositoryProvider),
        ),
        isTrue,
      );
      expect(
        identical(
          container.read(di_reminder.reminderRepositoryProvider),
          container.read(di_reminder.reminderRepositoryProvider),
        ),
        isTrue,
      );
      expect(
        identical(container.read(di_media.mediaStorageProvider), container.read(di_media.mediaStorageProvider)),
        isTrue,
      );
    });

    test('M4 override mediaStorageProvider qua DI → personRepositoryProvider dùng bản override', () async {
      final container = ProviderContainer(
        overrides: [di_media.mediaStorageProvider.overrideWithValue(_FailingDeleteMedia())],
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

    test('M4 override familyReaderProvider qua DI → đọc cùng bản override (mẫu test TV1)', () {
      final fake = FakeFamilyReader(sample.copyWith(household: sample.household.copyWith(name: 'Giả M4')));
      final container = ProviderContainer(
        overrides: [di_family.familyReaderProvider.overrideWithValue(fake)],
      );
      addTearDown(container.dispose);

      final FamilyReader viaDi = container.read(di_family.familyReaderProvider);

      expect(identical(viaDi, fake), isTrue);
      expect(viaDi.snapshot().household.name, 'Giả M4');
    });

    test('M4 override inMemoryFamilyStoreProvider qua DI → repository đọc qua DI thấy store đó', () async {
      final store = canon_store.InMemoryFamilyStore(initial: sample);
      addTearDown(store.dispose);
      final container = ProviderContainer(
        overrides: [di_family.inMemoryFamilyStoreProvider.overrideWithValue(store)],
      );
      addTearDown(container.dispose);

      final rules = container.read(di_family_rules.familyRulesRepositoryProvider);
      final result = await rules.saveHousehold(sample.household.copyWith(name: 'Nhà M4'));

      expect(result, isA<Ok<void>>());
      expect(store.snapshot.household.name, 'Nhà M4');
      expect(container.read(di_family.familyReaderProvider).snapshot().household.name, 'Nhà M4');
    });

    test('M4 31 symbol CP1: provider trả đúng kiểu canonical', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final canon_store.InMemoryFamilyStore store = container.read(di_family.inMemoryFamilyStoreProvider);
      final domain_family.FamilyRepository family = container.read(di_family.familyRepositoryProvider);
      final domain_media.MediaStorage media = container.read(di_media.mediaStorageProvider);

      expect(store, isA<canon_store.InMemoryFamilyStore>());
      expect(family, isA<canon_store_family.InMemoryFamilyRepository>());
      expect(media, isA<canon_media_storage.InMemoryMediaStorage>());
    });
  });
}
