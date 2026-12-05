// PKG-D1 CP1 vòng sửa 2 · Story 1.3 AC#4 · finding Codex D1-02, D1-07. Viết từ hợp đồng "Vòng sửa 2"
// (PKG-D1.cp1.contracts.md) trước khi cài đặt (RED — API mới, lỗi biên dịch ở RED là chấp nhận được).
// API mới (additive) của InMemoryFamilyStore:
//   Future<Result<void>> cleanUpUnreferencedMedia(MediaStorage media, Iterable<String> candidates)
//   Set<String> get pendingMediaDeletions   (bản sao chỉ đọc)
// Semantics: toDelete = candidates.toSet() − inUse(snapshot hiện tại) − đặt chỗ đang có; đặt chỗ đồng bộ,
// nhả từng path trong finally; lỗi chuẩn bị → Err(Unknown(cause)), không đặt chỗ, không gọi delete;
// sau dispose → Err, không gọi media.
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/data/stores/in_memory_family_store.dart';
import 'package:nepnha/domain/entities/media_cleanup_incomplete.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import 'data_test_helpers.dart';
import 'fake_media_storage.dart';

const _timeout = Timeout(Duration(seconds: 5));

final class _Fixture {
  _Fixture() : store = InMemoryFamilyStore(initial: sampleFamily()), media = FakeMediaStorage() {
    addTearDown(media.releaseAll);
  }

  final InMemoryFamilyStore store;
  final FakeMediaStorage media;

  Future<String> newFile(String ext) async => okValue(await media.saveBytes([1, 2, 3], extension: ext));

  bool fileExists(String path) => media.inner.files.containsKey(path);
}

Matcher _cleanupIncomplete(List<String> paths) => isA<Err<void>>().having(
  (e) => e.failure,
  'failure',
  isA<Unknown>().having(
    (u) => u.cause,
    'cause',
    isA<MediaCleanupIncomplete>().having((c) => c.failedPaths, 'failedPaths', unorderedEquals(paths)),
  ),
);

Matcher _errUnknownStateError() => isA<Err<void>>().having(
  (e) => e.failure,
  'failure',
  isA<Unknown>().having((u) => u.cause, 'cause', isA<StateError>()),
);

Iterable<String> _throwsBeforeFirst() sync* {
  throw StateError('iterable hỏng trước phần tử đầu');
}

Iterable<String> _throwsAfterOne(String first) sync* {
  yield first;
  throw StateError('iterable hỏng giữa chừng');
}

void main() {
  final sample = sampleFamily();
  final sampleRec = sample.recordings.single;

  group('D1-02 AC#4 cleanUpUnreferencedMedia: chọn path cần xóa theo snapshot HIỆN TẠI', () {
    test('D1-02 AC#4 path còn được tham chiếu → không xóa; path không tham chiếu → xóa, Ok', () async {
      final f = _Fixture();
      final used = await f.newFile('jpg');
      final unused = await f.newFile('jpg');
      okValue(f.store.update((s) => s.copyWith(
        persons: [for (final p in s.persons) p.id == minhId ? p.copyWith(photoPath: used) : p],
      )));

      final result = await f.store.cleanUpUnreferencedMedia(f.media, [used, unused, sampleRec.filePath]);

      expect(result, isA<Ok<void>>());
      expect(f.fileExists(used), isTrue);
      expect(f.fileExists(unused), isFalse);
      expect(f.media.deleteCalls, equals([unused]), reason: 'không gọi delete cho path đang dùng');
      expect(f.store.pendingMediaDeletions, isEmpty);
    }, timeout: _timeout);

    test('D1-02 AC#4 khử trùng lặp: cùng path nhiều lần → delete đúng 1 lần', () async {
      final f = _Fixture();
      final p = await f.newFile('jpg');

      final result = await f.store.cleanUpUnreferencedMedia(f.media, [p, p, p]);

      expect(result, isA<Ok<void>>());
      expect(f.media.deleteCount(p), 1);
      expect(f.fileExists(p), isFalse);
    }, timeout: _timeout);

    test('D1-02 AC#4 hai lần gọi chồng lấn cùng path → delete 1 lần; lần sau không chờ lần trước', () async {
      final f = _Fixture();
      final p = await f.newFile('jpg');
      final gate = f.media.gate(p);

      final first = f.store.cleanUpUnreferencedMedia(f.media, [p]);
      await gate.entered;
      final second = await f.store.cleanUpUnreferencedMedia(f.media, [p]);

      expect(second, isA<Ok<void>>(), reason: 'path đang do cleanup khác giữ → bỏ qua, không tính lỗi');
      expect(f.media.deleteCount(p), 1);
      gate.release();
      expect(await first, isA<Ok<void>>());
      expect(f.media.deleteCount(p), 1);
      expect(f.fileExists(p), isFalse);
    }, timeout: _timeout);
  });

  group('D1-02 AC#4 pendingMediaDeletions', () {
    for (final mode in ['Ok', 'Err', 'throw']) {
      test('D1-02 AC#4 chứa mọi path đã đặt chỗ khi cổng chặn; rỗng sau khi xong ($mode)', () async {
        final f = _Fixture();
        final a = await f.newFile('jpg');
        final b = await f.newFile('m4a');
        if (mode == 'Err') f.media.failOn.add(a);
        if (mode == 'throw') f.media.throwOn.add(a);
        final gate = f.media.gate(a);

        final cleaning = f.store.cleanUpUnreferencedMedia(f.media, [a, b]);
        await gate.entered;

        expect(f.store.pendingMediaDeletions, equals({a, b}), reason: 'đặt chỗ đồng bộ trước await đầu tiên');
        gate.release();
        final result = await cleaning;

        expect(f.store.pendingMediaDeletions, isEmpty, reason: 'nhả trong finally');
        expect(result, mode == 'Ok' ? isA<Ok<void>>() : _cleanupIncomplete([a]));
        expect(f.fileExists(b), isFalse);
      }, timeout: _timeout);
    }

    test('D1-02 AC#4 pendingMediaDeletions là bản sao chỉ đọc', () async {
      final f = _Fixture();
      final p = await f.newFile('jpg');
      final gate = f.media.gate(p);
      final cleaning = f.store.cleanUpUnreferencedMedia(f.media, [p]);
      await gate.entered;

      expect(() => f.store.pendingMediaDeletions.add('media/khac.jpg'), throwsUnsupportedError);
      expect(() => f.store.pendingMediaDeletions.remove(p), throwsUnsupportedError);
      expect(f.store.pendingMediaDeletions, equals({p}));
      gate.release();
      await cleaning;
    }, timeout: _timeout);

    test('D1-02 AC#4 khi path đã đặt chỗ, store.update tham chiếu path đó → Err; sau khi nhả → Ok', () async {
      final f = _Fixture();
      final p = await f.newFile('jpg');
      final gate = f.media.gate(p);
      FamilySnapshot withPhoto(FamilySnapshot s) =>
          s.copyWith(persons: [for (final x in s.persons) x.id == lanId ? x.copyWith(photoPath: p) : x]);

      final cleaning = f.store.cleanUpUnreferencedMedia(f.media, [p]);
      await gate.entered;
      expect(f.store.update(withPhoto), isErrUnknown());
      expect(f.store.snapshot, equals(sample));
      gate.release();
      expect(await cleaning, isA<Ok<void>>());

      expect(f.store.pendingMediaDeletions, isEmpty);
      expect(f.store.update(withPhoto), isA<Ok<void>>(), reason: 'CP1 giữ hợp đồng hiện hành: chưa bắt buộc kiểm tệp tồn tại khi ghi tham chiếu; '
              'giới hạn đã ghi nhận, đánh giá lại ở CP2');
    }, timeout: _timeout);
  });

  group('D1-07 AC#4 cleanUpUnreferencedMedia: lỗi chuẩn bị và dispose', () {
    test('D1-07 iterable sync* ném trước phần tử đầu → Err(Unknown(StateError)), không xóa, không đặt chỗ', () async {
      final f = _Fixture();

      await expectLater(
        f.store.cleanUpUnreferencedMedia(f.media, _throwsBeforeFirst()),
        completion(_errUnknownStateError()),
      );
      expect(f.media.deleteCalls, isEmpty);
      expect(f.store.pendingMediaDeletions, isEmpty);
    }, timeout: _timeout);

    test('D1-07 iterable sync* ném sau 1 phần tử → Err(Unknown(StateError)), không xóa, không đặt chỗ', () async {
      final f = _Fixture();
      final p = await f.newFile('jpg');

      await expectLater(
        f.store.cleanUpUnreferencedMedia(f.media, _throwsAfterOne(p)),
        completion(_errUnknownStateError()),
      );
      expect(f.media.deleteCalls, isEmpty);
      expect(f.store.pendingMediaDeletions, isEmpty);
      expect(f.fileExists(p), isTrue);
    }, timeout: _timeout);

    test('D1-02 AC#2 sau dispose → Err(Unknown), không gọi media.delete, không đặt chỗ', () async {
      final f = _Fixture();
      final p = await f.newFile('jpg');
      await f.store.dispose();

      final result = await f.store.cleanUpUnreferencedMedia(f.media, [p]);

      expect(result, isErrUnknown());
      expect(f.media.deleteCalls, isEmpty);
      expect(f.store.pendingMediaDeletions, isEmpty);
      expect(f.fileExists(p), isTrue);
    }, timeout: _timeout);

    test('D1-02 AC#2 cleanup bắt đầu trước dispose → chạy tiếp tới hết, Ok, nhả đặt chỗ', () async {
      final f = _Fixture();
      final p = await f.newFile('jpg');
      final gate = f.media.gate(p);

      final cleaning = f.store.cleanUpUnreferencedMedia(f.media, [p]);
      await gate.entered;
      final disposing = f.store.dispose();
      gate.release();

      expect(await cleaning, isA<Ok<void>>());
      await disposing;
      expect(f.fileExists(p), isFalse);
      expect(f.store.pendingMediaDeletions, isEmpty);
    }, timeout: _timeout);

    test('D1-02 AC#4 sau lỗi (chuẩn bị, Err, throw), thao tác kế tiếp không treo và chạy đúng', () async {
      final f = _Fixture();
      final a = await f.newFile('jpg');
      final b = await f.newFile('jpg');
      final c = await f.newFile('jpg');
      f.media.failOn.add(a);
      f.media.throwOn.add(b);

      expect(await f.store.cleanUpUnreferencedMedia(f.media, _throwsBeforeFirst()), _errUnknownStateError());
      expect(await f.store.cleanUpUnreferencedMedia(f.media, [a]), _cleanupIncomplete([a]));
      expect(await f.store.cleanUpUnreferencedMedia(f.media, [b]), _cleanupIncomplete([b]));
      expect(await f.store.cleanUpUnreferencedMedia(f.media, [c]), isA<Ok<void>>());

      expect(f.fileExists(c), isFalse);
      expect(f.store.pendingMediaDeletions, isEmpty);
      expect(f.store.update((s) => s.copyWith(
        persons: [for (final x in s.persons) x.id == minhId ? x.copyWith(photoPath: a) : x],
      )), isA<Ok<void>>());
    }, timeout: _timeout);
  });
}
