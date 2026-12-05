// Story 1.3 · M1 Domain Extraction (RED) · hợp đồng 7 interface ở domain/repositories/.
//
// Import CANONICAL (package:nepnha/domain/...). Cài đặt InMemory* của CP1 vẫn ở
// lib/data/ (M2 mới dời), nên test dùng chúng gán vào kiểu canonical để chứng
// minh cài đặt CP1 thỏa interface đã dời.
//
// Cách bắt đổi chữ ký (named/required/nullability/Future/Stream):
//   * mỗi interface có một fake `implements` với chữ ký ĐÚNG như CP1: nếu
//     interface đổi (thêm/bớt method, đổi kiểu trả về hẹp hơn, đổi tham số), fake
//     không biên dịch;
//   * hàm `*Signatures` gán tear-off của interface vào biến kiểu hàm tường minh:
//     bắt chiều ngược lại. Hai chiều cộng lại = chữ ký bằng nhau.
//
// Ghi chú về `exportSnapshot`: source CP1 khai báo
// `Future<FamilySnapshot> exportSnapshot()` (KHÔNG bọc Result); `replaceAll` trả
// `Future<Result<void>>`. Test khóa đúng chữ ký thực của source.
//
// RED hợp lệ ở baseline 0138369: biên dịch lỗi vì các URI domain/* chưa tồn tại.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/app/dependency_injection/death_date_providers.dart'
    show deathDateRepositoryProvider;
import 'package:nepnha/app/dependency_injection/family_data_providers.dart'
    show familyReaderProvider, familyRepositoryProvider;
import 'package:nepnha/app/dependency_injection/family_rules_providers.dart'
    show familyRulesRepositoryProvider;
import 'package:nepnha/app/dependency_injection/media_storage_providers.dart'
    show mediaStorageProvider;
import 'package:nepnha/app/dependency_injection/person_providers.dart'
    show personRepositoryProvider;
import 'package:nepnha/app/dependency_injection/recording_providers.dart'
    show recordingRepositoryProvider;
import 'package:nepnha/app/dependency_injection/reminder_providers.dart'
    show reminderRepositoryProvider;
import 'package:nepnha/data/repositories/store_death_date_repository.dart'
    show InMemoryDeathDateRepository;
import 'package:nepnha/data/repositories/store_family_repository.dart'
    show InMemoryFamilyRepository;
import 'package:nepnha/data/repositories/store_family_rules_repository.dart'
    show InMemoryFamilyRulesRepository;
import 'package:nepnha/data/repositories/store_person_repository.dart'
    show InMemoryPersonRepository;
import 'package:nepnha/data/repositories/store_recording_repository.dart'
    show InMemoryRecordingRepository;
import 'package:nepnha/data/repositories/store_reminder_repository.dart'
    show InMemoryReminderRepository;
import 'package:nepnha/data/stores/in_memory_family_store.dart'
    show InMemoryFamilyStore;
import 'package:nepnha/domain/entities/media_cleanup_incomplete.dart';
import 'package:nepnha/domain/entities/stored_reminder.dart';
import 'package:nepnha/domain/repositories/death_date_repository.dart';
import 'package:nepnha/domain/repositories/family_repository.dart';
import 'package:nepnha/domain/repositories/family_rules_repository.dart';
import 'package:nepnha/domain/repositories/media_storage.dart';
import 'package:nepnha/domain/repositories/person_repository.dart';
import 'package:nepnha/domain/repositories/recording_repository.dart';
import 'package:nepnha/domain/repositories/reminder_repository.dart';
import 'package:nepnha/infrastructure/storage/in_memory_media_storage.dart'
    show InMemoryMediaStorage;
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Fake `implements` interface canonical: chữ ký phải khớp CP1 từng ký tự.
// ─────────────────────────────────────────────────────────────────────────────

final class _FakeFamilyRepository implements FamilyRepository {
  @override
  FamilySnapshot snapshot() => throw UnimplementedError();

  @override
  Stream<FamilySnapshot> watch() => throw UnimplementedError();

  @override
  Future<FamilySnapshot> exportSnapshot() => throw UnimplementedError();

  @override
  Future<Result<void>> replaceAll(FamilySnapshot s) => throw UnimplementedError();
}

final class _FakePersonRepository implements PersonRepository {
  @override
  Future<Result<Person?>> byId(String id) => throw UnimplementedError();

  @override
  Future<Result<List<Person>>> all() => throw UnimplementedError();

  @override
  Stream<List<Person>> watchAll() => throw UnimplementedError();

  @override
  Stream<Person?> watchById(String id) => throw UnimplementedError();

  @override
  Future<Result<void>> save(Person p) => throw UnimplementedError();

  @override
  Future<Result<void>> delete(String id) => throw UnimplementedError();

  @override
  Stream<List<Marriage>> watchMarriages() => throw UnimplementedError();

  @override
  Future<Result<void>> saveMarriage(Marriage m) => throw UnimplementedError();

  @override
  Future<Result<void>> deleteMarriage(String id) => throw UnimplementedError();
}

final class _FakeDeathDateRepository implements DeathDateRepository {
  @override
  Future<Result<DeathDate?>> byPerson(String personId) =>
      throw UnimplementedError();

  @override
  Stream<DeathDate?> watchByPerson(String personId) =>
      throw UnimplementedError();

  @override
  Stream<List<DeathDate>> watchAll() => throw UnimplementedError();

  @override
  Future<Result<void>> save(DeathDate d) => throw UnimplementedError();

  @override
  Future<Result<void>> delete(String personId) => throw UnimplementedError();

  @override
  Stream<List<DateSource>> watchSources(String personId) =>
      throw UnimplementedError();

  @override
  Future<Result<void>> saveSource(DateSource s) => throw UnimplementedError();

  @override
  Future<Result<void>> deleteSource(String id) => throw UnimplementedError();
}

final class _FakeRecordingRepository implements RecordingRepository {
  @override
  Future<Result<Recording?>> byId(String id) => throw UnimplementedError();

  @override
  Stream<List<Recording>> watchAll() => throw UnimplementedError();

  @override
  Stream<List<Recording>> watchBySubject(String subjectId) =>
      throw UnimplementedError();

  @override
  Future<Result<void>> save(Recording r) => throw UnimplementedError();

  @override
  Future<Result<void>> delete(String id) => throw UnimplementedError();
}

final class _FakeFamilyRulesRepository implements FamilyRulesRepository {
  @override
  Future<Result<Household>> household() => throw UnimplementedError();

  @override
  Stream<Household> watchHousehold() => throw UnimplementedError();

  @override
  Future<Result<void>> saveHousehold(Household h) => throw UnimplementedError();

  @override
  Future<Result<FamilyRules>> rules() => throw UnimplementedError();

  @override
  Stream<FamilyRules> watchRules() => throw UnimplementedError();

  @override
  Future<Result<void>> saveRules(FamilyRules r) => throw UnimplementedError();

  @override
  Stream<List<CustomRule>> watchCustomRules() => throw UnimplementedError();

  @override
  Future<Result<void>> saveCustomRule(CustomRule c) =>
      throw UnimplementedError();

  @override
  Future<Result<void>> deleteCustomRule(String id) => throw UnimplementedError();
}

final class _FakeReminderRepository implements ReminderRepository {
  @override
  Future<Result<List<StoredReminder>>> all() => throw UnimplementedError();

  @override
  Stream<List<StoredReminder>> watchAll() => throw UnimplementedError();

  @override
  Future<Result<void>> save(StoredReminder r) => throw UnimplementedError();

  @override
  Future<Result<void>> delete(String id) => throw UnimplementedError();

  @override
  Future<Result<void>> replaceAll(List<StoredReminder> rs) =>
      throw UnimplementedError();
}

/// MediaStorage giả: mọi `delete` lỗi, để kiểm kiểu MediaCleanupIncomplete.
final class _FakeMediaStorage implements MediaStorage {
  final deleted = <String>[];

  @override
  Future<Result<String>> saveBytes(
    List<int> bytes, {
    required String extension,
  }) => throw UnimplementedError();

  @override
  Future<Result<String>> importFile(String sourcePath) =>
      throw UnimplementedError();

  @override
  Future<Result<String>> absolutePath(String relativePath) =>
      throw UnimplementedError();

  @override
  Future<bool> exists(String relativePath) => throw UnimplementedError();

  @override
  Future<Result<void>> delete(String relativePath) async {
    deleted.add(relativePath);
    return const Err(Unknown('xóa lỗi giả lập'));
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Ghim chữ ký: tear-off của interface gán được vào kiểu hàm tường minh.
// ─────────────────────────────────────────────────────────────────────────────

List<Object> _familySignatures(FamilyRepository r) {
  final FamilySnapshot Function() snapshot = r.snapshot;
  final Stream<FamilySnapshot> Function() watch = r.watch;
  final Future<FamilySnapshot> Function() exportSnapshot = r.exportSnapshot;
  final Future<Result<void>> Function(FamilySnapshot) replaceAll = r.replaceAll;
  return [snapshot, watch, exportSnapshot, replaceAll];
}

List<Object> _personSignatures(PersonRepository r) {
  final Future<Result<Person?>> Function(String) byId = r.byId;
  final Future<Result<List<Person>>> Function() all = r.all;
  final Stream<List<Person>> Function() watchAll = r.watchAll;
  final Stream<Person?> Function(String) watchById = r.watchById;
  final Future<Result<void>> Function(Person) save = r.save;
  final Future<Result<void>> Function(String) delete = r.delete;
  final Stream<List<Marriage>> Function() watchMarriages = r.watchMarriages;
  final Future<Result<void>> Function(Marriage) saveMarriage = r.saveMarriage;
  final Future<Result<void>> Function(String) deleteMarriage = r.deleteMarriage;
  return [
    byId,
    all,
    watchAll,
    watchById,
    save,
    delete,
    watchMarriages,
    saveMarriage,
    deleteMarriage,
  ];
}

List<Object> _deathDateSignatures(DeathDateRepository r) {
  final Future<Result<DeathDate?>> Function(String) byPerson = r.byPerson;
  final Stream<DeathDate?> Function(String) watchByPerson = r.watchByPerson;
  final Stream<List<DeathDate>> Function() watchAll = r.watchAll;
  final Future<Result<void>> Function(DeathDate) save = r.save;
  final Future<Result<void>> Function(String) delete = r.delete;
  final Stream<List<DateSource>> Function(String) watchSources = r.watchSources;
  final Future<Result<void>> Function(DateSource) saveSource = r.saveSource;
  final Future<Result<void>> Function(String) deleteSource = r.deleteSource;
  return [
    byPerson,
    watchByPerson,
    watchAll,
    save,
    delete,
    watchSources,
    saveSource,
    deleteSource,
  ];
}

List<Object> _recordingSignatures(RecordingRepository r) {
  final Future<Result<Recording?>> Function(String) byId = r.byId;
  final Stream<List<Recording>> Function() watchAll = r.watchAll;
  final Stream<List<Recording>> Function(String) watchBySubject =
      r.watchBySubject;
  final Future<Result<void>> Function(Recording) save = r.save;
  final Future<Result<void>> Function(String) delete = r.delete;
  return [byId, watchAll, watchBySubject, save, delete];
}

List<Object> _familyRulesSignatures(FamilyRulesRepository r) {
  final Future<Result<Household>> Function() household = r.household;
  final Stream<Household> Function() watchHousehold = r.watchHousehold;
  final Future<Result<void>> Function(Household) saveHousehold =
      r.saveHousehold;
  final Future<Result<FamilyRules>> Function() rules = r.rules;
  final Stream<FamilyRules> Function() watchRules = r.watchRules;
  final Future<Result<void>> Function(FamilyRules) saveRules = r.saveRules;
  final Stream<List<CustomRule>> Function() watchCustomRules =
      r.watchCustomRules;
  final Future<Result<void>> Function(CustomRule) saveCustomRule =
      r.saveCustomRule;
  final Future<Result<void>> Function(String) deleteCustomRule =
      r.deleteCustomRule;
  return [
    household,
    watchHousehold,
    saveHousehold,
    rules,
    watchRules,
    saveRules,
    watchCustomRules,
    saveCustomRule,
    deleteCustomRule,
  ];
}

List<Object> _reminderSignatures(ReminderRepository r) {
  final Future<Result<List<StoredReminder>>> Function() all = r.all;
  final Stream<List<StoredReminder>> Function() watchAll = r.watchAll;
  final Future<Result<void>> Function(StoredReminder) save = r.save;
  final Future<Result<void>> Function(String) delete = r.delete;
  final Future<Result<void>> Function(List<StoredReminder>) replaceAll =
      r.replaceAll;
  return [all, watchAll, save, delete, replaceAll];
}

List<Object> _mediaSignatures(MediaStorage r) {
  final Future<Result<String>> Function(List<int>, {required String extension})
  saveBytes = r.saveBytes;
  final Future<Result<String>> Function(String) importFile = r.importFile;
  final Future<Result<String>> Function(String) absolutePath = r.absolutePath;
  final Future<bool> Function(String) exists = r.exists;
  final Future<Result<void>> Function(String) delete = r.delete;
  return [saveBytes, importFile, absolutePath, exists, delete];
}

// ─────────────────────────────────────────────────────────────────────────────

Future<T> _first<T>(Stream<T> s) => s.first.timeout(const Duration(seconds: 2));

void main() {
  final sample = sampleFamily();

  late InMemoryFamilyStore store;
  late InMemoryMediaStorage media;

  setUp(() {
    store = InMemoryFamilyStore(initial: sampleFamily());
    media = InMemoryMediaStorage();
  });

  tearDown(() => store.dispose());

  group('M1 chữ ký 7 interface khớp CP1 (fake implements + ghim tear-off)', () {
    test('M1 FamilyRepository: 4 thành viên, snapshot() đồng bộ', () {
      final FamilyRepository fake = _FakeFamilyRepository();

      expect(_familySignatures(fake), hasLength(4));
    });

    test('M1 PersonRepository: 9 thành viên', () {
      final PersonRepository fake = _FakePersonRepository();

      expect(_personSignatures(fake), hasLength(9));
    });

    test('M1 DeathDateRepository: 8 thành viên', () {
      final DeathDateRepository fake = _FakeDeathDateRepository();

      expect(_deathDateSignatures(fake), hasLength(8));
    });

    test('M1 RecordingRepository: 5 thành viên', () {
      final RecordingRepository fake = _FakeRecordingRepository();

      expect(_recordingSignatures(fake), hasLength(5));
    });

    test('M1 FamilyRulesRepository: 9 thành viên', () {
      final FamilyRulesRepository fake = _FakeFamilyRulesRepository();

      expect(_familyRulesSignatures(fake), hasLength(9));
    });

    test('M1 ReminderRepository: 5 thành viên', () {
      final ReminderRepository fake = _FakeReminderRepository();

      expect(_reminderSignatures(fake), hasLength(5));
    });

    test('M1 MediaStorage: 5 thành viên, saveBytes có tham số có tên '
        'bắt buộc `extension`', () {
      final MediaStorage fake = _FakeMediaStorage();

      expect(_mediaSignatures(fake), hasLength(5));
    });

    test('M1 FamilyRepository gán được vào FamilyReader của nepnha_core '
        '(fake chỉ implements FamilyRepository)', () {
      final FamilyRepository fake = _FakeFamilyRepository();

      final FamilyReader reader = fake;

      expect(reader, same(fake));
      expect(reader, isA<FamilyReader>());
    });
  });

  group('M1 cài đặt InMemory* của CP1 thỏa interface canonical', () {
    test('M1 gán được mọi InMemory* vào kiểu canonical tương ứng', () {
      final FamilyRepository family = InMemoryFamilyRepository(store);
      final PersonRepository person = InMemoryPersonRepository(store, media);
      final DeathDateRepository death = InMemoryDeathDateRepository(store);
      final RecordingRepository recording = InMemoryRecordingRepository(
        store,
        media,
      );
      final FamilyRulesRepository rules = InMemoryFamilyRulesRepository(store);
      final ReminderRepository reminder = InMemoryReminderRepository(store);
      final MediaStorage storage = media;

      expect(
        <Object>[family, person, death, recording, rules, reminder, storage],
        hasLength(7),
      );
      expect(family, isA<FamilyReader>());
    });

    test('M1 FamilyRepository.snapshot() trả FamilySnapshot đồng bộ '
        '(không phải Future)', () {
      final FamilyRepository repo = InMemoryFamilyRepository(store);

      final FamilySnapshot s = repo.snapshot();

      expect(s, sample);
      expect(repo.snapshot(), isNot(isA<Future<Object?>>()));
    });

    test('M1 FamilyRepository.watch() là Stream, phát snapshot hiện tại ngay '
        'khi nghe rồi mỗi lần đổi', () async {
      final FamilyRepository repo = InMemoryFamilyRepository(store);
      final Stream<FamilySnapshot> stream = repo.watch();
      final seen = <FamilySnapshot>[];
      final sub = stream.listen(seen.add);
      addTearDown(sub.cancel);

      expect(await _first(repo.watch()), sample);
      await pumpEventQueue();
      expect(seen, [sample]);

      final changed = sample.copyWith(
        household: sample.household.copyWith(name: 'Nhà đổi'),
      );
      expect(await repo.replaceAll(changed), isA<Ok<void>>());
      await pumpEventQueue();

      expect(seen, [sample, changed]);
    });

    test('M1 exportSnapshot() trả Future<FamilySnapshot> (không bọc Result)',
        () async {
      final FamilyRepository repo = InMemoryFamilyRepository(store);

      final Future<FamilySnapshot> pending = repo.exportSnapshot();
      final FamilySnapshot exported = await pending;

      expect(exported, sample);
    });

    test('M1 replaceAll trả Result<void>: hợp lệ → Ok và đổi snapshot; vi phạm '
        'toàn vẹn → Err(Unknown), dữ liệu cũ nguyên, không phát', () async {
      final FamilyRepository repo = InMemoryFamilyRepository(store);
      final seen = <FamilySnapshot>[];
      final sub = repo.watch().listen(seen.add);
      addTearDown(sub.cancel);
      await pumpEventQueue();

      final Result<void> bad = await repo.replaceAll(
        sample.copyWith(persons: [...sample.persons, sample.persons.first]),
      );
      await pumpEventQueue();

      expect(bad, isA<Err<void>>());
      expect((bad as Err<void>).failure, isA<Unknown>());
      expect(repo.snapshot(), sample);
      expect(seen, [sample]);

      final changed = sample.copyWith(
        household: sample.household.copyWith(name: 'Nhà mới'),
      );
      final Result<void> good = await repo.replaceAll(changed);

      expect(good, isA<Ok<void>>());
      expect(repo.snapshot(), changed);
    });

    test('M1 PersonRepository: byId vắng → Ok(null); all/watchAll khớp snapshot; '
        'save cha mẹ không tồn tại → Err; delete id vắng → Ok', () async {
      final PersonRepository repo = InMemoryPersonRepository(store, media);

      final missing = await repo.byId('khong-co');
      final all = await repo.all();
      final orphan = sample.persons.first.copyWith(fatherId: 'khong-co');

      expect(missing, isA<Ok<Person?>>());
      expect((missing as Ok<Person?>).value, isNull);
      expect((all as Ok<List<Person>>).value, sample.persons);
      expect(await _first(repo.watchAll()), sample.persons);
      expect(await _first(repo.watchById(sample.persons.first.id)), sample.persons.first);
      expect(await _first(repo.watchById('khong-co')), isNull);
      expect(await _first(repo.watchMarriages()), sample.marriages);
      expect(await repo.save(orphan), isA<Err<void>>());
      expect(await repo.delete('khong-co'), isA<Ok<void>>());
      expect(await repo.deleteMarriage('khong-co'), isA<Ok<void>>());
      expect(store.snapshot, sample);
    });

    test('M1 DeathDateRepository: byPerson vắng → Ok(null); stream phát ngay; '
        'save cho người không tồn tại → Err; delete vắng → Ok', () async {
      final DeathDateRepository repo = InMemoryDeathDateRepository(store);
      final existing = sample.deathDates.first;

      final missing = await repo.byPerson('khong-co');
      final found = await repo.byPerson(existing.personId);

      expect((missing as Ok<DeathDate?>).value, isNull);
      expect((found as Ok<DeathDate?>).value, existing);
      expect(await _first(repo.watchAll()), sample.deathDates);
      expect(await _first(repo.watchByPerson('khong-co')), isNull);
      expect(
        await _first(repo.watchSources(existing.personId)),
        sample.dateSources.where((d) => d.personId == existing.personId).toList(),
      );
      expect(await repo.save(existing.copyWith(personId: 'khong-co')), isA<Err<void>>());
      expect(await repo.delete('khong-co'), isA<Ok<void>>());
      expect(await repo.deleteSource('khong-co'), isA<Ok<void>>());
      expect(store.snapshot, sample);
    });

    test('M1 RecordingRepository: byId vắng → Ok(null); stream phát ngay; save '
        'với người kể không tồn tại → Err; delete vắng → Ok', () async {
      final RecordingRepository repo = InMemoryRecordingRepository(store, media);
      final existing = sample.recordings.single;

      final missing = await repo.byId('khong-co');
      final found = await repo.byId(existing.id);

      expect((missing as Ok<Recording?>).value, isNull);
      expect((found as Ok<Recording?>).value, existing);
      expect(await _first(repo.watchAll()), sample.recordings);
      expect(await _first(repo.watchBySubject('khong-co')), isEmpty);
      expect(await repo.save(existing.copyWith(tellerId: 'khong-co')), isA<Err<void>>());
      expect(await repo.delete('khong-co'), isA<Ok<void>>());
      expect(store.snapshot, sample);
    });

    test('M1 FamilyRulesRepository: household/rules khớp snapshot, stream phát '
        'ngay, saveRules lệch householdId → Err, deleteCustomRule vắng → Ok',
        () async {
      final FamilyRulesRepository repo = InMemoryFamilyRulesRepository(store);

      final household = await repo.household();
      final rules = await repo.rules();

      expect((household as Ok<Household>).value, sample.household);
      expect((rules as Ok<FamilyRules>).value, sample.familyRules);
      expect(await _first(repo.watchHousehold()), sample.household);
      expect(await _first(repo.watchRules()), sample.familyRules);
      expect(await _first(repo.watchCustomRules()), sample.customRules);
      expect(
        await repo.saveRules(sample.familyRules.copyWith(householdId: 'khac')),
        isA<Err<void>>(),
      );
      expect(await repo.deleteCustomRule('khong-co'), isA<Ok<void>>());
      expect(store.snapshot, sample);
    });

    test('M1 ReminderRepository dùng StoredReminder canonical: mặc định rỗng; '
        'save/delete/replaceAll; id trùng → Err, dữ liệu cũ nguyên', () async {
      final ReminderRepository repo = InMemoryReminderRepository(store);
      final r1 = StoredReminder(
        id: 'r1',
        kind: ReminderKind.gio,
        personId: sample.persons.first.id,
        solarDate: const SolarDate(2026, 12, 5),
        offsetDays: 0,
        scheduled: true,
      );
      final r2 = r1.copyWith(id: 'r2', kind: ReminderKind.holiday);

      expect((await repo.all() as Ok<List<StoredReminder>>).value, isEmpty);
      expect(await _first(repo.watchAll()), isEmpty);
      expect(await repo.save(r1), isA<Ok<void>>());
      expect(await repo.save(r2), isA<Ok<void>>());
      expect((await repo.all() as Ok<List<StoredReminder>>).value, [r1, r2]);

      final duplicate = await repo.replaceAll([r1, r1]);

      expect(duplicate, isA<Err<void>>());
      expect((await repo.all() as Ok<List<StoredReminder>>).value, [r1, r2]);
      expect(await repo.delete('r1'), isA<Ok<void>>());
      expect(await repo.delete('khong-co'), isA<Ok<void>>());
      expect((await repo.all() as Ok<List<StoredReminder>>).value, [r2]);
      expect(await repo.replaceAll([]), isA<Ok<void>>());
      expect((await repo.all() as Ok<List<StoredReminder>>).value, isEmpty);
    });

    test('M1 MediaStorage: saveBytes trả media/…, extension sai → Err; '
        'absolutePath/delete đường dẫn không hợp lệ → Err; exists sai → false',
        () async {
      final MediaStorage storage = media;

      final saved = await storage.saveBytes([1, 2], extension: 'jpg');
      final path = (saved as Ok<String>).value;

      expect(path, startsWith('media/'));
      expect(await storage.exists(path), isTrue);
      expect(await storage.exists('media/../x'), isFalse);
      expect(await storage.absolutePath(path), isA<Ok<String>>());
      expect(await storage.absolutePath('../x'), isA<Err<String>>());
      expect(await storage.saveBytes([1], extension: 'j/g'), isA<Err<String>>());
      expect(await storage.importFile('khong-co'), isA<Err<String>>());
      expect(await storage.delete('media/../x'), isA<Err<void>>());
      expect(await storage.delete(path), isA<Ok<void>>());
      expect(await storage.delete(path), isA<Ok<void>>(), reason: 'xóa lại vẫn Ok');
      expect(await storage.exists(path), isFalse);
    });
  });

  group('M1 contract MediaCleanupIncomplete qua kiểu canonical', () {
    test('M1 PersonRepository.delete + MediaStorage.delete lỗi → '
        'Err(Unknown(MediaCleanupIncomplete[ảnh])); bản ghi đã xóa, không rollback',
        () async {
      final fake = _FakeMediaStorage();
      final PersonRepository repo = InMemoryPersonRepository(store, fake);
      final person = sample.personById(phongId)!;
      const photo = 'media/anh-loi.jpg';
      expect(await repo.save(person.copyWith(photoPath: photo)), isA<Ok<void>>());

      final Result<void> result = await repo.delete(person.id);

      expect(result, isA<Err<void>>());
      final failure = (result as Err<void>).failure;
      expect(failure, isA<Unknown>());
      final cause = (failure as Unknown).cause;
      expect(cause, isA<MediaCleanupIncomplete>());
      expect((cause as MediaCleanupIncomplete).failedPaths, contains(photo));
      expect(store.snapshot.personById(person.id), isNull);
      expect(fake.deleted.where((p) => p == photo), hasLength(1),
          reason: 'mỗi path chỉ xóa một lần, không retry');
    });

    test('M1 RecordingRepository.delete + MediaStorage.delete lỗi → '
        'Err(Unknown(MediaCleanupIncomplete[tệp ghi âm]))', () async {
      final fake = _FakeMediaStorage();
      final RecordingRepository repo = InMemoryRecordingRepository(store, fake);
      final recording = sample.recordings.single;

      final Result<void> result = await repo.delete(recording.id);

      final cause = ((result as Err<void>).failure as Unknown).cause;
      expect(cause, isA<MediaCleanupIncomplete>());
      expect(
        (cause as MediaCleanupIncomplete).failedPaths,
        [recording.filePath],
      );
      expect(store.snapshot.recordings, isEmpty);
      expect(fake.deleted, [recording.filePath]);
    });
  });

  group('M1 provider (đường dẫn cũ) trả về kiểu canonical', () {
    late ProviderContainer container;

    setUp(() {
      container = ProviderContainer();
      addTearDown(container.dispose);
    });

    test('M1 mỗi provider repository gán được vào interface canonical', () {
      final FamilyRepository family = container.read(familyRepositoryProvider);
      final FamilyReader reader = container.read(familyReaderProvider);
      final PersonRepository person = container.read(personRepositoryProvider);
      final DeathDateRepository death = container.read(
        deathDateRepositoryProvider,
      );
      final RecordingRepository recording = container.read(
        recordingRepositoryProvider,
      );
      final FamilyRulesRepository rules = container.read(
        familyRulesRepositoryProvider,
      );
      final ReminderRepository reminder = container.read(
        reminderRepositoryProvider,
      );
      final MediaStorage storage = container.read(mediaStorageProvider);

      expect(identical(reader, family), isTrue,
          reason: 'familyReaderProvider và familyRepositoryProvider cùng đối tượng');
      expect(
        <Object>[person, death, recording, rules, reminder, storage],
        hasLength(6),
      );
      expect(family.snapshot(), sample);
    });
  });
}
