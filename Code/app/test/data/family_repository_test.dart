// PKG-D1 checkpoint 1 · Story 1.3 AC#2 (repository + provider), AC#3 (FamilyRepository:
// snapshot khớp sample_family.dart, replaceAll lỗi thì dữ liệu cũ còn nguyên), AC#5 (test in-memory
// 25 người). Viết từ AC + hợp đồng PKG-D1.cp1 trước khi có mã sản phẩm (RED).
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/app/dependency_injection/person_providers.dart';
import 'package:nepnha/data/repositories/store_family_repository.dart';
import 'package:nepnha/data/stores/in_memory_family_store.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import 'data_test_helpers.dart';

void main() {
  group('AC#3 AC#5 snapshot qua provider', () {
    test('AC#3 AC#5 snapshot có 25 người và == sampleFamily()', () {
      final container = makeContainer();
      final repo = container.read(familyRepositoryProvider);

      final snap = repo.snapshot();

      expect(snap.persons, hasLength(25));
      expect(snap, equals(sampleFamily()));
    });

    test('AC#2 familyReaderProvider trả FamilyReader cùng dữ liệu với familyRepositoryProvider', () {
      final container = makeContainer();
      final reader = container.read(familyReaderProvider);
      final repo = container.read(familyRepositoryProvider);

      expect(reader, isA<FamilyReader>());
      expect(reader.snapshot(), equals(repo.snapshot()));
      expect(identical(reader, repo), isTrue,
          reason: 'hợp đồng: familyReaderProvider trả cùng repository');
    });

    test('AC#2 inMemoryFamilyStoreProvider trả InMemoryFamilyStore, repository là InMemoryFamilyRepository', () {
      final container = makeContainer();

      expect(container.read(inMemoryFamilyStoreProvider), isA<InMemoryFamilyStore>());
      expect(container.read(familyRepositoryProvider), isA<InMemoryFamilyRepository>());
    });

    test('AC#3 exportSnapshot() == snapshot() == sampleFamily()', () async {
      final container = makeContainer();
      final repo = container.read(familyRepositoryProvider);

      final exported = await repo.exportSnapshot();

      expect(exported, equals(repo.snapshot()));
      expect(exported, equals(sampleFamily()));
    });

    test('AC#3 InMemoryFamilyStore(initial:) + InMemoryFamilyRepository dùng trực tiếp', () {
      final initial = sampleFamily().copyWith(
        persons: sampleFamily().persons.take(2).toList(),
        marriages: [sampleFamily().marriages.first],
        deathDates: sampleFamily().deathDates.take(2).toList(),
        dateSources: const [],
        recordings: const [],
      );
      final repo = InMemoryFamilyRepository(InMemoryFamilyStore(initial: initial));

      expect(repo.snapshot(), equals(initial));
    });
  });

  group('AC#2 watch()', () {
    test('AC#2 watch() phát giá trị hiện tại ngay khi nghe rồi phát snapshot mới sau replaceAll', () async {
      final container = makeContainer();
      final repo = container.read(familyRepositoryProvider);
      final rec = Recorder(repo.watch());

      await flush();
      expect(rec.values, equals([sampleFamily()]));

      final next = sampleFamily().copyWith(
        household: sampleFamily().household.copyWith(name: 'Nhà họ Trần (đổi tên)'),
      );
      okValue(await repo.replaceAll(next));
      await flush();

      expect(rec.values, equals([sampleFamily(), next]));
      expect(rec.errors, isEmpty);
    });

    test('AC#2 watch() phát snapshot mới khi PersonRepository (cùng store) đổi dữ liệu', () async {
      final container = makeContainer();
      final repo = container.read(familyRepositoryProvider);
      final persons = container.read(personRepositoryProvider);
      final rec = Recorder(repo.watch());
      await flush();

      const added = Person(id: newPersonId, fullName: 'Trần Văn Mới', gender: Gender.male);
      okValue(await persons.save(added));
      await flush();

      expect(rec.values, hasLength(2));
      expect(rec.values.last.persons, hasLength(26));
      expect(rec.values.last.personById(newPersonId), equals(added));
      expect(repo.snapshot(), equals(rec.values.last));
    });
  });

  group('AC#3 replaceAll hợp lệ', () {
    test('AC#3 replaceAll snapshot hợp lệ → Ok và snapshot() trả dữ liệu mới', () async {
      final container = makeContainer();
      final repo = container.read(familyRepositoryProvider);
      final s = sampleFamily();
      final next = s.copyWith(
        persons: [
          ...s.persons,
          const Person(id: newPersonId, fullName: 'Trần Văn Mới', fatherId: minhId, motherId: lanId),
        ],
        recordings: const [],
      );

      final result = await repo.replaceAll(next);

      expect(result, isA<Ok<void>>());
      expect(repo.snapshot(), equals(next));
      expect(await repo.exportSnapshot(), equals(next));
    });

    test('AC#3 replaceAll snapshot rỗng (chỉ household + rules) → Ok', () async {
      final container = makeContainer();
      final repo = container.read(familyRepositoryProvider);
      final empty = sampleFamily().copyWith(
        persons: const [],
        marriages: const [],
        deathDates: const [],
        dateSources: const [],
        recordings: const [],
        customRules: const [],
      );

      expect(await repo.replaceAll(empty), isA<Ok<void>>());
      expect(repo.snapshot(), equals(empty));
    });
  });

  group('AC#3 replaceAll vi phạm toàn vẹn → Err, dữ liệu cũ nguyên', () {
    final s = sampleFamily();

    final cases = <String, FamilySnapshot>{
      'id người trùng': s.copyWith(
        persons: [...s.persons, Person(id: s.persons.first.id, fullName: 'Trùng id')],
      ),
      'id marriage trùng': s.copyWith(
        marriages: [
          ...s.marriages,
          s.marriages.first.copyWith(personAId: minhId, personBId: lanId, orderIndex: 2),
        ],
      ),
      'id dateSource trùng': s.copyWith(
        dateSources: [...s.dateSources, s.dateSources.first.copyWith(personId: dinhId)],
      ),
      'deathDate trùng personId': s.copyWith(
        deathDates: [...s.deathDates, DeathDate(personId: s.deathDates.first.personId)],
      ),
      'id recording trùng': s.copyWith(
        recordings: [...s.recordings, s.recordings.first.copyWith(filePath: 'media/khac.m4a')],
      ),
      'id customRule trùng': s.copyWith(
        customRules: [...s.customRules, s.customRules.first.copyWith(title: 'Khác')],
      ),
      'fatherId trỏ người không tồn tại': s.copyWith(
        persons: [...s.persons, const Person(id: newPersonId, fullName: 'Mồ côi', fatherId: missingId)],
      ),
      'motherId trỏ người không tồn tại': s.copyWith(
        persons: [...s.persons, const Person(id: newPersonId, fullName: 'Mồ côi', motherId: missingId)],
      ),
      'marriage.personAId không tồn tại': s.copyWith(
        marriages: [
          ...s.marriages,
          const Marriage(id: newPerson2Id, personAId: missingId, personBId: minhId, orderIndex: 2),
        ],
      ),
      'marriage.personBId không tồn tại': s.copyWith(
        marriages: [
          ...s.marriages,
          const Marriage(id: newPerson2Id, personAId: minhId, personBId: missingId, orderIndex: 2),
        ],
      ),
      'deathDate.personId không tồn tại': s.copyWith(
        deathDates: [...s.deathDates, const DeathDate(personId: missingId)],
      ),
      'dateSource.personId không tồn tại': s.copyWith(
        dateSources: [
          ...s.dateSources,
          const DateSource(id: newPerson2Id, personId: missingId, kind: DateSourceKind.oral),
        ],
      ),
      'recording.tellerId không tồn tại': s.copyWith(
        recordings: [...s.recordings.map((r) => r.copyWith(tellerId: missingId))],
      ),
      'recording.subjectId không tồn tại': s.copyWith(
        recordings: [...s.recordings.map((r) => r.copyWith(subjectId: missingId))],
      ),
      'customRule.householdId khác household': s.copyWith(
        customRules: [...s.customRules.map((c) => c.copyWith(householdId: missingId))],
      ),
      'familyRules.householdId khác household': s.copyWith(
        familyRules: s.familyRules.copyWith(householdId: missingId),
      ),
    };

    for (final MapEntry(key: name, value: bad) in cases.entries) {
      test('AC#3 replaceAll ($name) → Err(Unknown), snapshot() vẫn bằng dữ liệu cũ', () async {
        final container = makeContainer();
        final repo = container.read(familyRepositoryProvider);
        final rec = Recorder(repo.watch());
        await flush();

        final result = await repo.replaceAll(bad);
        await flush();

        expect(result, isErrUnknown());
        expect(repo.snapshot(), equals(sampleFamily()));
        expect(await repo.exportSnapshot(), equals(sampleFamily()));
        expect(rec.values, equals([sampleFamily()]),
            reason: 'replaceAll thất bại không được phát giá trị mới');
      });
    }
  });
}
