// PKG-D1 CP1 vòng sửa 1 · Story 1.3 AC#3, AC#4. Viết từ findings Codex D1-01, D1-02 và hợp đồng
// "Vòng sửa 1" (PKG-D1.cp1.contracts.md) trước khi sửa mã sản phẩm (RED).
// D1-01: Person.photoPath / Recording.filePath phải là đường dẫn media/... hợp lệ ở save/replaceAll.
// D1-02: chỉ xóa tệp khi không còn Person/Recording nào tham chiếu; mỗi path xóa tối đa 1 lần.
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/data/repositories/store_family_repository.dart';
import 'package:nepnha/data/repositories/store_person_repository.dart';
import 'package:nepnha/data/repositories/store_recording_repository.dart';
import 'package:nepnha/data/stores/in_memory_family_store.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import 'data_test_helpers.dart';
import 'fake_media_storage.dart';

final class _Fixture {
  _Fixture() : store = InMemoryFamilyStore(initial: sampleFamily()), media = FakeMediaStorage() {
    family = InMemoryFamilyRepository(store);
    persons = InMemoryPersonRepository(store, media);
    recordings = InMemoryRecordingRepository(store, media);
  }

  final InMemoryFamilyStore store;
  final FakeMediaStorage media;
  late final InMemoryFamilyRepository family;
  late final InMemoryPersonRepository persons;
  late final InMemoryRecordingRepository recordings;

  Future<String> newFile(String ext) async => okValue(await media.saveBytes([1, 2, 3], extension: ext));
}

Recording _rec(String id, {required String tellerId, required String subjectId, required String filePath}) =>
    Recording(
      id: id,
      tellerId: tellerId,
      subjectId: subjectId,
      filePath: filePath,
      consentRecorded: true,
      durationSeconds: 60,
      createdAt: DateTime.utc(2026, 12, 1, 8),
    );

void main() {
  final sample = sampleFamily();
  final sampleRec = sample.recordings.single;

  group('D1-01 AC#3 AC#4 đường dẫn media không hợp lệ bị từ chối', () {
    const badPaths = <String>[
      'C:/anh.jpg',
      r'C:\anh.jpg',
      '/tmp/a.jpg',
      'media/../x.jpg',
      r'media\a.jpg',
      'photos/a.jpg',
      '',
    ];

    for (final bad in badPaths) {
      test('D1-01 AC#4 Person.save photoPath="$bad" → Err(Unknown), snapshot/export nguyên, không phát stream',
          () async {
        final f = _Fixture();
        final rec = Recorder(f.family.watch());
        await flush();

        final result = await f.persons.save(sample.personById(khangId)!.copyWith(photoPath: bad));
        await flush();

        expect(result, isErrUnknown());
        expect(f.family.snapshot(), equals(sample));
        expect(await f.family.exportSnapshot(), equals(sample));
        expect(rec.values, equals([sample]), reason: 'chỉ có giá trị ban đầu');
        expect(rec.errors, isEmpty);
      });

      test('D1-01 AC#4 Recording.save filePath="$bad" → Err(Unknown), snapshot/export nguyên, không phát stream',
          () async {
        final f = _Fixture();
        final rec = Recorder(f.family.watch());
        await flush();

        final result = await f.recordings.save(sampleRec.copyWith(filePath: bad));
        await flush();

        expect(result, isErrUnknown());
        expect(f.family.snapshot(), equals(sample));
        expect(await f.family.exportSnapshot(), equals(sample));
        expect(rec.values, equals([sample]));
        expect(rec.errors, isEmpty);
      });

      test('D1-01 AC#3 replaceAll Person.photoPath="$bad" → Err(Unknown), snapshot/export nguyên, không phát stream',
          () async {
        final f = _Fixture();
        final rec = Recorder(f.family.watch());
        await flush();
        final candidate = sample.copyWith(persons: [
          for (final p in sample.persons) p.id == khangId ? p.copyWith(photoPath: bad) : p,
        ]);

        final result = await f.family.replaceAll(candidate);
        await flush();

        expect(result, isErrUnknown());
        expect(f.family.snapshot(), equals(sample));
        expect(await f.family.exportSnapshot(), equals(sample));
        expect(rec.values, equals([sample]));
        expect(rec.errors, isEmpty);
      });

      test('D1-01 AC#3 replaceAll Recording.filePath="$bad" → Err(Unknown), snapshot/export nguyên, không phát stream',
          () async {
        final f = _Fixture();
        final rec = Recorder(f.family.watch());
        await flush();
        final candidate = sample.copyWith(recordings: [sampleRec.copyWith(filePath: bad)]);

        final result = await f.family.replaceAll(candidate);
        await flush();

        expect(result, isErrUnknown());
        expect(f.family.snapshot(), equals(sample));
        expect(await f.family.exportSnapshot(), equals(sample));
        expect(rec.values, equals([sample]));
        expect(rec.errors, isEmpty);
      });
    }
  });

  group('D1-01 AC#4 đường dẫn media hợp lệ vẫn được nhận (hồi quy)', () {
    test('D1-01 AC#4 Person.save photoPath lồng thư mục media/a/b/c.jpg → Ok', () async {
      final f = _Fixture();
      final updated = sample.personById(khangId)!.copyWith(photoPath: 'media/a/b/c.jpg');

      expect(await f.persons.save(updated), isA<Ok<void>>());
      expect(f.family.snapshot().personById(khangId), equals(updated));
    });

    test('D1-01 AC#4 Person.save photoPath null → Ok', () async {
      final f = _Fixture();
      const added = Person(id: newPersonId, fullName: 'Không ảnh', fatherId: minhId);

      expect(await f.persons.save(added), isA<Ok<void>>());
      expect(f.family.snapshot().personById(newPersonId), equals(added));
    });

    test('D1-01 AC#4 Recording.save filePath lồng thư mục media/a/b/c.m4a → Ok', () async {
      final f = _Fixture();
      final updated = sampleRec.copyWith(filePath: 'media/a/b/c.m4a');

      expect(await f.recordings.save(updated), isA<Ok<void>>());
      expect(f.family.snapshot().recordings, equals([updated]));
    });

    test('D1-01 AC#3 replaceAll với photoPath/filePath lồng thư mục hợp lệ → Ok', () async {
      final f = _Fixture();
      final candidate = sample.copyWith(
        persons: [
          for (final p in sample.persons) p.id == khangId ? p.copyWith(photoPath: 'media/anh/khang.jpg') : p,
        ],
        recordings: [sampleRec.copyWith(filePath: 'media/a/b/c.m4a')],
      );

      expect(await f.family.replaceAll(candidate), isA<Ok<void>>());
      expect(f.family.snapshot(), equals(candidate));
    });
  });

  group('D1-02 AC#4 chỉ xóa tệp không còn ai tham chiếu', () {
    test('D1-02 AC#4 hai Person chung photoPath: xóa một người tệp còn, xóa người cuối tệp bị xóa', () async {
      final f = _Fixture();
      final shared = await f.newFile('jpg');
      final unrelated = await f.newFile('jpg');
      okValue(await f.persons.save(sample.personById(minhId)!.copyWith(photoPath: shared)));
      okValue(await f.persons.save(sample.personById(lanId)!.copyWith(photoPath: shared)));

      expect(await f.persons.delete(minhId), isA<Ok<void>>());
      expect(await f.media.exists(shared), isTrue, reason: 'lanId vẫn dùng ảnh này');
      expect(f.media.deleteCount(shared), 0);

      expect(await f.persons.delete(lanId), isA<Ok<void>>());
      expect(await f.media.exists(shared), isFalse, reason: 'không còn ai tham chiếu');
      expect(f.media.deleteCount(shared), 1);
      expect(await f.media.exists(unrelated), isTrue);
    });

    test('D1-02 AC#4 hai Recording chung filePath: xóa một bản tệp còn, xóa bản cuối tệp bị xóa', () async {
      final f = _Fixture();
      final shared = await f.newFile('m4a');
      final unrelated = await f.newFile('m4a');
      final r1 = _rec(newPersonId, tellerId: minhId, subjectId: lanId, filePath: shared);
      okValue(await f.recordings.save(r1));
      okValue(await f.recordings.save(sampleRec.copyWith(filePath: shared)));

      expect(await f.recordings.delete(r1.id), isA<Ok<void>>());
      expect(await f.media.exists(shared), isTrue, reason: 'ghi âm mẫu vẫn dùng tệp này');
      expect(f.media.deleteCount(shared), 0);

      expect(await f.recordings.delete(sampleRec.id), isA<Ok<void>>());
      expect(await f.media.exists(shared), isFalse);
      expect(f.media.deleteCount(shared), 1);
      expect(await f.media.exists(unrelated), isTrue);
    });

    test('D1-02 AC#4 chéo Person↔Recording: xóa recording, ảnh của người cùng path còn; xóa người thì tệp bị xóa',
        () async {
      final f = _Fixture();
      final shared = await f.newFile('jpg');
      final unrelated = await f.newFile('jpg');
      okValue(await f.persons.save(sample.personById(minhId)!.copyWith(photoPath: shared)));
      okValue(await f.recordings.save(sampleRec.copyWith(filePath: shared)));

      expect(await f.recordings.delete(sampleRec.id), isA<Ok<void>>());
      expect(await f.media.exists(shared), isTrue, reason: 'minhId.photoPath vẫn dùng tệp');

      expect(await f.persons.delete(minhId), isA<Ok<void>>());
      expect(await f.media.exists(shared), isFalse);
      expect(f.media.deleteCount(shared), 1);
      expect(await f.media.exists(unrelated), isTrue);
    });

    test('D1-02 AC#4 chéo Recording↔Person: xóa người, recording cùng path còn giữ tệp; xóa recording thì tệp bị xóa',
        () async {
      final f = _Fixture();
      final shared = await f.newFile('jpg');
      okValue(await f.persons.save(sample.personById(phongId)!.copyWith(photoPath: shared)));
      okValue(await f.recordings.save(sampleRec.copyWith(filePath: shared)));

      expect(await f.persons.delete(phongId), isA<Ok<void>>());
      expect(await f.media.exists(shared), isTrue, reason: 'ghi âm mẫu vẫn dùng tệp');

      expect(await f.recordings.delete(sampleRec.id), isA<Ok<void>>());
      expect(await f.media.exists(shared), isFalse);
      expect(f.media.deleteCount(shared), 1);
    });

    test('D1-02 AC#4 cascade Person.delete: recording bị xóa theo có path còn dùng bởi recording khác → tệp còn',
        () async {
      final f = _Fixture();
      final shared = await f.newFile('m4a');
      final photo = await f.newFile('jpg');
      final unrelated = await f.newFile('jpg');
      okValue(await f.persons.save(sample.personById(khangId)!.copyWith(photoPath: photo)));
      // Ghi âm mẫu (subject = khang) bị cascade; r2 không liên quan khang nhưng cùng path.
      okValue(await f.recordings.save(sampleRec.copyWith(filePath: shared)));
      final r2 = _rec(newPersonId, tellerId: minhId, subjectId: lanId, filePath: shared);
      okValue(await f.recordings.save(r2));

      expect(await f.persons.delete(khangId), isA<Ok<void>>());

      expect(f.family.snapshot().recordings, equals([r2]));
      expect(await f.media.exists(shared), isTrue, reason: 'r2 vẫn dùng tệp');
      expect(f.media.deleteCount(shared), 0);
      expect(await f.media.exists(photo), isFalse, reason: 'ảnh chỉ thuộc người bị xóa');
      expect(await f.media.exists(unrelated), isTrue);
    });

    test('D1-02 AC#4 Person.delete: ảnh và các recording cascade cùng một path → delete gọi đúng 1 lần, tệp bị xóa',
        () async {
      final f = _Fixture();
      final shared = await f.newFile('jpg');
      okValue(await f.persons.save(sample.personById(khangId)!.copyWith(photoPath: shared)));
      okValue(await f.recordings.save(sampleRec.copyWith(filePath: shared)));
      okValue(await f.recordings.save(_rec(newPersonId, tellerId: minhId, subjectId: khangId, filePath: shared)));

      expect(await f.persons.delete(khangId), isA<Ok<void>>());

      expect(f.media.deleteCount(shared), 1, reason: 'khử trùng lặp: mỗi path xóa tối đa 1 lần');
      expect(await f.media.exists(shared), isFalse);
    });
  });
}
