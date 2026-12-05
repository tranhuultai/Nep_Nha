// PKG-D1 CP1 vòng sửa 2 · Story 1.3 AC#4 · finding Codex D1-02 (P1/High). Viết từ hợp đồng
// "Vòng sửa 2" (PKG-D1.cp1.contracts.md) trước khi sửa mã sản phẩm (RED).
// Semantics: trong lúc một path đang chờ/đang xóa (đặt chỗ), mọi ghi đưa vào tham chiếu tới path đó
// → Err(Unknown), snapshot nguyên, không phát; delete vẫn Ok và tệp bị xóa. Ghi path khác → Ok.
// Invariant: không bao giờ có "ghi Ok + tệp được tham chiếu không còn".
// Chỉ dùng API public đã có; thứ tự điều khiển bằng DeleteGate (Completer), không Future.delayed.
// Vòng sửa 3 (D1-09): stream chờ bằng StreamProbe (event/done); "không event" khẳng định bằng chuỗi
// đầy đủ tới done sau dispose (cleanup đã bắt đầu vẫn chạy tới hết theo hợp đồng); không dùng flush().
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/data/repositories/store_family_repository.dart';
import 'package:nepnha/data/repositories/store_person_repository.dart';
import 'package:nepnha/data/repositories/store_recording_repository.dart';
import 'package:nepnha/data/stores/in_memory_family_store.dart';
import 'package:nepnha/domain/entities/media_cleanup_incomplete.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import 'data_test_helpers.dart';
import 'fake_media_storage.dart';
import 'stream_probe.dart';

const _timeout = Timeout(Duration(seconds: 5));

final class _Fixture {
  _Fixture({Set<String>? failOn, Set<String>? throwOn})
    : store = InMemoryFamilyStore(initial: sampleFamily()),
      media = FakeMediaStorage(failOn: failOn, throwOn: throwOn) {
    family = InMemoryFamilyRepository(store);
    persons = InMemoryPersonRepository(store, media);
    recordings = InMemoryRecordingRepository(store, media);
    // Không để Future nào treo khi test kết thúc/thất bại.
    addTearDown(media.releaseAll);
  }

  final InMemoryFamilyStore store;
  final FakeMediaStorage media;
  late final InMemoryFamilyRepository family;
  late final InMemoryPersonRepository persons;
  late final InMemoryRecordingRepository recordings;

  Future<String> newFile(String ext) async => okValue(await media.saveBytes([1, 2, 3], extension: ext));

  bool fileExists(String path) => media.inner.files.containsKey(path);

  /// Khang có ảnh [a]; ghi âm mẫu (người được kể: Khang) dùng tệp [b] → xóa Khang thu ứng viên [a, b].
  Future<({String a, String b})> khangWithPhotoAndRecording() async {
    final a = await newFile('jpg');
    final b = await newFile('m4a');
    okValue(await persons.save(sampleFamily().personById(khangId)!.copyWith(photoPath: a)));
    okValue(await recordings.save(sampleFamily().recordings.single.copyWith(filePath: b)));
    return (a: a, b: b);
  }
}

/// Mọi path media mà snapshot đang tham chiếu.
Set<String> _refs(FamilySnapshot s) => {
  for (final p in s.persons) ?p.photoPath,
  for (final r in s.recordings) r.filePath,
};

/// Tham chiếu tới tệp đã bị gọi xóa và không còn trong kho (vi phạm invariant D1-02).
List<String> _dangling(FamilySnapshot s, FakeMediaStorage m) => [
  for (final p in _refs(s))
    if (m.deleteCalls.contains(p) && !m.inner.files.containsKey(p)) p,
];

Person _withPhoto(FamilySnapshot s, String id, String? photo) => s.personById(id)!.copyWith(photoPath: photo);

FamilySnapshot _snapshotWithPhoto(FamilySnapshot s, String id, String photo) => s.copyWith(
  persons: [for (final p in s.persons) p.id == id ? p.copyWith(photoPath: photo) : p],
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

/// Matcher: Err(Unknown(MediaCleanupIncomplete)) với failedPaths đúng [paths].
Matcher _cleanupIncomplete(List<String> paths) => isA<Err<void>>().having(
  (e) => e.failure,
  'failure',
  isA<Unknown>().having(
    (u) => u.cause,
    'cause',
    isA<MediaCleanupIncomplete>().having((c) => c.failedPaths, 'failedPaths', unorderedEquals(paths)),
  ),
);

const _rec2Id = '2d0b5e80-7f3c-4e4d-9a91-3c4d5e6f7081';

void main() {
  final sample = sampleFamily();

  group('D1-02 AC#4 (1) Person.delete đang dọn ↔ Person.save', () {
    test('D1-02 AC#4 (1a) khi đang xóa ảnh A, Person.save người còn lại photoPath=A → Err, snapshot nguyên, '
        'không phát; delete Ok, A/B đã xóa', () async {
      final f = _Fixture();
      final (:a, :b) = await f.khangWithPhotoAndRecording();
      final gate = f.media.gate(a);
      final before = f.family.snapshot();
      final rec = StreamProbe(f.family.watch());

      final deleting = f.persons.delete(khangId);
      await gate.entered;
      final committed = f.family.snapshot();
      expect(committed.personById(khangId), isNull, reason: 'bản ghi đã commit trước khi dọn media');

      final write = await f.persons.save(_withPhoto(committed, minhId, a));

      expect(write, isErrUnknown(), reason: 'ghi tham chiếu path đang xóa phải bị từ chối');
      expect(f.family.snapshot(), equals(committed));

      gate.release();
      expect(await deleting, isA<Ok<void>>());
      await f.store.dispose();
      await rec.done;
      expect(rec.values, equals([before, committed]), reason: 'chỉ giá trị đầu + commit của delete');
      expect(f.fileExists(a), isFalse);
      expect(f.fileExists(b), isFalse);
      expect(_refs(f.family.snapshot()).intersection({a, b}), isEmpty);
      expect(_dangling(f.family.snapshot(), f.media), isEmpty);
    }, timeout: _timeout);

    test('D1-02 AC#4 (1b) khi đang xóa ảnh A, Person.save photoPath=B (path xếp sau) → Err; '
        'không có cảnh ghi Ok + tệp B mất', () async {
      final f = _Fixture();
      final (:a, :b) = await f.khangWithPhotoAndRecording();
      final gate = f.media.gate(a);
      final before = f.family.snapshot();
      final rec = StreamProbe(f.family.watch());

      final deleting = f.persons.delete(khangId);
      await gate.entered;
      final committed = f.family.snapshot();

      final write = await f.persons.save(_withPhoto(committed, minhId, b));
      gate.release();
      final deleted = await deleting;
      final last = f.family.snapshot();
      await f.store.dispose();
      await rec.done;

      // Invariant trước: ghi Ok mà tệp đã mất là lỗi nghiêm trọng nhất (D1-02).
      expect(_dangling(last, f.media), isEmpty, reason: 'snapshot trỏ tới tệp đã bị xóa');
      expect(write, isErrUnknown());
      expect(last, equals(committed));
      expect(rec.values, equals([before, committed]), reason: 'ghi bị từ chối không phát');
      expect(deleted, isA<Ok<void>>());
      expect(f.fileExists(a), isFalse);
      expect(f.fileExists(b), isFalse);
      expect(f.media.deleteCount(a), 1);
      expect(f.media.deleteCount(b), 1);
    }, timeout: _timeout);
  });

  group('D1-02 AC#4 (2) Person.delete đang dọn ↔ Recording.save', () {
    test('D1-02 AC#4 (2a) Recording.save bản ghi MỚI filePath = path đang xóa → Err, snapshot nguyên', () async {
      final f = _Fixture();
      final (:a, :b) = await f.khangWithPhotoAndRecording();
      final gate = f.media.gate(a);
      final deleting = f.persons.delete(khangId);
      await gate.entered;
      final committed = f.family.snapshot();

      final write = await f.recordings.save(_rec(_rec2Id, tellerId: minhId, subjectId: lanId, filePath: b));
      gate.release();
      final deleted = await deleting;

      expect(_dangling(f.family.snapshot(), f.media), isEmpty);
      expect(write, isErrUnknown());
      expect(f.family.snapshot(), equals(committed));
      expect(okValue(await f.recordings.byId(_rec2Id)), isNull);
      expect(deleted, isA<Ok<void>>());
      expect(f.fileExists(a), isFalse);
      expect(f.fileExists(b), isFalse);
    }, timeout: _timeout);

    test('D1-02 AC#4 (2b) Recording.save bản ghi ĐÃ CÓ đổi filePath = path đang xóa → Err, bản ghi cũ nguyên',
        () async {
      final f = _Fixture();
      final (:a, b: _) = await f.khangWithPhotoAndRecording();
      final c = await f.newFile('m4a');
      final other = _rec(_rec2Id, tellerId: minhId, subjectId: lanId, filePath: c);
      okValue(await f.recordings.save(other));
      final gate = f.media.gate(a);
      final deleting = f.persons.delete(khangId);
      await gate.entered;
      final committed = f.family.snapshot();

      final write = await f.recordings.save(other.copyWith(filePath: a));
      gate.release();
      final deleted = await deleting;

      expect(_dangling(f.family.snapshot(), f.media), isEmpty);
      expect(write, isErrUnknown());
      expect(f.family.snapshot(), equals(committed));
      expect(okValue(await f.recordings.byId(_rec2Id)), equals(other));
      expect(deleted, isA<Ok<void>>());
      expect(f.fileExists(a), isFalse);
      expect(f.fileExists(c), isTrue);
    }, timeout: _timeout);
  });

  group('D1-02 AC#4 Recording.delete đang dọn', () {
    test('D1-02 AC#4 (3) Recording.delete chờ xóa tệp R ↔ Person.save photoPath=R → Err; delete Ok, R đã xóa',
        () async {
      final f = _Fixture();
      final r = await f.newFile('m4a');
      final sampleRec = sample.recordings.single.copyWith(filePath: r);
      okValue(await f.recordings.save(sampleRec));
      final gate = f.media.gate(r);
      final before = f.family.snapshot();
      final rec = StreamProbe(f.family.watch());

      final deleting = f.recordings.delete(sampleRec.id);
      await gate.entered;
      final committed = f.family.snapshot();
      final write = await f.persons.save(_withPhoto(committed, minhId, r));
      gate.release();
      final deleted = await deleting;
      await f.store.dispose();
      await rec.done;

      expect(_dangling(f.family.snapshot(), f.media), isEmpty);
      expect(write, isErrUnknown());
      expect(f.family.snapshot(), equals(committed));
      expect(rec.values, equals([before, committed]), reason: 'ghi bị từ chối không phát');
      expect(deleted, isA<Ok<void>>());
      expect(f.fileExists(r), isFalse);
    }, timeout: _timeout);

    test('D1-02 AC#4 (4) Recording.delete chờ xóa tệp R ↔ Recording.save bản ghi khác filePath=R → Err', () async {
      final f = _Fixture();
      final r = await f.newFile('m4a');
      final sampleRec = sample.recordings.single.copyWith(filePath: r);
      okValue(await f.recordings.save(sampleRec));
      final gate = f.media.gate(r);

      final deleting = f.recordings.delete(sampleRec.id);
      await gate.entered;
      final committed = f.family.snapshot();
      final write = await f.recordings.save(_rec(_rec2Id, tellerId: minhId, subjectId: lanId, filePath: r));
      gate.release();
      final deleted = await deleting;

      expect(_dangling(f.family.snapshot(), f.media), isEmpty);
      expect(write, isErrUnknown());
      expect(f.family.snapshot(), equals(committed));
      expect(f.family.snapshot().recordings, isEmpty);
      expect(deleted, isA<Ok<void>>());
      expect(f.fileExists(r), isFalse);
    }, timeout: _timeout);
  });

  group('D1-02 AC#3 AC#4 (5) FamilyRepository.replaceAll trong lúc dọn', () {
    for (final which in ['A (đang xóa)', 'B (xếp sau)']) {
      test('D1-02 AC#4 (5) replaceAll snapshot tham chiếu path $which → Err, snapshot nguyên, không phát', () async {
        final f = _Fixture();
        final (:a, :b) = await f.khangWithPhotoAndRecording();
        final target = which.startsWith('A') ? a : b;
        final gate = f.media.gate(a);
        final before = f.family.snapshot();
        final rec = StreamProbe(f.family.watch());

        final deleting = f.persons.delete(khangId);
        await gate.entered;
        final committed = f.family.snapshot();
        final write = await f.family.replaceAll(_snapshotWithPhoto(committed, lanId, target));
        gate.release();
        final deleted = await deleting;

        expect(_dangling(f.family.snapshot(), f.media), isEmpty);
        expect(write, isErrUnknown());
        expect(f.family.snapshot(), equals(committed));
        expect(await f.family.exportSnapshot(), equals(committed));
        await f.store.dispose();
        await rec.done;
        expect(rec.values, equals([before, committed]), reason: 'replaceAll bị từ chối không phát');
        expect(deleted, isA<Ok<void>>());
        expect(f.fileExists(a), isFalse);
        expect(f.fileExists(b), isFalse);
      }, timeout: _timeout);
    }
  });

  test('D1-02 AC#4 (6) hai delete chồng lấn path chung P: save Y photoPath=P bị từ chối, delete(Y) không xóa P '
      'lần 2', () async {
    final f = _Fixture();
    final p = await f.newFile('jpg');
    okValue(await f.persons.save(_withPhoto(sample, phongId, p)));
    final gate = f.media.gate(p);

    final delete1 = f.persons.delete(phongId);
    await gate.entered;
    final saveY = await f.persons.save(_withPhoto(f.family.snapshot(), minhId, p));
    final delete2 = f.persons.delete(minhId);
    gate.release();
    final results = await Future.wait([delete1, delete2]);

    expect(saveY, isErrUnknown());
    expect(f.media.deleteCount(p), 1, reason: 'mỗi path xóa tối đa một lần');
    expect(results[0], isA<Ok<void>>());
    expect(results[1], isA<Ok<void>>());
    expect(f.family.snapshot().personById(phongId), isNull);
    expect(f.family.snapshot().personById(minhId), isNull);
    expect(f.fileExists(p), isFalse);
    expect(_dangling(f.family.snapshot(), f.media), isEmpty);
  }, timeout: _timeout);

  test('D1-02 AC#4 (7) store.update trực tiếp trả snapshot tham chiếu path đang xóa → Err, snapshot nguyên, '
      'không phát', () async {
    final f = _Fixture();
    final (:a, b: _) = await f.khangWithPhotoAndRecording();
    final gate = f.media.gate(a);
    final before = f.family.snapshot();
    final rec = StreamProbe(f.family.watch());

    final deleting = f.persons.delete(khangId);
    await gate.entered;
    final committed = f.family.snapshot();
    final write = f.store.update((s) => _snapshotWithPhoto(s, minhId, a));
    gate.release();
    final deleted = await deleting;
    await f.store.dispose();
    await rec.done;

    expect(_dangling(f.store.snapshot, f.media), isEmpty);
    expect(write, isErrUnknown());
    expect(f.store.snapshot, equals(committed));
    expect(rec.values, equals([before, committed]), reason: 'update bị từ chối không phát');
    expect(deleted, isA<Ok<void>>());
    expect(f.fileExists(a), isFalse);
  }, timeout: _timeout);

  test('D1-02 AC#4 (8) trong lúc dọn, ghi path KHÔNG xung đột → Ok, được commit và phát', () async {
    final f = _Fixture();
    final (:a, :b) = await f.khangWithPhotoAndRecording();
    final c = await f.newFile('jpg');
    final gate = f.media.gate(a);
    final before = f.family.snapshot();
    final rec = StreamProbe(f.family.watch());

    final deleting = f.persons.delete(khangId);
    await gate.entered;
    final committed = f.family.snapshot();
    final write = await f.persons.save(_withPhoto(f.family.snapshot(), minhId, c));
    await rec.untilCount(3);

    expect(write, isA<Ok<void>>(), reason: 'không chặn quá tay path không liên quan');
    expect(f.family.snapshot().personById(minhId)!.photoPath, c);
    expect(rec.values.last, equals(f.family.snapshot()));

    gate.release();
    expect(await deleting, isA<Ok<void>>());
    final last = f.family.snapshot();
    await f.store.dispose();
    await rec.done;
    expect(rec.values, equals([before, committed, last]), reason: 'đúng 1 event cho ghi không xung đột');
    expect(f.fileExists(a), isFalse);
    expect(f.fileExists(b), isFalse);
    expect(f.fileExists(c), isTrue);
    expect(f.family.snapshot().personById(minhId)!.photoPath, c);
  }, timeout: _timeout);

  group('D1-02 AC#4 (9) dọn lỗi: trong lúc chờ bị từ chối, sau khi lỗi thì nhả đặt chỗ', () {
    for (final mode in ['failOn (Err)', 'throwOn (ném)']) {
      test('D1-02 AC#4 (9) $mode: ghi path đang chờ → Err; delete → Err(MediaCleanupIncomplete[P]); '
          'sau đó ghi P → Ok', () async {
        final f = _Fixture();
        final p = await f.newFile('jpg');
        if (mode.startsWith('failOn')) {
          f.media.failOn.add(p);
        } else {
          f.media.throwOn.add(p);
        }
        okValue(await f.persons.save(_withPhoto(sample, phongId, p)));
        final gate = f.media.gate(p);

        final deleting = f.persons.delete(phongId);
        await gate.entered;
        final committed = f.family.snapshot();
        final during = await f.persons.save(_withPhoto(committed, minhId, p));
        final duringSnapshot = f.family.snapshot();
        gate.release();
        final deleted = await deleting;

        expect(during, isErrUnknown(), reason: 'P đang được đặt chỗ xóa');
        expect(duringSnapshot, equals(committed));
        expect(deleted, _cleanupIncomplete([p]));
        expect(f.fileExists(p), isTrue, reason: 'fake không xóa tệp lỗi');

        final after = await f.persons.save(_withPhoto(f.family.snapshot(), minhId, p));
        expect(after, isA<Ok<void>>(), reason: 'đặt chỗ phải được nhả sau Err/throw');
        expect(f.family.snapshot().personById(minhId)!.photoPath, p);
      }, timeout: _timeout);
    }
  });

  test('D1-02 AC#4 (10) không deadlock: delete + save + replaceAll + Recording.delete đan xen đều hoàn tất', () async {
    final f = _Fixture();
    final (:a, :b) = await f.khangWithPhotoAndRecording();
    final c = await f.newFile('jpg');
    final d = await f.newFile('m4a');
    okValue(await f.recordings.save(_rec(_rec2Id, tellerId: minhId, subjectId: lanId, filePath: d)));
    final gateA = f.media.gate(a);
    final gateD = f.media.gate(d);

    final delKhang = f.persons.delete(khangId);
    await gateA.entered;
    final delRec2 = f.recordings.delete(_rec2Id);
    await gateD.entered;
    final saveOk = f.persons.save(_withPhoto(f.family.snapshot(), minhId, c));
    final saveConflict = f.persons.save(_withPhoto(f.family.snapshot(), lanId, b));
    final replaceConflict = f.family.replaceAll(_snapshotWithPhoto(f.family.snapshot(), lanId, d));
    final replaceOk = f.family.replaceAll(
      f.family.snapshot().copyWith(
        persons: [
          for (final p in f.family.snapshot().persons) p.id == lanId ? p.copyWith(hometown: 'Huế') : p,
        ],
      ),
    );
    gateD.release();
    gateA.release();
    final results = await Future.wait([delKhang, delRec2, saveOk, saveConflict, replaceConflict, replaceOk]);

    final last = f.family.snapshot();
    expect(_dangling(last, f.media), isEmpty, reason: 'snapshot trỏ tới tệp đã bị xóa');
    expect(results[0], isA<Ok<void>>(), reason: 'delete Khang');
    expect(results[1], isA<Ok<void>>(), reason: 'delete recording 2');
    expect(results[2], isA<Ok<void>>(), reason: 'save path không xung đột');
    expect(results[3], isErrUnknown(), reason: 'save path B đang đặt chỗ');
    expect(results[4], isErrUnknown(), reason: 'replaceAll path D đang đặt chỗ');
    expect(results[5], isA<Ok<void>>(), reason: 'replaceAll không xung đột');
    expect(last.personById(minhId)!.photoPath, c);
    expect(last.personById(lanId)!.hometown, 'Huế');
    expect(last.personById(lanId)!.photoPath, isNull);
    for (final gone in [a, b, d]) {
      expect(f.fileExists(gone), isFalse, reason: '$gone phải đã xóa');
    }
    expect(f.fileExists(c), isTrue);
  }, timeout: _timeout);

  test('D1-02 AC#2 AC#4 (11) dispose khi dọn đang chờ: delete vẫn Ok, tệp đã xóa, watcher done, ghi mới → Err',
      () async {
    final f = _Fixture();
    final (:a, :b) = await f.khangWithPhotoAndRecording();
    final gate = f.media.gate(a);
    final before = f.family.snapshot();
    final rec = StreamProbe(f.family.watch());

    final deleting = f.persons.delete(khangId);
    await gate.entered;
    final committed = f.family.snapshot();
    final disposing = f.store.dispose();
    gate.release();
    final deleted = await deleting;
    await disposing;
    await rec.done;

    expect(deleted, isA<Ok<void>>());
    expect(f.fileExists(a), isFalse);
    expect(f.fileExists(b), isFalse);
    expect(rec.isDone, isTrue);
    expect(rec.values, equals([before, committed]));
    final c = await f.newFile('jpg');
    expect(await f.persons.save(_withPhoto(committed, minhId, c)), isErrUnknown());
    expect(f.family.snapshot(), equals(committed));
    expect(_dangling(f.family.snapshot(), f.media), isEmpty);
  }, timeout: _timeout);
}
