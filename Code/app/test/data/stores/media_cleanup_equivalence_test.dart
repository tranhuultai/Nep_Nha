// Story 1.3 · M2 Data Extraction (RED) · F-01: chứng minh TƯƠNG ĐƯƠNG hành vi của
// `deleteUnreferencedMedia` (data/stores/media_cleanup.dart) với bản CP1.
//
// F-01 (active-story.json): hợp nhất việc tính "path đang dùng" với `mediaPathsOf` CHỈ KHI QA chứng minh
// tương đương. Chứng minh ở đây là VI PHÂN: công thức CŨ được viết lại độc lập trong test (`_cp1Oracle`:
// inUse = {photoPath≠null} ∪ {Recording.filePath}; toDelete = candidates.toSet().difference(inUse); vòng
// xóa từng path, gom lỗi) và một công thức thứ hai viết tường minh bằng vòng lặp (`_loopOracle`); cả hai
// được so với hàm thật trên (1) kho ca có tên, (2) 400 ca ngẫu nhiên có seed cố định, (3) tích hợp
// Person.delete/Recording.delete với ảnh dùng chung trên InMemoryFamilyStore + Store*Repository.
//
// RED hợp lệ ở baseline f830187: data/stores/media_cleanup.dart và các URI canonical chưa tồn tại.
// Không dùng sleep/Future.delayed.
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/data/repositories/store_person_repository.dart';
import 'package:nepnha/data/repositories/store_recording_repository.dart';
import 'package:nepnha/data/stores/in_memory_family_store.dart';
import 'package:nepnha/data/stores/media_cleanup.dart';
import 'package:nepnha/domain/entities/media_cleanup_incomplete.dart';
import 'package:nepnha/domain/repositories/media_storage.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import '../data_test_helpers.dart';
import '../fake_media_storage.dart';

const _timeout = Timeout(Duration(seconds: 20));

final _sample = sampleFamily();
final _sampleRecPath = _sample.recordings.single.filePath;

// ─────────────────────────────────────────────────────────────────────────────
// Oracle độc lập (không import mediaPathsOf, không import mã dưới kiểm)
// ─────────────────────────────────────────────────────────────────────────────

/// Bản sao NGUYÊN VĂN logic CP1 của `deleteUnreferencedMedia` (Code/app/lib/data/media_storage.dart ở M1).
Future<Result<void>> _cp1Oracle(
  MediaStorage media,
  Iterable<String> candidates,
  FamilySnapshot after,
) async {
  final Set<String> toDelete;
  try {
    final inUse = <String>{
      for (final p in after.persons) ?p.photoPath,
      for (final r in after.recordings) r.filePath,
    };
    toDelete = candidates.toSet().difference(inUse);
  } catch (e) {
    return Err(Unknown(e));
  }
  final failed = <String>[];
  for (final path in toDelete) {
    try {
      if (await media.delete(path) is Err<void>) failed.add(path);
    } catch (_) {
      failed.add(path);
    }
  }
  if (failed.isEmpty) return const Ok(null);
  return Err(Unknown(MediaCleanupIncomplete(List.unmodifiable(failed))));
}

/// Tập path đang dùng, viết tường minh bằng vòng lặp (công thức thứ hai, độc lập với Set literal).
Set<String> _inUseByLoop(FamilySnapshot s) {
  final out = <String>{};
  for (final p in s.persons) {
    final photo = p.photoPath;
    if (photo != null) out.add(photo);
  }
  for (final r in s.recordings) {
    out.add(r.filePath);
  }
  return out;
}

/// Danh sách path kỳ vọng bị gọi xóa: lần xuất hiện ĐẦU của mỗi candidate, bỏ path đang dùng.
List<String> _expectedCallsByLoop(Iterable<String> candidates, FamilySnapshot after) {
  final inUse = _inUseByLoop(after);
  final seen = <String>{};
  final out = <String>[];
  for (final c in candidates) {
    if (inUse.contains(c)) continue;
    if (seen.add(c)) out.add(c);
  }
  return out;
}

// ─────────────────────────────────────────────────────────────────────────────
// Kho ca
// ─────────────────────────────────────────────────────────────────────────────

const _a = 'media/a.jpg';
const _b = 'media/b.jpg';
const _c = 'media/c.m4a';
const _d = 'media/d.m4a';

FamilySnapshot _snapshot({
  Map<String, String> photos = const {},
  List<Recording> recordings = const [],
  bool keepSampleRecording = false,
}) => _sample.copyWith(
  persons: [
    for (final p in _sample.persons)
      photos.containsKey(p.id) ? p.copyWith(photoPath: photos[p.id]) : p,
  ],
  recordings: [if (keepSampleRecording) ..._sample.recordings, ...recordings],
);

Recording _rec(String id, String path, {String teller = khangId, String subject = hoaId}) =>
    Recording(
      id: id,
      tellerId: teller,
      subjectId: subject,
      filePath: path,
      consentRecorded: true,
      durationSeconds: 5,
      createdAt: DateTime.utc(2026, 12, 2),
    );

FamilySnapshot _empty() => FamilySnapshot(
  household: _sample.household,
  persons: const [],
  marriages: const [],
  deathDates: const [],
  dateSources: const [],
  recordings: const [],
  familyRules: _sample.familyRules,
  customRules: const [],
);

final class _Boom extends Error {}

/// Một đối tượng lỗi dùng chung cho cả hai lần chạy (oracle và hàm thật) để so `Err(Unknown(cause))`
/// bằng đồng nhất đối tượng; `Error` không có `==` theo giá trị.
final _sharedBoom = _Boom();

final class _Case {
  _Case(
    this.name,
    this.snapshot,
    this.candidates, {
    this.failOn = const {},
    this.throwOn = const {},
    this.expectedCalls,
    this.expectOk,
  });

  final String name;
  final FamilySnapshot snapshot;

  /// Nhà máy iterable (iterable `sync*` chỉ duyệt được một lần).
  final Iterable<String> Function() candidates;
  final Set<String> failOn;
  final Set<String> throwOn;

  /// Kỳ vọng tuyệt đối (null → chỉ so vi phân).
  final List<String>? expectedCalls;
  final bool? expectOk;
}

Iterable<String> _throwsFirst() sync* {
  throw _sharedBoom;
}

Iterable<String> _throwsAfter(List<String> items) sync* {
  yield* items;
  throw _sharedBoom;
}

List<_Case> _namedCases() => [
  _Case(
    'ảnh dùng chung bởi hai người: path còn tham chiếu không bị xóa',
    _snapshot(photos: {minhId: _a, lanId: _a}, keepSampleRecording: true),
    () => [_a, _b],
    expectedCalls: [_b],
  ),
  _Case(
    'path còn được Recording tham chiếu không bị xóa',
    _snapshot(recordings: [_rec('r1', _c)]),
    () => [_c, _d],
    expectedCalls: [_d],
  ),
  _Case(
    'path dùng chung giữa ảnh người và ghi âm',
    _snapshot(photos: {minhId: _a}, recordings: [_rec('r1', _a)]),
    () => [_a],
    expectedCalls: const [],
  ),
  _Case(
    'photoPath null không đưa phần tử null/“null” vào tập đang dùng: candidate khác vẫn bị xóa',
    _snapshot(),
    () => [_a],
    expectedCalls: [_a],
  ),
  _Case(
    'trùng lặp trong candidates: mỗi path xóa tối đa một lần, giữ thứ tự xuất hiện đầu',
    _snapshot(),
    () => [_b, _a, _b, _b, _a],
    expectedCalls: [_b, _a],
  ),
  _Case(
    'candidate không được tham chiếu và không tồn tại trong kho vẫn được gọi xóa (idempotent)',
    _snapshot(),
    () => ['media/khong-ton-tai.jpg'],
    expectedCalls: ['media/khong-ton-tai.jpg'],
    expectOk: true,
  ),
  _Case(
    'snapshot rỗng: mọi candidate bị xóa',
    _empty(),
    () => [_a, _c, _d],
    expectedCalls: [_a, _c, _d],
  ),
  _Case('candidates rỗng: không gọi xóa, Ok', _snapshot(), () => const <String>[], expectedCalls: const [], expectOk: true),
  _Case(
    'candidates là Set và là Iterable lười (map): cùng kết quả',
    _snapshot(photos: {minhId: _a}),
    () => {_a, _b}.map((e) => e),
    expectedCalls: [_b],
  ),
  _Case(
    'iterable ném trước phần tử đầu → Err(Unknown(cause)), 0 delete',
    _snapshot(),
    _throwsFirst,
    expectedCalls: const [],
    expectOk: false,
  ),
  _Case(
    'iterable ném sau phần tử đầu → Err(Unknown(cause)), 0 delete (không xóa nửa chừng)',
    _snapshot(),
    () => _throwsAfter([_a, _b]),
    expectedCalls: const [],
    expectOk: false,
  ),
  _Case(
    'media.delete trả Err cho một path: MediaCleanupIncomplete[path], các path khác vẫn bị xóa',
    _snapshot(),
    () => [_a, _b, _c],
    failOn: {_b},
    expectedCalls: [_a, _b, _c],
    expectOk: false,
  ),
  _Case(
    'media.delete ném cho một path: MediaCleanupIncomplete[path]',
    _snapshot(),
    () => [_a, _b],
    throwOn: {_a},
    expectedCalls: [_a, _b],
    expectOk: false,
  ),
  _Case(
    'lỗi theo hai cách (ném rồi Err): failedPaths theo thứ tự candidate',
    _snapshot(),
    () => [_c, _a, _b],
    throwOn: {_c},
    failOn: {_b},
    expectedCalls: [_c, _a, _b],
    expectOk: false,
  ),
  _Case(
    'mọi path đều lỗi: failedPaths đủ và đúng thứ tự',
    _snapshot(),
    () => [_d, _c, _b, _a],
    failOn: {_a, _b, _c, _d},
    expectedCalls: [_d, _c, _b, _a],
    expectOk: false,
  ),
  _Case(
    'path lỗi trùng lặp trong candidates: chỉ một lần gọi, failedPaths không lặp',
    _snapshot(),
    () => [_a, _a, _a],
    failOn: {_a},
    expectedCalls: [_a],
    expectOk: false,
  ),
  _Case(
    'candidate không hợp lệ (traversal / tuyệt đối): MediaStorage từ chối → gom vào failedPaths, không ném',
    _snapshot(),
    () => ['media/../evil.jpg', '/abs/x.jpg', _a],
    expectedCalls: ['media/../evil.jpg', '/abs/x.jpg', _a],
    expectOk: false,
  ),
  _Case(
    'candidate trùng path ghi âm mẫu và ảnh khác: chỉ path không dùng bị xóa',
    _snapshot(keepSampleRecording: true, photos: {khangId: _a}),
    () => [_sampleRecPath, _a, _b],
    expectedCalls: [_b],
  ),
];

Future<({Result<void> result, List<String> calls})> _run(
  Future<Result<void>> Function(MediaStorage, Iterable<String>, FamilySnapshot) fn,
  _Case c,
) async {
  final media = FakeMediaStorage(failOn: {...c.failOn}, throwOn: {...c.throwOn});
  final result = await fn(media, c.candidates(), c.snapshot);
  return (result: result, calls: List.of(media.deleteCalls));
}

void main() {
  group('F-01 deleteUnreferencedMedia ≡ công thức CP1 (kho ca có tên)', () {
    for (final c in _namedCases()) {
      test('F-01 ${c.name}', () async {
        final old = await _run(_cp1Oracle, c);
        final real = await _run(deleteUnreferencedMedia, c);

        expect(real.calls, equals(old.calls), reason: 'cùng chuỗi lời gọi media.delete (đúng thứ tự)');
        expect(real.result, equals(old.result), reason: 'cùng kết quả Ok/Err và cùng failedPaths/cause');
        if (c.expectedCalls != null) {
          expect(real.calls, equals(c.expectedCalls), reason: 'kỳ vọng tuyệt đối của ca');
        }
        expect(
          real.calls.toSet(),
          hasLength(real.calls.length),
          reason: 'mỗi path gọi xóa tối đa một lần',
        );
        for (final path in real.calls) {
          expect(
            _inUseByLoop(c.snapshot).contains(path),
            isFalse,
            reason: 'không xóa path còn được snapshot tham chiếu: $path',
          );
        }
        if (c.expectOk != null) {
          expect(real.result is Ok<void>, c.expectOk, reason: '${real.result}');
        }
      }, timeout: _timeout);
    }

    test('F-01 iterable ném: cause được giữ nguyên (cùng đối tượng) trong Err(Unknown(cause))', () async {
      final media = FakeMediaStorage();
      final error = _Boom();
      Iterable<String> boom() sync* {
        yield _a;
        throw error;
      }

      final result = await deleteUnreferencedMedia(media, boom(), _snapshot());

      expect(result, isA<Err<void>>());
      final failure = (result as Err<void>).failure;
      expect(failure, isA<Unknown>());
      expect((failure as Unknown).cause, same(error));
      expect(media.deleteCalls, isEmpty);
    }, timeout: _timeout);

    test('F-01 MediaCleanupIncomplete.failedPaths trả về không sửa được; Err mang đúng kiểu canonical', () async {
      final media = FakeMediaStorage(failOn: {_a});

      final result = await deleteUnreferencedMedia(media, [_a], _snapshot());

      final cause = ((result as Err<void>).failure as Unknown).cause;
      expect(cause, isA<MediaCleanupIncomplete>());
      expect(() => (cause as MediaCleanupIncomplete).failedPaths.add('x'), throwsUnsupportedError);
    }, timeout: _timeout);
  });

  group('F-01 vi phân ngẫu nhiên (seed cố định) hàm thật ≡ CP1 ≡ vòng lặp tường minh', () {
    test('F-01 400 ca ngẫu nhiên: lời gọi xóa, kết quả, thứ tự đều trùng cả hai công thức', () async {
      final rnd = Random(20261202);
      final pool = [for (var i = 0; i < 8; i++) 'media/p$i.jpg'];
      final withInvalid = [...pool, 'media/../evil.jpg', '/abs/x.jpg', 'x.jpg'];
      const holders = [minhId, lanId, hanhId, tungId, namId, thuId];

      for (var i = 0; i < 400; i++) {
        final photos = <String, String>{
          for (final id in holders)
            if (rnd.nextBool()) id: pool[rnd.nextInt(pool.length)],
        };
        final recordings = [
          for (var r = 0; r < rnd.nextInt(4); r++) _rec('r$r', pool[rnd.nextInt(pool.length)]),
        ];
        final candidates = [
          for (var k = 0; k < rnd.nextInt(14); k++) withInvalid[rnd.nextInt(withInvalid.length)],
        ];
        final failOn = {for (final p in pool) if (rnd.nextInt(5) == 0) p};
        final throwOn = {for (final p in pool) if (rnd.nextInt(7) == 0) p};
        final c = _Case(
          'ngẫu nhiên $i',
          _snapshot(photos: photos, recordings: recordings),
          () => List.of(candidates),
          failOn: failOn,
          throwOn: throwOn,
        );
        final why = 'ca #$i photos=$photos recs=${[for (final r in recordings) r.filePath]} '
            'candidates=$candidates failOn=$failOn throwOn=$throwOn';

        final old = await _run(_cp1Oracle, c);
        final real = await _run(deleteUnreferencedMedia, c);

        expect(real.calls, equals(old.calls), reason: why);
        expect(real.result, equals(old.result), reason: why);
        expect(real.calls, equals(_expectedCallsByLoop(candidates, c.snapshot)), reason: why);
        final expectedFailed = [
          for (final p in real.calls)
            if (failOn.contains(p) || throwOn.contains(p) || !_isValid(p)) p,
        ];
        if (expectedFailed.isEmpty) {
          expect(real.result, isA<Ok<void>>(), reason: why);
        } else {
          expect(
            real.result,
            equals(Err<void>(Unknown(MediaCleanupIncomplete(expectedFailed)))),
            reason: why,
          );
        }
      }
    }, timeout: _timeout);
  });

  group('F-01 tích hợp: Person.delete / Recording.delete dùng đường dọn media đã hợp nhất', () {
    /// Danh sách xóa kỳ vọng theo công thức CP1 từ snapshot trước/sau (độc lập với mã dưới kiểm).
    List<String> expectedForPersonDelete(FamilySnapshot before, FamilySnapshot after, String id) {
      final person = before.personById(id)!;
      final removedRecordings = before.recordings.where((r) => r.tellerId == id || r.subjectId == id);
      final candidates = [?person.photoPath, for (final r in removedRecordings) r.filePath];
      return candidates.toSet().difference(_inUseByLoop(after)).toList();
    }

    ({InMemoryFamilyStore store, FakeMediaStorage media, StorePersonRepository persons, StoreRecordingRepository recs})
    env() {
      final store = InMemoryFamilyStore(initial: sampleFamily());
      final media = FakeMediaStorage();
      addTearDown(store.dispose);
      addTearDown(media.releaseAll);
      return (
        store: store,
        media: media,
        persons: StorePersonRepository(store, media),
        recs: StoreRecordingRepository(store, media),
      );
    }

    test('F-01 xóa người có ảnh dùng chung với người khác → tệp giữ; xóa người cuối → tệp xóa đúng 1 lần', () async {
      final e = env();
      final p = okValue(await e.media.saveBytes([1], extension: 'jpg'));
      okValue(await e.persons.save(_sample.personById(minhId)!.copyWith(photoPath: p)));
      okValue(await e.persons.save(_sample.personById(lanId)!.copyWith(photoPath: p)));

      var before = e.store.snapshot;
      expect(await e.persons.delete(minhId), isA<Ok<void>>());
      expect(e.media.deleteCalls, equals(expectedForPersonDelete(before, e.store.snapshot, minhId)));
      expect(e.media.deleteCalls, isEmpty);

      before = e.store.snapshot;
      expect(await e.persons.delete(lanId), isA<Ok<void>>());
      expect(e.media.deleteCalls, equals(expectedForPersonDelete(before, e.store.snapshot, lanId)));
      expect(e.media.deleteCalls, equals([p]));
      expect(e.media.inner.files.containsKey(p), isFalse);
    }, timeout: _timeout);

    test('F-01 xóa người: ảnh + nhiều ghi âm cascade, một ghi âm dùng chung với bản ghi khác → đúng danh sách như CP1',
        () async {
      final e = env();
      final photo = okValue(await e.media.saveBytes([1], extension: 'jpg'));
      final own = okValue(await e.media.saveBytes([2], extension: 'm4a'));
      final shared = okValue(await e.media.saveBytes([3], extension: 'm4a'));
      okValue(await e.persons.save(_sample.personById(minhId)!.copyWith(photoPath: photo)));
      okValue(await e.recs.save(_rec('r1', own, teller: minhId, subject: lanId)));
      okValue(await e.recs.save(_rec('r2', shared, teller: lanId, subject: minhId)));
      okValue(await e.recs.save(_rec('r3', shared, teller: anId, subject: binhId)));
      final before = e.store.snapshot;

      expect(await e.persons.delete(minhId), isA<Ok<void>>());

      final expected = expectedForPersonDelete(before, e.store.snapshot, minhId);
      expect(expected, equals([photo, own]));
      expect(e.media.deleteCalls, equals(expected));
      expect(e.media.inner.files.containsKey(shared), isTrue, reason: 'r3 còn tham chiếu');
      expect(e.store.pendingMediaDeletions, isEmpty);
    }, timeout: _timeout);

    test('F-01 xóa người có ảnh và ghi âm cùng path → gọi xóa đúng 1 lần như CP1', () async {
      final e = env();
      final p = okValue(await e.media.saveBytes([1], extension: 'jpg'));
      okValue(await e.persons.save(_sample.personById(minhId)!.copyWith(photoPath: p)));
      okValue(await e.recs.save(_rec('r1', p, teller: minhId, subject: lanId)));
      final before = e.store.snapshot;

      expect(await e.persons.delete(minhId), isA<Ok<void>>());

      expect(e.media.deleteCalls, equals(expectedForPersonDelete(before, e.store.snapshot, minhId)));
      expect(e.media.deleteCalls, equals([p]));
    }, timeout: _timeout);

    test('F-01 xóa người không ảnh, không ghi âm → không gọi media.delete', () async {
      final e = env();

      expect(await e.persons.delete(binhId), isA<Ok<void>>());

      expect(e.media.deleteCalls, isEmpty);
    }, timeout: _timeout);

    test('F-01 xóa người khi ảnh của họ trùng path với ghi âm của người khác → giữ tệp', () async {
      final e = env();
      final p = okValue(await e.media.saveBytes([1], extension: 'jpg'));
      okValue(await e.persons.save(_sample.personById(binhId)!.copyWith(photoPath: p)));
      okValue(await e.recs.save(_rec('r1', p, teller: anId, subject: cuongId)));

      expect(await e.persons.delete(binhId), isA<Ok<void>>());

      expect(e.media.deleteCalls, isEmpty);
      expect(e.media.inner.files.containsKey(p), isTrue);
    }, timeout: _timeout);

    test('F-01 Recording.delete: path dùng chung với ảnh người → giữ; path riêng → xóa đúng 1 lần', () async {
      final e = env();
      final shared = okValue(await e.media.saveBytes([1], extension: 'jpg'));
      final own = okValue(await e.media.saveBytes([2], extension: 'm4a'));
      okValue(await e.persons.save(_sample.personById(binhId)!.copyWith(photoPath: shared)));
      okValue(await e.recs.save(_rec('r1', shared, teller: anId, subject: cuongId)));
      okValue(await e.recs.save(_rec('r2', own, teller: anId, subject: cuongId)));

      expect(await e.recs.delete('r1'), isA<Ok<void>>());
      expect(e.media.deleteCalls, isEmpty, reason: 'ảnh của Bình còn tham chiếu');
      expect(await e.recs.delete('r2'), isA<Ok<void>>());

      expect(e.media.deleteCalls, equals([own]));
      expect(e.media.inner.files.containsKey(shared), isTrue);
      expect(e.media.inner.files.containsKey(own), isFalse);
    }, timeout: _timeout);

    test('F-01 xóa người mẫu có ghi âm (Khang): path ghi âm mẫu được yêu cầu xóa đúng 1 lần', () async {
      final e = env();
      final before = e.store.snapshot;

      expect(await e.persons.delete(khangId), isA<Ok<void>>());

      expect(e.media.deleteCalls, equals(expectedForPersonDelete(before, e.store.snapshot, khangId)));
      expect(e.media.deleteCalls, equals([_sampleRecPath]));
    }, timeout: _timeout);

    test('F-01 lỗi xóa khi dọn: Err(MediaCleanupIncomplete) đúng danh sách như helper CP1, bản ghi không rollback',
        () async {
      final e = env();
      final photo = okValue(await e.media.saveBytes([1], extension: 'jpg'));
      final audio = okValue(await e.media.saveBytes([2], extension: 'm4a'));
      okValue(await e.persons.save(_sample.personById(minhId)!.copyWith(photoPath: photo)));
      okValue(await e.recs.save(_rec('r1', audio, teller: minhId, subject: lanId)));
      e.media.failOn.add(photo);
      e.media.throwOn.add(audio);
      final before = e.store.snapshot;

      final result = await e.persons.delete(minhId);

      final oracleMedia = FakeMediaStorage(failOn: {photo}, throwOn: {audio});
      final oracle = await _cp1Oracle(oracleMedia, [photo, audio], e.store.snapshot);
      expect(result, equals(oracle));
      expect(result, equals(Err<void>(Unknown(MediaCleanupIncomplete([photo, audio])))));
      expect(e.store.snapshot.personById(minhId), isNull);
      expect(before.personById(minhId), isNotNull);
    }, timeout: _timeout);
  });
}

bool _isValid(String path) {
  // Cùng luật CP1 viết lại độc lập (media/…, không .., không \, không :, không đoạn rỗng).
  if (!path.startsWith('media/')) return false;
  if (path.contains(r'\') || path.contains(':')) return false;
  final parts = path.split('/');
  if (parts.length < 2) return false;
  return parts.every((s) => s.isNotEmpty && s != '.' && s != '..');
}
