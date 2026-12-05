// PKG-D1 checkpoint 1 · Story 1.3 AC#2 (CRUD + stream phát giá trị mới), AC#4 (xóa người xóa tệp
// media). Viết từ AC + hợp đồng PKG-D1.cp1 trước khi có mã sản phẩm (RED).
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/app/dependency_injection/media_storage_providers.dart';
import 'package:nepnha/app/dependency_injection/person_providers.dart';
import 'package:nepnha/data/repositories/store_person_repository.dart';
import 'package:nepnha/data/stores/in_memory_family_store.dart';
import 'package:nepnha/infrastructure/storage/in_memory_media_storage.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import 'data_test_helpers.dart';

void main() {
  final sample = sampleFamily();

  group('AC#2 đọc', () {
    test('AC#2 all() trả đủ 25 người theo thứ tự của sampleFamily()', () async {
      final repo = makeContainer().read(personRepositoryProvider);

      final all = okValue(await repo.all());

      expect(all, hasLength(25));
      expect(all, equals(sample.persons));
    });

    test('AC#2 byId() trả người có id; id không có → Ok(null)', () async {
      final repo = makeContainer().read(personRepositoryProvider);

      expect(okValue(await repo.byId(khangId)), equals(sample.personById(khangId)));
      expect(okValue(await repo.byId(missingId)), isNull);
    });

    test('AC#2 InMemoryPersonRepository(store, media) dùng trực tiếp đọc được dữ liệu store', () async {
      final repo = InMemoryPersonRepository(
        InMemoryFamilyStore(initial: sampleFamily()),
        InMemoryMediaStorage(),
      );

      expect(okValue(await repo.all()), equals(sample.persons));
    });
  });

  group('AC#2 lưu (upsert) + stream', () {
    test('AC#2 save() người mới → Ok, watchAll phát danh sách hiện tại rồi danh sách có người mới', () async {
      final repo = makeContainer().read(personRepositoryProvider);
      final rec = Recorder(repo.watchAll());
      await flush();
      expect(rec.values, equals([sample.persons]));

      const added = Person(
        id: newPersonId,
        fullName: 'Trần Văn Mới',
        gender: Gender.male,
        fatherId: minhId,
        motherId: lanId,
        birthYear: 2024,
      );
      expect(await repo.save(added), isA<Ok<void>>());
      await flush();

      expect(rec.values, equals([sample.persons, [...sample.persons, added]]));
      expect(okValue(await repo.byId(newPersonId)), equals(added));
    });

    test('AC#2 save() người đã có → cập nhật tại chỗ, không thêm bản ghi', () async {
      final repo = makeContainer().read(personRepositoryProvider);
      final updated = sample.personById(hoaId)!.copyWith(hometown: 'Thái Bình');

      expect(await repo.save(updated), isA<Ok<void>>());

      final all = okValue(await repo.all());
      expect(all, hasLength(25));
      expect(all.where((p) => p.id == hoaId).single, equals(updated));
    });

    test('AC#2 watchById phát người hiện tại rồi bản cập nhật', () async {
      final repo = makeContainer().read(personRepositoryProvider);
      final rec = Recorder(repo.watchById(hoaId));
      await flush();
      expect(rec.values, equals([sample.personById(hoaId)]));

      final updated = sample.personById(hoaId)!.copyWith(biography: 'Bà nội (mẫu thử)');
      okValue(await repo.save(updated));
      await flush();

      expect(rec.values, equals([sample.personById(hoaId), updated]));
    });

    test('AC#2 watchById id không có phát null', () async {
      final repo = makeContainer().read(personRepositoryProvider);
      final rec = Recorder(repo.watchById(missingId));
      await flush();

      expect(rec.values, equals(<Person?>[null]));
    });

    test('AC#3 save() fatherId trỏ người không tồn tại → Err(Unknown), dữ liệu cũ nguyên', () async {
      final container = makeContainer();
      final repo = container.read(personRepositoryProvider);

      final result = await repo.save(
        const Person(id: newPersonId, fullName: 'Không cha', fatherId: missingId),
      );

      expect(result, isErrUnknown());
      expect(okValue(await repo.byId(newPersonId)), isNull);
      expect(container.read(familyRepositoryProvider).snapshot(), equals(sampleFamily()));
    });

    test('AC#3 save() motherId trỏ người không tồn tại → Err(Unknown), dữ liệu cũ nguyên', () async {
      final container = makeContainer();
      final repo = container.read(personRepositoryProvider);

      final result = await repo.save(
        sample.personById(minhId)!.copyWith(motherId: missingId),
      );

      expect(result, isErrUnknown());
      expect(okValue(await repo.byId(minhId)), equals(sample.personById(minhId)));
      expect(container.read(familyRepositoryProvider).snapshot(), equals(sampleFamily()));
    });
  });

  group('AC#2 hôn nhân', () {
    test('AC#2 watchMarriages phát danh sách hiện tại ngay khi nghe', () async {
      final repo = makeContainer().read(personRepositoryProvider);
      final rec = Recorder(repo.watchMarriages());
      await flush();

      expect(rec.values, equals([sample.marriages]));
    });

    test('AC#2 người có 2 vợ (2 Marriage cùng người, orderIndex khác) lưu và đọc lại được', () async {
      final container = makeContainer();
      final repo = container.read(personRepositoryProvider);
      const secondWife = Person(id: newPersonId, fullName: 'Lê Thị Vợ Hai', gender: Gender.female);
      const secondMarriage = Marriage(
        id: newPerson2Id,
        personAId: khangId,
        personBId: newPersonId,
        orderIndex: 2,
      );
      final rec = Recorder(repo.watchMarriages());
      await flush();

      okValue(await repo.save(secondWife));
      expect(await repo.saveMarriage(secondMarriage), isA<Ok<void>>());
      await flush();

      expect(rec.values.last, equals([...sample.marriages, secondMarriage]));
      final khangMarriages = container
          .read(familyRepositoryProvider)
          .snapshot()
          .marriages
          .where((m) => m.personAId == khangId || m.personBId == khangId)
          .toList();
      expect(khangMarriages, hasLength(2));
      expect(khangMarriages.map((m) => m.orderIndex).toSet(), equals({1, 2}));
      expect(khangMarriages, contains(secondMarriage));
    });

    test('AC#3 saveMarriage tham chiếu người không tồn tại → Err(Unknown), không lưu', () async {
      final container = makeContainer();
      final repo = container.read(personRepositoryProvider);

      final badA = await repo.saveMarriage(
        const Marriage(id: newPerson2Id, personAId: missingId, personBId: lanId, orderIndex: 2),
      );
      final badB = await repo.saveMarriage(
        const Marriage(id: newPerson2Id, personAId: minhId, personBId: missingId, orderIndex: 2),
      );

      expect(badA, isErrUnknown());
      expect(badB, isErrUnknown());
      expect(container.read(familyRepositoryProvider).snapshot().marriages, equals(sample.marriages));
    });

    test('AC#2 deleteMarriage xóa đúng bản ghi và watchMarriages phát danh sách mới', () async {
      final repo = makeContainer().read(personRepositoryProvider);
      final rec = Recorder(repo.watchMarriages());
      await flush();
      final target = sample.marriages[2];

      expect(await repo.deleteMarriage(target.id), isA<Ok<void>>());
      await flush();

      expect(rec.values, equals([sample.marriages, sample.marriages.where((m) => m != target).toList()]));
    });
  });

  group('AC#2 AC#4 xóa người', () {
    test('AC#2 xóa người là cha → các con có fatherId null, các trường khác giữ nguyên', () async {
      final container = makeContainer();
      final repo = container.read(personRepositoryProvider);

      expect(await repo.delete(khangId), isA<Ok<void>>());

      final snap = container.read(familyRepositoryProvider).snapshot();
      expect(snap.personById(khangId), isNull);
      expect(snap.persons, hasLength(24));
      for (final childId in [minhId, hanhId, namId]) {
        final before = sample.personById(childId)!;
        expect(snap.personById(childId), equals(rebuildPerson(before, fatherId: null, motherId: hoaId)));
      }
      expect(snap.persons.where((p) => p.fatherId == khangId || p.motherId == khangId), isEmpty);
    });

    test('AC#2 xóa người là mẹ → các con có motherId null', () async {
      final container = makeContainer();
      final repo = container.read(personRepositoryProvider);

      okValue(await repo.delete(hoaId));

      final snap = container.read(familyRepositoryProvider).snapshot();
      for (final childId in [minhId, hanhId, namId]) {
        final before = sample.personById(childId)!;
        expect(snap.personById(childId), equals(rebuildPerson(before, fatherId: khangId, motherId: null)));
      }
    });

    test('AC#2 xóa người → xóa marriage, deathDate, dateSource, recording liên quan; phần khác nguyên', () async {
      final container = makeContainer();
      final repo = container.read(personRepositoryProvider);

      okValue(await repo.delete(khangId));
      okValue(await repo.delete(dinhId));

      final snap = container.read(familyRepositoryProvider).snapshot();
      expect(snap.marriages.where((m) => m.personAId == khangId || m.personBId == khangId), isEmpty);
      expect(snap.marriages.where((m) => m.personAId == dinhId || m.personBId == dinhId), isEmpty);
      expect(snap.marriages, hasLength(sample.marriages.length - 2));
      expect(snap.deathDates.map((d) => d.personId), isNot(contains(khangId)));
      expect(snap.deathDates.map((d) => d.personId), isNot(contains(dinhId)));
      expect(snap.deathDates, hasLength(sample.deathDates.length - 2));
      expect(snap.dateSources.where((d) => d.personId == dinhId), isEmpty);
      expect(snap.dateSources, equals(sample.dateSources.where((d) => d.personId == maiId).toList()));
      // Ghi âm mẫu có subjectId = khangId.
      expect(snap.recordings, isEmpty);
      expect(snap.household, equals(sample.household));
      expect(snap.familyRules, equals(sample.familyRules));
      expect(snap.customRules, equals(sample.customRules));
    });

    test('AC#2 xóa người là người kể (tellerId) → xóa recording đó', () async {
      final container = makeContainer();
      final repo = container.read(personRepositoryProvider);

      okValue(await repo.delete(hoaId));

      expect(container.read(familyRepositoryProvider).snapshot().recordings, isEmpty);
    });

    test('AC#4 xóa người xóa tệp media kèm theo (photoPath + filePath của recording)', () async {
      final container = makeContainer();
      final repo = container.read(personRepositoryProvider);
      final family = container.read(familyRepositoryProvider);
      final media = container.read(mediaStorageProvider);

      final photo = okValue(await media.saveBytes([1, 2, 3], extension: 'jpg'));
      final audio = okValue(await media.saveBytes([4, 5, 6], extension: 'm4a'));
      final unrelated = okValue(await media.saveBytes([7, 8, 9], extension: 'jpg'));
      okValue(await repo.save(sample.personById(khangId)!.copyWith(photoPath: photo)));
      okValue(await repo.save(sample.personById(hoaId)!.copyWith(photoPath: unrelated)));
      final s = family.snapshot();
      okValue(await family.replaceAll(s.copyWith(
        recordings: [s.recordings.single.copyWith(filePath: audio)],
      )));
      expect(await media.exists(photo), isTrue);
      expect(await media.exists(audio), isTrue);

      expect(await repo.delete(khangId), isA<Ok<void>>());

      expect(await media.exists(photo), isFalse);
      expect(await media.exists(audio), isFalse);
      expect(await media.exists(unrelated), isTrue, reason: 'không xóa tệp của người khác');
    });

    test('AC#2 xóa người phát giá trị mới trên watchAll', () async {
      final repo = makeContainer().read(personRepositoryProvider);
      final rec = Recorder(repo.watchAll());
      await flush();

      okValue(await repo.delete(phongId));
      await flush();

      expect(rec.values, hasLength(2));
      expect(rec.values.last, equals(sample.persons.where((p) => p.id != phongId).toList()));
    });

    test('AC#2 xóa id không tồn tại → Ok (idempotent), dữ liệu nguyên', () async {
      final container = makeContainer();
      final repo = container.read(personRepositoryProvider);

      expect(await repo.delete(missingId), isA<Ok<void>>());
      expect(container.read(familyRepositoryProvider).snapshot(), equals(sampleFamily()));
    });
  });
}
