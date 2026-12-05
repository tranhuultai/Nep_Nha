// Story 1.3 · M4 Dependency Injection (RED) · hành vi của đồ thị provider ở app/dependency_injection/.
//
// Nguồn: `.claude/tv2/work/1.3-M4.plan.md` (AC-M4-1, AC-M4-2, AC-M4-3), team-rules §4a.
// Import CHỈ qua đường canonical (DI); bề mặt API canonical (31 symbol CP1) nằm ở test/architecture/canonical_api_surface_test.dart.
//
// RED hợp lệ ở baseline 3dc8caa: biên dịch lỗi vì `package:nepnha/app/dependency_injection/*.dart` chưa tồn tại
// (và `familyStoreProvider` là provider MỚI của M4). Sau GREEN, mọi khẳng định phải xanh mà không sửa file này.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override, ProviderListenable;
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/app/dependency_injection/death_date_providers.dart';
import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/app/dependency_injection/family_rules_providers.dart';
import 'package:nepnha/app/dependency_injection/media_storage_providers.dart';
import 'package:nepnha/app/dependency_injection/person_providers.dart';
import 'package:nepnha/app/dependency_injection/recording_providers.dart';
import 'package:nepnha/app/dependency_injection/reminder_providers.dart';
import 'package:nepnha/data/repositories/store_death_date_repository.dart';
import 'package:nepnha/data/repositories/store_family_repository.dart';
import 'package:nepnha/data/repositories/store_family_rules_repository.dart';
import 'package:nepnha/data/repositories/store_person_repository.dart';
import 'package:nepnha/data/repositories/store_recording_repository.dart';
import 'package:nepnha/data/repositories/store_reminder_repository.dart';
import 'package:nepnha/data/stores/family_store.dart';
import 'package:nepnha/data/stores/in_memory_family_store.dart';
import 'package:nepnha/domain/entities/stored_reminder.dart';
import 'package:nepnha/domain/repositories/death_date_repository.dart';
import 'package:nepnha/domain/repositories/family_repository.dart';
import 'package:nepnha/domain/repositories/family_rules_repository.dart';
import 'package:nepnha/domain/repositories/media_storage.dart';
import 'package:nepnha/domain/repositories/person_repository.dart';
import 'package:nepnha/domain/repositories/recording_repository.dart';
import 'package:nepnha/domain/repositories/reminder_repository.dart';
import 'package:nepnha/infrastructure/storage/in_memory_media_storage.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/fakes.dart';
import 'package:nepnha_core/testing/sample_family.dart';

/// Kiểu giá trị khai báo (tĩnh) của một provider.
Type _valueType<T>(ProviderListenable<T> provider) => T;

ProviderContainer _container({List<Override> overrides = const []}) {
  final container = ProviderContainer(overrides: overrides);
  addTearDown(container.dispose);
  return container;
}

/// MediaStorage giả đếm số lần `delete` theo đường dẫn; `delete` luôn thành công.
final class _CountingMedia implements MediaStorage {
  final List<String> deleted = [];

  @override
  Future<Result<String>> saveBytes(List<int> bytes, {required String extension}) async =>
      const Err(Unknown('không dùng'));

  @override
  Future<Result<String>> importFile(String sourcePath) async => const Err(Unknown('không dùng'));

  @override
  Future<Result<String>> absolutePath(String relativePath) async => const Err(Unknown('không dùng'));

  @override
  Future<bool> exists(String relativePath) async => false;

  @override
  Future<Result<void>> delete(String relativePath) async {
    deleted.add(relativePath);
    return const Ok(null);
  }
}

final _reminder = StoredReminder(
  id: '3f1e2d4c-5b6a-4789-8abc-def012345678',
  kind: ReminderKind.gio,
  personId: khangId,
  solarDate: const SolarDate(2026, 12, 5),
  offsetDays: 0,
  scheduled: true,
);

const _newRecordingId = '0a1b2c3d-4e5f-4a6b-8c7d-9e0f1a2b3c4d';

void main() {
  final sample = sampleFamily();

  Recording newRecording(String filePath) => sample.recordings.single.copyWith(id: _newRecordingId, filePath: filePath);

  /// Mỗi thao tác ghi qua MỘT repository; trả về hàm kiểm chứng đọc ở [FamilyStore] (không đi qua repository ghi).
  /// Dùng chung cho test "một store" và test override.
  final writes = <(String, Future<Result<void>> Function(ProviderContainer), bool Function(FamilyStore))>[
    (
      'familyRepository.replaceAll',
      (c) => c.read(familyRepositoryProvider).replaceAll(
        sample.copyWith(household: sample.household.copyWith(name: 'Nhà qua familyRepository')),
      ),
      (s) => s.snapshot.household.name == 'Nhà qua familyRepository',
    ),
    (
      'personRepository.save',
      (c) => c.read(personRepositoryProvider).save(sample.personById(khangId)!.copyWith(hometown: 'Huế M4')),
      (s) => s.snapshot.personById(khangId)!.hometown == 'Huế M4',
    ),
    (
      'deathDateRepository.saveSource',
      (c) => c.read(deathDateRepositoryProvider).saveSource(
        const DateSource(id: 'src-di-m4', personId: dinhId, kind: DateSourceKind.oral),
      ),
      (s) => s.snapshot.dateSources.any((d) => d.id == 'src-di-m4'),
    ),
    (
      'recordingRepository.save',
      (c) => c.read(recordingRepositoryProvider).save(newRecording('media/di-m4-moi.m4a')),
      (s) => s.snapshot.recordings.any((r) => r.id == _newRecordingId),
    ),
    (
      'familyRulesRepository.saveHousehold',
      (c) => c.read(familyRulesRepositoryProvider).saveHousehold(
        sample.household.copyWith(name: 'Nhà qua familyRulesRepository'),
      ),
      (s) => s.snapshot.household.name == 'Nhà qua familyRulesRepository',
    ),
    (
      'reminderRepository.save',
      (c) => c.read(reminderRepositoryProvider).save(_reminder),
      (s) => s.reminders.any((r) => r.id == _reminder.id),
    ),
  ];

  // ═══════════════════════════════════════════════════════════════════════════
  // AC-M4-1 · 10 provider: tên, keepAlive, kiểu trả về, lớp sinh
  // ═══════════════════════════════════════════════════════════════════════════
  group('AC-M4-1 10 provider ở DI (9 CP1 + familyStore)', () {
    test('AC-M4-1 name giữ nguyên tên CP1 và isAutoDispose == false cho cả 10 provider', () {
      final all = <(String, String?, bool)>[
        ('inMemoryFamilyStoreProvider', inMemoryFamilyStoreProvider.name, inMemoryFamilyStoreProvider.isAutoDispose),
        ('familyStoreProvider', familyStoreProvider.name, familyStoreProvider.isAutoDispose),
        ('familyRepositoryProvider', familyRepositoryProvider.name, familyRepositoryProvider.isAutoDispose),
        ('familyReaderProvider', familyReaderProvider.name, familyReaderProvider.isAutoDispose),
        ('personRepositoryProvider', personRepositoryProvider.name, personRepositoryProvider.isAutoDispose),
        ('deathDateRepositoryProvider', deathDateRepositoryProvider.name, deathDateRepositoryProvider.isAutoDispose),
        ('recordingRepositoryProvider', recordingRepositoryProvider.name, recordingRepositoryProvider.isAutoDispose),
        (
          'familyRulesRepositoryProvider',
          familyRulesRepositoryProvider.name,
          familyRulesRepositoryProvider.isAutoDispose,
        ),
        ('reminderRepositoryProvider', reminderRepositoryProvider.name, reminderRepositoryProvider.isAutoDispose),
        ('mediaStorageProvider', mediaStorageProvider.name, mediaStorageProvider.isAutoDispose),
      ];

      expect(all, hasLength(10));
      for (final (expected, name, autoDispose) in all) {
        expect(name, expected);
        expect(autoDispose, isFalse, reason: '$expected phải keepAlive (không autoDispose)');
      }
    });

    test('AC-M4-1 mỗi biến provider là thể hiện của lớp provider sinh cùng tên (10 lớp)', () {
      expect(inMemoryFamilyStoreProvider, isA<InMemoryFamilyStoreProvider>());
      expect(familyStoreProvider, isA<FamilyStoreProvider>());
      expect(familyRepositoryProvider, isA<FamilyRepositoryProvider>());
      expect(familyReaderProvider, isA<FamilyReaderProvider>());
      expect(personRepositoryProvider, isA<PersonRepositoryProvider>());
      expect(deathDateRepositoryProvider, isA<DeathDateRepositoryProvider>());
      expect(recordingRepositoryProvider, isA<RecordingRepositoryProvider>());
      expect(familyRulesRepositoryProvider, isA<FamilyRulesRepositoryProvider>());
      expect(reminderRepositoryProvider, isA<ReminderRepositoryProvider>());
      expect(mediaStorageProvider, isA<MediaStorageProvider>());
    });

    test('AC-M4-1 kiểu giá trị khai báo: interface Domain (trừ inMemoryFamilyStore) và FamilyStore cho familyStore', () {
      expect(_valueType(inMemoryFamilyStoreProvider), InMemoryFamilyStore);
      expect(_valueType(familyStoreProvider), FamilyStore);
      expect(_valueType(familyRepositoryProvider), FamilyRepository);
      expect(_valueType(familyReaderProvider), FamilyReader);
      expect(_valueType(personRepositoryProvider), PersonRepository);
      expect(_valueType(deathDateRepositoryProvider), DeathDateRepository);
      expect(_valueType(recordingRepositoryProvider), RecordingRepository);
      expect(_valueType(familyRulesRepositoryProvider), FamilyRulesRepository);
      expect(_valueType(reminderRepositoryProvider), ReminderRepository);
      expect(_valueType(mediaStorageProvider), MediaStorage);
    });

    test('AC-M4-1 giá trị mặc định: store nạp dữ liệu mẫu CP1, repository là Store*Repository, media in-memory', () {
      final c = _container();

      expect(c.read(inMemoryFamilyStoreProvider).snapshot, sample);
      expect(c.read(inMemoryFamilyStoreProvider).reminders, isEmpty);
      expect(c.read(familyRepositoryProvider), isA<StoreFamilyRepository>());
      expect(c.read(personRepositoryProvider), isA<StorePersonRepository>());
      expect(c.read(deathDateRepositoryProvider), isA<StoreDeathDateRepository>());
      expect(c.read(recordingRepositoryProvider), isA<StoreRecordingRepository>());
      expect(c.read(familyRulesRepositoryProvider), isA<StoreFamilyRulesRepository>());
      expect(c.read(reminderRepositoryProvider), isA<StoreReminderRepository>());
      expect(c.read(mediaStorageProvider), isA<InMemoryMediaStorage>());
    });
  });

  // ═══════════════════════════════════════════════════════════════════════════
  // AC-M4-2 · đồ thị wiring: một store, một media, familyReader ≡ familyRepository
  // ═══════════════════════════════════════════════════════════════════════════
  group('AC-M4-2 một instance dùng chung (không hai instance độc lập cho cùng dependency)', () {
    test('AC-M4-2 inMemoryFamilyStoreProvider ≡ familyStoreProvider (cùng một đối tượng, đọc lặp vẫn cùng)', () {
      final c = _container();

      final a = c.read(inMemoryFamilyStoreProvider);
      final FamilyStore b = c.read(familyStoreProvider);

      expect(identical(a, b), isTrue);
      expect(identical(c.read(familyStoreProvider), b), isTrue);
      expect(identical(c.read(inMemoryFamilyStoreProvider), a), isTrue);
    });

    test('AC-M4-2 familyReaderProvider trả CHÍNH đối tượng của familyRepositoryProvider', () {
      final c = _container();

      final FamilyReader reader = c.read(familyReaderProvider);
      final FamilyRepository repo = c.read(familyRepositoryProvider);

      expect(identical(reader, repo), isTrue);
      expect(reader.snapshot(), sample);
    });

    for (final (label, write, seenInStore) in writes) {
      test('AC-M4-2 ghi qua $label → thấy ở store dùng chung, familyReader và familyRepository', () async {
        final c = _container();
        final store = c.read(familyStoreProvider);
        expect(seenInStore(store), isFalse, reason: 'điều kiện đầu: chưa có thay đổi (không pass rỗng)');

        final result = await write(c);

        expect(result, isA<Ok<void>>(), reason: '$result');
        expect(seenInStore(store), isTrue);
        expect(c.read(familyReaderProvider).snapshot(), same(store.snapshot));
        expect(c.read(familyRepositoryProvider).snapshot(), same(store.snapshot));
      });
    }

    test('AC-M4-2 ghi qua repository này, repository khác đọc thấy ngay (person ghi → family/death/rules/recording đọc)',
        () async {
      final c = _container();

      expect(
        await c.read(personRepositoryProvider).save(sample.personById(khangId)!.copyWith(hometown: 'Đà Nẵng M4')),
        isA<Ok<void>>(),
      );

      final viaFamily = c.read(familyRepositoryProvider).snapshot().personById(khangId)!;
      final viaPersonRead = (await c.read(personRepositoryProvider).byId(khangId) as Ok<Person?>).value!;
      expect(viaFamily.hometown, 'Đà Nẵng M4');
      expect(viaPersonRead.hometown, 'Đà Nẵng M4');
      expect(
        (await c.read(familyRulesRepositoryProvider).household() as Ok<Household>).value,
        c.read(familyReaderProvider).snapshot().household,
      );
    });

    test('AC-M4-2 watch của một repository phát khi repository khác ghi (cùng store, cùng luồng thay đổi)', () async {
      final c = _container();
      final seen = <List<Person>>[];
      final sub = c.read(personRepositoryProvider).watchAll().listen(seen.add);
      addTearDown(sub.cancel);
      await pumpEventQueue();

      await c.read(familyRepositoryProvider).replaceAll(
        sample.copyWith(persons: [for (final p in sample.persons) p.id == khangId ? p.copyWith(hometown: 'Hà Tĩnh') : p]),
      );
      await pumpEventQueue();

      expect(seen, hasLength(2));
      expect(seen.last.firstWhere((p) => p.id == khangId).hometown, 'Hà Tĩnh');
    });

    test('AC-M4-2 hai ProviderContainer có store độc lập (không singleton toàn cục)', () async {
      final a = _container();
      final b = _container();

      await a.read(familyRulesRepositoryProvider).saveHousehold(sample.household.copyWith(name: 'Chỉ ở A'));

      expect(a.read(familyReaderProvider).snapshot().household.name, 'Chỉ ở A');
      expect(b.read(familyReaderProvider).snapshot().household.name, sample.household.name);
      expect(identical(a.read(familyStoreProvider), b.read(familyStoreProvider)), isFalse);
    });

    test('AC-M4-2 mediaStorageProvider: person và recording dùng CÙNG instance media với provider '
        '(xóa người/ghi âm dọn tệp trong instance đó)', () async {
      final c = _container();
      final media = c.read(mediaStorageProvider) as InMemoryMediaStorage;
      final photo = ((await media.saveBytes([1, 2, 3], extension: 'jpg')) as Ok<String>).value;
      final audio = ((await media.saveBytes([4, 5, 6], extension: 'm4a')) as Ok<String>).value;
      final person = sample.personById(phongId)!;
      expect(await c.read(personRepositoryProvider).save(person.copyWith(photoPath: photo)), isA<Ok<void>>());
      expect(await c.read(recordingRepositoryProvider).save(newRecording(audio)), isA<Ok<void>>());
      expect(await media.exists(photo), isTrue);
      expect(await media.exists(audio), isTrue);

      expect(await c.read(recordingRepositoryProvider).delete(_newRecordingId), isA<Ok<void>>());
      expect(await media.exists(audio), isFalse, reason: 'recording repository phải dọn tệp ở media của provider');
      expect(await c.read(personRepositoryProvider).delete(person.id), isA<Ok<void>>());
      expect(await media.exists(photo), isFalse, reason: 'person repository phải dọn tệp ở media của provider');
      expect(identical(c.read(mediaStorageProvider), media), isTrue);
    });

    test('AC-M4-2 media thứ hai trong container khác không bị đụng (mỗi container một media)', () async {
      final a = _container();
      final b = _container();

      final mediaA = a.read(mediaStorageProvider) as InMemoryMediaStorage;
      final mediaB = b.read(mediaStorageProvider) as InMemoryMediaStorage;
      await mediaA.saveBytes([1], extension: 'jpg');

      expect(mediaA.files, hasLength(1));
      expect(mediaB.files, isEmpty);
    });
  });

  // ═══════════════════════════════════════════════════════════════════════════
  // AC-M4-3 · override và vòng đời
  // ═══════════════════════════════════════════════════════════════════════════
  group('AC-M4-3 override', () {
    test('AC-M4-3 familyReaderProvider.overrideWithValue(FakeFamilyReader): chỉ đổi reader, familyRepository nguyên',
        () {
      final fake = FakeFamilyReader(sample.copyWith(household: sample.household.copyWith(name: 'Giả')));
      final c = _container(overrides: [familyReaderProvider.overrideWithValue(fake)]);

      final FamilyReader reader = c.read(familyReaderProvider);

      expect(identical(reader, fake), isTrue);
      expect(reader.snapshot().household.name, 'Giả');
      expect(c.read(familyRepositoryProvider).snapshot(), sample);
    });

    test('AC-M4-3 familyRepositoryProvider.overrideWithValue → familyReaderProvider trả CHÍNH bản override', () {
      final fakeRepo = _FakeFamilyRepository(sample);
      final c = _container(overrides: [familyRepositoryProvider.overrideWithValue(fakeRepo)]);

      expect(identical(c.read(familyReaderProvider), fakeRepo), isTrue);
    });

    test('AC-M4-3 mediaStorageProvider.overrideWithValue lan tới cả person và recording repository '
        '(mỗi đường dẫn xóa đúng 1 lần, không retry)', () async {
      final fake = _CountingMedia();
      final c = _container(overrides: [mediaStorageProvider.overrideWithValue(fake)]);
      final person = sample.personById(phongId)!;
      expect(
        await c.read(personRepositoryProvider).save(person.copyWith(photoPath: 'media/anh-di-m4.jpg')),
        isA<Ok<void>>(),
      );
      expect(await c.read(recordingRepositoryProvider).save(newRecording('media/am-di-m4.m4a')), isA<Ok<void>>());

      expect(await c.read(recordingRepositoryProvider).delete(_newRecordingId), isA<Ok<void>>());
      expect(await c.read(personRepositoryProvider).delete(person.id), isA<Ok<void>>());

      expect(identical(c.read(mediaStorageProvider), fake), isTrue);
      expect(fake.deleted.where((p) => p == 'media/am-di-m4.m4a'), hasLength(1));
      expect(fake.deleted.where((p) => p == 'media/anh-di-m4.jpg'), hasLength(1));
    });

    test('AC-M4-3 familyStoreProvider.overrideWithValue lan tới MỌI repository và familyReader '
        '(store mặc định không bị ghi)', () async {
      final custom = InMemoryFamilyStore(
        initial: sample.copyWith(household: sample.household.copyWith(name: 'Kho B')),
      );
      addTearDown(custom.dispose);
      final c = _container(overrides: [familyStoreProvider.overrideWithValue(custom)]);

      expect(identical(c.read(familyStoreProvider), custom), isTrue);
      expect(c.read(familyReaderProvider).snapshot().household.name, 'Kho B');
      expect(c.read(familyRepositoryProvider).snapshot().household.name, 'Kho B');
      for (final (label, write, seenInStore) in writes) {
        expect(seenInStore(custom), isFalse, reason: '$label: điều kiện đầu');

        final result = await write(c);

        expect(result, isA<Ok<void>>(), reason: '$label: $result');
        expect(seenInStore(custom), isTrue, reason: '$label phải ghi vào store đã override');
      }
      expect(
        c.read(inMemoryFamilyStoreProvider).snapshot,
        sample,
        reason: 'store mặc định (không bị override) không được dính ghi của repository',
      );
    });

    test('AC-M4-3 inMemoryFamilyStoreProvider.overrideWith lan tới MỌI repository và familyStoreProvider', () async {
      final custom = InMemoryFamilyStore(
        initial: sample.copyWith(household: sample.household.copyWith(name: 'Kho C')),
      );
      addTearDown(custom.dispose);
      final c = _container(overrides: [inMemoryFamilyStoreProvider.overrideWith((ref) => custom)]);

      expect(identical(c.read(inMemoryFamilyStoreProvider), custom), isTrue);
      expect(identical(c.read(familyStoreProvider), custom), isTrue);
      expect(c.read(familyReaderProvider).snapshot().household.name, 'Kho C');
      for (final (label, write, seenInStore) in writes) {
        expect(seenInStore(custom), isFalse, reason: '$label: điều kiện đầu');

        final result = await write(c);

        expect(result, isA<Ok<void>>(), reason: '$label: $result');
        expect(seenInStore(custom), isTrue, reason: '$label phải ghi vào store đã override');
      }
    });

    test('AC-M4-3 inMemoryFamilyStoreProvider.overrideWithValue (mẫu test CP1) lan tới mọi repository', () async {
      final custom = InMemoryFamilyStore(initial: sample);
      addTearDown(custom.dispose);
      final c = _container(overrides: [inMemoryFamilyStoreProvider.overrideWithValue(custom)]);

      for (final (label, write, seenInStore) in writes) {
        final result = await write(c);

        expect(result, isA<Ok<void>>(), reason: '$label: $result');
        expect(seenInStore(custom), isTrue, reason: label);
      }
    });
  });

  group('AC-M4-3 vòng đời: keepAlive và dispose', () {
    Future<void> expectKeepAlive<T extends Object>(ProviderContainer c, ProviderListenable<T> provider, String name) async {
      final subscription = c.listen<T>(provider, (_, _) {});
      final first = subscription.read();
      subscription.close();
      await pumpEventQueue();

      expect(identical(c.read(provider), first), isTrue, reason: '$name bị hủy khi hết listener (không keepAlive)');
    }

    test('AC-M4-3 cả 10 provider keepAlive: hết listener vẫn giữ nguyên instance', () async {
      final c = _container();

      await expectKeepAlive(c, inMemoryFamilyStoreProvider, 'inMemoryFamilyStoreProvider');
      await expectKeepAlive(c, familyStoreProvider, 'familyStoreProvider');
      await expectKeepAlive(c, familyRepositoryProvider, 'familyRepositoryProvider');
      await expectKeepAlive(c, familyReaderProvider, 'familyReaderProvider');
      await expectKeepAlive(c, personRepositoryProvider, 'personRepositoryProvider');
      await expectKeepAlive(c, deathDateRepositoryProvider, 'deathDateRepositoryProvider');
      await expectKeepAlive(c, recordingRepositoryProvider, 'recordingRepositoryProvider');
      await expectKeepAlive(c, familyRulesRepositoryProvider, 'familyRulesRepositoryProvider');
      await expectKeepAlive(c, reminderRepositoryProvider, 'reminderRepositoryProvider');
      await expectKeepAlive(c, mediaStorageProvider, 'mediaStorageProvider');
    });

    test('AC-M4-3 store không bị đóng khi hết listener: ghi vẫn Ok sau khi mọi listener đã hủy', () async {
      final c = _container();
      final subscription = c.listen(inMemoryFamilyStoreProvider, (_, _) {});
      final store = subscription.read();
      subscription.close();
      await pumpEventQueue();

      expect(store.updateReminders((r) => [...r, _reminder]), isA<Ok<void>>());
      expect(store.reminders, [_reminder]);
    });

    test('AC-M4-3 dispose container → store bị dispose: ghi qua MỌI repository → Err(Unknown), dữ liệu cuối còn đọc được',
        () async {
      final c = ProviderContainer();
      final store = c.read(inMemoryFamilyStoreProvider);
      final reader = c.read(familyReaderProvider);
      // Dựng sẵn mọi repository trước khi dispose (đọc sau dispose sẽ ném lỗi của container, không phải của store).
      final repos = (
        family: c.read(familyRepositoryProvider),
        person: c.read(personRepositoryProvider),
        death: c.read(deathDateRepositoryProvider),
        recording: c.read(recordingRepositoryProvider),
        rules: c.read(familyRulesRepositoryProvider),
        reminder: c.read(reminderRepositoryProvider),
      );
      expect(await repos.person.save(sample.personById(khangId)!.copyWith(hometown: 'Trước dispose')), isA<Ok<void>>());

      c.dispose();

      final results = <String, Result<void>>{
        'family': await repos.family.replaceAll(sample),
        'person': await repos.person.save(sample.personById(khangId)!.copyWith(hometown: 'Sau dispose')),
        'death': await repos.death.saveSource(
          const DateSource(id: 'src-sau-dispose', personId: dinhId, kind: DateSourceKind.oral),
        ),
        'recording': await repos.recording.save(newRecording('media/sau-dispose.m4a')),
        'rules': await repos.rules.saveHousehold(sample.household.copyWith(name: 'Sau dispose')),
        'reminder': await repos.reminder.save(_reminder),
      };
      for (final entry in results.entries) {
        expect(entry.value, isA<Err<void>>(), reason: '${entry.key}: ghi sau dispose phải Err');
        expect((entry.value as Err<void>).failure, isA<Unknown>(), reason: entry.key);
      }
      expect(store.snapshot.personById(khangId)!.hometown, 'Trước dispose', reason: 'dữ liệu cuối còn đọc được, không đổi');
      expect(reader.snapshot().personById(khangId)!.hometown, 'Trước dispose');
      expect(store.reminders, isEmpty);
    });

    test('AC-M4-3 store do test sở hữu (familyStoreProvider.overrideWithValue) KHÔNG bị dispose cùng container', () async {
      final custom = InMemoryFamilyStore(initial: sample);
      addTearDown(custom.dispose);
      final c = ProviderContainer(overrides: [familyStoreProvider.overrideWithValue(custom)]);
      c.read(familyRulesRepositoryProvider);

      c.dispose();

      expect(custom.updateReminders((r) => [...r, _reminder]), isA<Ok<void>>());
    });

    test('AC-M4-3 gọi store.dispose() lần nữa sau khi container đã dispose không ném (dispose idempotent)', () async {
      final c = ProviderContainer();
      final store = c.read(inMemoryFamilyStoreProvider);

      c.dispose();

      await expectLater(store.dispose(), completes);
      expect(store.updateReminders((r) => r), isA<Err<void>>());
    });
  });

  // ═══════════════════════════════════════════════════════════════════════════
  // CP2-E (BỔ SUNG, không đổi assertion ở trên) · Q8' fail-fast release / fallback debug
  //
  // API mới (xem đầu test/app/dependency_injection/bootstrap_test.dart): biến top-level `isReleaseBuild`
  // (`bool Function()`, gán lại được) ở family_data_providers.dart; familyStoreProvider/mediaStorageProvider ném
  // StateError khi `isReleaseBuild()` mà KHÔNG có override; debug/test giữ nguyên hành vi CP1 (InMemory + sampleFamily).
  // RED hợp lệ: `isReleaseBuild` chưa tồn tại → lỗi biên dịch undefined_identifier.
  // ═══════════════════════════════════════════════════════════════════════════
  group("Q8' fail-fast release, fallback debug (CP2-E)", () {
    late bool Function() originalReleaseCheck;
    setUp(() => originalReleaseCheck = isReleaseBuild);
    tearDown(() => isReleaseBuild = originalReleaseCheck);

    Matcher failsFastAbout(String providerName) => throwsA(
      predicate<Object>(
        (e) => e.toString().contains(providerName) && e.toString().toLowerCase().contains('override'),
        'lỗi rõ ràng nêu "$providerName" và "override"',
      ),
    );

    test("Q8' mặc định dưới flutter test (debug) isReleaseBuild() == false", () {
      expect(isReleaseBuild(), isFalse);
    });

    test("Q8' debug (isReleaseBuild() == false): giữ hành vi CP1 — familyStore = inMemoryFamilyStore (sampleFamily), "
        'mediaStorage = InMemoryMediaStorage, không ném', () {
      isReleaseBuild = () => false;
      final c = _container();

      expect(identical(c.read(familyStoreProvider), c.read(inMemoryFamilyStoreProvider)), isTrue);
      expect(c.read(familyStoreProvider).snapshot, sample);
      expect(c.read(familyReaderProvider).snapshot(), sample);
      expect(c.read(mediaStorageProvider), isA<InMemoryMediaStorage>());
    });

    test("Q8' release + KHÔNG override: đọc familyStoreProvider ném lỗi rõ ràng và KHÔNG dựng InMemoryFamilyStore",
        () {
      isReleaseBuild = () => true;
      final built = _BuiltNames();
      final c = ProviderContainer(observers: [built]);
      addTearDown(c.dispose);

      expect(() => c.read(familyStoreProvider), failsFastAbout('familyStoreProvider'));
      expect(built.names, isNot(contains('inMemoryFamilyStoreProvider')), reason: 'không fallback in-memory');
    });

    test("Q8' release + KHÔNG override: đọc mediaStorageProvider ném lỗi rõ ràng, không trả InMemoryMediaStorage", () {
      isReleaseBuild = () => true;
      final c = _container();

      expect(() => c.read(mediaStorageProvider), failsFastAbout('mediaStorageProvider'));
    });

    test("Q8' release + KHÔNG override: provider phụ thuộc (repository, reader) cũng ném, không dữ liệu giả", () {
      isReleaseBuild = () => true;
      final c = _container();

      expect(() => c.read(familyRepositoryProvider), throwsA(anything));
      expect(() => c.read(familyReaderProvider), throwsA(anything));
      expect(() => c.read(personRepositoryProvider), throwsA(anything));
      expect(() => c.read(reminderRepositoryProvider), throwsA(anything));
    });

    test("Q8' release + CÓ override familyStore và mediaStorage: không ném, repository ghi vào đúng store override, "
        'InMemoryFamilyStore không được dựng', () async {
      isReleaseBuild = () => true;
      final custom = InMemoryFamilyStore(initial: sample);
      addTearDown(custom.dispose);
      final fakeMedia = _CountingMedia();
      final built = _BuiltNames();
      final c = ProviderContainer(
        overrides: [
          familyStoreProvider.overrideWithValue(custom),
          mediaStorageProvider.overrideWithValue(fakeMedia),
        ],
        observers: [built],
      );
      addTearDown(c.dispose);

      expect(identical(c.read(familyStoreProvider), custom), isTrue);
      expect(identical(c.read(mediaStorageProvider), fakeMedia), isTrue);
      final result = await c.read(personRepositoryProvider).save(sample.personById(khangId)!.copyWith(hometown: 'Huế Q8'));

      expect(result, isA<Ok<void>>(), reason: '$result');
      expect(custom.snapshot.personById(khangId)!.hometown, 'Huế Q8');
      expect(built.names, isNot(contains('inMemoryFamilyStoreProvider')));
    });

    test("Q8' release không đổi tên/số lượng/identity: vẫn 10 provider keepAlive, inMemoryFamilyStoreProvider còn nguyên",
        () {
      isReleaseBuild = () => true;

      expect(inMemoryFamilyStoreProvider.name, 'inMemoryFamilyStoreProvider');
      expect(familyStoreProvider.name, 'familyStoreProvider');
      expect(mediaStorageProvider.name, 'mediaStorageProvider');
      expect(familyStoreProvider.isAutoDispose, isFalse);
      expect(mediaStorageProvider.isAutoDispose, isFalse);
      expect(familyStoreProvider, isA<FamilyStoreProvider>());
      expect(mediaStorageProvider, isA<MediaStorageProvider>());
    });
  });
}

/// Ghi tên các provider được dựng trong container (chứng minh in-memory không bao giờ được dựng ở release).
final class _BuiltNames extends ProviderObserver {
  final List<String> names = [];

  @override
  void didAddProvider(ProviderObserverContext context, Object? value) {
    names.add(context.provider.name ?? '${context.provider.runtimeType}');
  }
}

/// FamilyRepository giả (cài interface Domain) để override familyRepositoryProvider.
final class _FakeFamilyRepository implements FamilyRepository {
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
