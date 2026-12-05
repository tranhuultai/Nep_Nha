// PKG-D1 CP1 vòng sửa 1 · Story 1.3 AC#4 + ADR-006. Viết từ finding Codex D1-03 và hợp đồng
// "Vòng sửa 1" (PKG-D1.cp1.contracts.md) trước khi sửa mã sản phẩm (RED).
// Lỗi dọn media phải đi qua Result: Err(Unknown(MediaCleanupIncomplete(failedPaths))); bản ghi
// đã bị xóa (không rollback), stream phát đúng một thay đổi, các tệp khác vẫn được dọn.
// File riêng vì dùng kiểu MediaCleanupIncomplete (lib/domain/entities/media_cleanup_incomplete.dart; từ M7-04
// không còn đường dẫn compat lib/data/media_storage.dart).
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/data/repositories/store_family_repository.dart';
import 'package:nepnha/data/repositories/store_person_repository.dart';
import 'package:nepnha/data/repositories/store_recording_repository.dart';
import 'package:nepnha/data/stores/in_memory_family_store.dart';
import 'package:nepnha/data/stores/media_cleanup.dart';
import 'package:nepnha/domain/entities/media_cleanup_incomplete.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import 'data_test_helpers.dart';
import 'fake_media_storage.dart';

final class _Fixture {
  _Fixture({Set<String>? failOn, Set<String>? throwOn})
    : store = InMemoryFamilyStore(initial: sampleFamily()),
      media = FakeMediaStorage(failOn: failOn, throwOn: throwOn) {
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

/// Matcher: Err(Unknown(MediaCleanupIncomplete)) với failedPaths đúng [paths] (không quan tâm thứ tự).
Matcher _cleanupIncomplete(List<String> paths) => isA<Err<void>>().having(
  (e) => e.failure,
  'failure',
  isA<Unknown>().having(
    (u) => u.cause,
    'cause',
    isA<MediaCleanupIncomplete>().having((c) => c.failedPaths, 'failedPaths', unorderedEquals(paths)),
  ),
);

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

  group('D1-03 MediaCleanupIncomplete', () {
    test('D1-03 == / hashCode theo danh sách failedPaths; toString nêu path', () {
      const a = MediaCleanupIncomplete(['media/a.jpg', 'media/b.m4a']);
      final b = MediaCleanupIncomplete(['media/a.jpg', 'media/b.m4a']);

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a, isNot(equals(const MediaCleanupIncomplete(['media/a.jpg']))));
      expect(a.failedPaths, equals(['media/a.jpg', 'media/b.m4a']));
      expect(a.toString(), contains('media/a.jpg'));
      expect(a.toString(), contains('media/b.m4a'));
    });
  });

  group('D1-03 AC#4 PersonRepository.delete báo lỗi dọn media qua Result', () {
    test('D1-03 AC#4 MediaStorage.delete trả Err cho ảnh → Err(MediaCleanupIncomplete[ảnh]), người đã xóa, '
        'stream phát đúng 1 thay đổi', () async {
      final photo = 'media/anh-loi.jpg';
      final f = _Fixture(failOn: {photo});
      okValue(await f.persons.save(sample.personById(phongId)!.copyWith(photoPath: photo)));
      final before = f.family.snapshot();
      final rec = Recorder(f.family.watch());
      await flush();

      final result = await f.persons.delete(phongId);
      await flush();

      expect(result, _cleanupIncomplete([photo]), reason: 'không được Ok giả khi dọn media lỗi');
      expect(f.family.snapshot().personById(phongId), isNull, reason: 'bản ghi đã xóa, không rollback');
      expect(f.family.snapshot().persons, hasLength(before.persons.length - 1));
      expect(rec.values, hasLength(2));
      expect(rec.values.first, equals(before));
      expect(rec.values.last, equals(f.family.snapshot()));
      expect(rec.errors, isEmpty);
    });

    test('D1-03 AC#4 MediaStorage.delete ném ngoại lệ → Err(MediaCleanupIncomplete[ảnh]), không ném ra ngoài',
        () async {
      final f = _Fixture();
      final photo = await f.newFile('jpg');
      f.media.throwOn.add(photo);
      okValue(await f.persons.save(sample.personById(phongId)!.copyWith(photoPath: photo)));
      final rec = Recorder(f.family.watch());
      await flush();

      final result = await f.persons.delete(phongId);
      await flush();

      expect(result, _cleanupIncomplete([photo]));
      expect(f.family.snapshot().personById(phongId), isNull);
      expect(rec.values, hasLength(2));
      expect(rec.errors, isEmpty);
    });

    test('D1-03 AC#4 nhiều tệp, một tệp lỗi → các tệp khác vẫn bị dọn, failedPaths chỉ có tệp lỗi', () async {
      final f = _Fixture();
      final photo = await f.newFile('jpg');
      final audio1 = await f.newFile('m4a');
      final audio2 = await f.newFile('m4a');
      final unrelated = await f.newFile('jpg');
      f.media.failOn.add(photo);
      okValue(await f.persons.save(sample.personById(khangId)!.copyWith(photoPath: photo)));
      okValue(await f.recordings.save(sampleRec.copyWith(filePath: audio1)));
      okValue(await f.recordings.save(_rec(newPersonId, tellerId: minhId, subjectId: khangId, filePath: audio2)));
      final rec = Recorder(f.family.watch());
      await flush();

      final result = await f.persons.delete(khangId);
      await flush();

      expect(result, _cleanupIncomplete([photo]));
      expect(await f.media.exists(audio1), isFalse, reason: 'không dừng ở lỗi đầu');
      expect(await f.media.exists(audio2), isFalse);
      expect(await f.media.exists(photo), isTrue, reason: 'fake không xóa tệp lỗi');
      expect(await f.media.exists(unrelated), isTrue);
      expect(f.family.snapshot().personById(khangId), isNull);
      expect(f.family.snapshot().recordings, isEmpty);
      expect(rec.values, hasLength(2));
    });

    test('D1-03 AC#4 tệp hợp lệ nhưng đã vắng → Ok (idempotent)', () async {
      final f = _Fixture();
      // Không lưu vào MediaStorage: tệp vắng.
      okValue(await f.persons.save(sample.personById(khangId)!.copyWith(photoPath: 'media/vang.jpg')));

      expect(await f.persons.delete(khangId), isA<Ok<void>>());
      expect(f.family.snapshot().personById(khangId), isNull);
    });
  });

  group('D1-03 AC#4 RecordingRepository.delete báo lỗi dọn media qua Result', () {
    test('D1-03 AC#4 MediaStorage.delete trả Err → Err(MediaCleanupIncomplete[path]), bản ghi đã xóa, '
        'stream phát đúng 1 thay đổi', () async {
      final f = _Fixture();
      final audio = await f.newFile('m4a');
      f.media.failOn.add(audio);
      okValue(await f.recordings.save(sampleRec.copyWith(filePath: audio)));
      final rec = Recorder(f.recordings.watchAll());
      await flush();

      final result = await f.recordings.delete(sampleRec.id);
      await flush();

      expect(result, _cleanupIncomplete([audio]));
      expect(okValue(await f.recordings.byId(sampleRec.id)), isNull);
      expect(f.family.snapshot().recordings, isEmpty);
      expect(rec.values, equals([[sampleRec.copyWith(filePath: audio)], <Recording>[]]));
      expect(rec.errors, isEmpty);
    });

    test('D1-03 AC#4 MediaStorage.delete ném ngoại lệ → Err(MediaCleanupIncomplete[path]), không ném ra ngoài',
        () async {
      final f = _Fixture();
      final audio = await f.newFile('m4a');
      f.media.throwOn.add(audio);
      okValue(await f.recordings.save(sampleRec.copyWith(filePath: audio)));
      final rec = Recorder(f.recordings.watchAll());
      await flush();

      final result = await f.recordings.delete(sampleRec.id);
      await flush();

      expect(result, _cleanupIncomplete([audio]));
      expect(f.family.snapshot().recordings, isEmpty);
      expect(rec.values, hasLength(2));
      expect(rec.errors, isEmpty);
    });

    test('D1-03 AC#4 tệp hợp lệ nhưng đã vắng → Ok', () async {
      final f = _Fixture();

      // filePath mẫu media/ghi-am/16fa222f.m4a chưa từng lưu vào MediaStorage.
      expect(await f.recordings.delete(sampleRec.id), isA<Ok<void>>());
      expect(f.media.deleteCalls, equals([sampleRec.filePath]));
      expect(f.family.snapshot().recordings, isEmpty);
    });

    test('D1-03 AC#4 id vắng → Ok, không gọi delete media, không phát stream', () async {
      final f = _Fixture();
      final rec = Recorder(f.family.watch());
      await flush();

      expect(await f.recordings.delete(missingId), isA<Ok<void>>());
      expect(await f.persons.delete(missingId), isA<Ok<void>>());
      await flush();

      expect(f.media.deleteCalls, isEmpty);
      expect(rec.values, equals([sample]));
    });
  });

  // Vòng sửa 2 · finding Codex D1-07: lỗi khi chuẩn bị ứng viên (duyệt iterable) phải đi qua Result.
  group('D1-07 ADR-006 helper deleteUnreferencedMedia trả lỗi qua Result', () {
    const timeout = Timeout(Duration(seconds: 5));

    Iterable<String> throwsBeforeFirst() sync* {
      throw StateError('iterable hỏng trước phần tử đầu');
    }

    Iterable<String> throwsAfterOne(String first) sync* {
      yield first;
      throw StateError('iterable hỏng giữa chừng');
    }

    Matcher errUnknownStateError() => isA<Err<void>>().having(
      (e) => e.failure,
      'failure',
      isA<Unknown>().having((u) => u.cause, 'cause', isA<StateError>()),
    );

    test('D1-07 iterable sync* ném StateError trước phần tử đầu → Future hoàn tất bằng Err(Unknown(StateError)), '
        'không gọi delete', () async {
      final f = _Fixture();

      await expectLater(
        deleteUnreferencedMedia(f.media, throwsBeforeFirst(), sample),
        completion(errUnknownStateError()),
        reason: 'không được ném ra ngoài Result',
      );
      expect(f.media.deleteCalls, isEmpty);
    }, timeout: timeout);

    test('D1-07 iterable sync* ném sau 1 phần tử → Err(Unknown(StateError)), không gọi delete, không failedPaths',
        () async {
      final f = _Fixture();
      final file = await f.newFile('jpg');

      await expectLater(
        deleteUnreferencedMedia(f.media, throwsAfterOne(file), sample),
        completion(errUnknownStateError()),
      );
      expect(f.media.deleteCalls, isEmpty, reason: 'lỗi chuẩn bị → storage chưa nhận lần xóa nào');
      expect(await f.media.exists(file), isTrue);
    }, timeout: timeout);

    test('D1-07 delete ném → Err(MediaCleanupIncomplete[p])', () async {
      final f = _Fixture();
      final p = await f.newFile('jpg');
      f.media.throwOn.add(p);

      expect(await deleteUnreferencedMedia(f.media, [p], sample), _cleanupIncomplete([p]));
      expect(f.media.deleteCalls, equals([p]));
    }, timeout: timeout);

    test('D1-07 delete trả Err → Err(MediaCleanupIncomplete[p])', () async {
      final f = _Fixture();
      final p = await f.newFile('jpg');
      f.media.failOn.add(p);

      expect(await deleteUnreferencedMedia(f.media, [p], sample), _cleanupIncomplete([p]));
      expect(f.media.deleteCalls, equals([p]));
    }, timeout: timeout);

    test('D1-07 một path Ok, một path lỗi → path Ok đã xóa, failedPaths chỉ có path lỗi', () async {
      final f = _Fixture();
      final ok = await f.newFile('jpg');
      final bad = await f.newFile('m4a');
      f.media.failOn.add(bad);

      expect(await deleteUnreferencedMedia(f.media, [ok, bad], sample), _cleanupIncomplete([bad]));
      expect(await f.media.exists(ok), isFalse);
      expect(await f.media.exists(bad), isTrue);
    }, timeout: timeout);

    test('D1-07 hai path lỗi theo hai cách (Err, ném) và một path Ok → failedPaths đúng hai path lỗi theo thứ tự',
        () async {
      final f = _Fixture();
      final failing = await f.newFile('jpg');
      final throwing = await f.newFile('jpg');
      final ok = await f.newFile('m4a');
      f.media.failOn.add(failing);
      f.media.throwOn.add(throwing);

      final result = await deleteUnreferencedMedia(f.media, [failing, throwing, ok], sample);

      expect(result, _cleanupIncomplete([failing, throwing]));
      expect(
        ((result as Err<void>).failure as Unknown).cause,
        equals(MediaCleanupIncomplete([failing, throwing])),
      );
      expect(await f.media.exists(ok), isFalse);
      expect(f.media.deleteCalls, equals([failing, throwing, ok]));
    }, timeout: timeout);

    test('D1-07 sau lỗi chuẩn bị, thao tác kế tiếp không treo và chạy đúng', () async {
      final f = _Fixture();
      final p = await f.newFile('jpg');
      okValue(await f.persons.save(sample.personById(phongId)!.copyWith(photoPath: p)));

      await deleteUnreferencedMedia(f.media, throwsBeforeFirst(), sample).then<Object?>((r) => r, onError: (Object e) => e);
      final next = await f.persons.delete(phongId);

      expect(next, isA<Ok<void>>());
      expect(await f.media.exists(p), isFalse);
      expect(await deleteUnreferencedMedia(f.media, [p], f.family.snapshot()), isA<Ok<void>>());
    }, timeout: timeout);
  });
}
