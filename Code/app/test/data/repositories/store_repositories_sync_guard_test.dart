// Story 1.3 · CP2-C (RED) · AC#2 · FIND-M2-03: phần kiểm ĐỒNG BỘ của delete không được ném.
//
// Nguồn: TV2-CP2-PREP.md §1 (FIND-M2-03: "Store{Person,Recording}Repository.delete không bọc try/catch phần kiểm
// đồng bộ" → đề xuất Bọc), §3 (CP2-C: "bọc try/catch → Err(Unknown)"); ADR-006 (không ném exception qua ranh giới lớp).
//
// Hiện trạng: `StorePersonRepository.delete` / `StoreRecordingRepository.delete` là hàm thường (không `async`) trả
// `Future`; dòng đầu tiên `_store.snapshot...` chạy ĐỒNG BỘ trước khi tạo Future, nên nếu `store.snapshot` ném (store
// persistent hỏng/đóng bất thường) lời gọi ném ra ngoài thay vì trả `Err`. Hợp đồng cần: không ném (kể cả đồng bộ),
// trả `Err(Unknown(cause))` với cause là chính ngoại lệ, không gọi `media.delete`.
//
// Test dùng `_FaultyStore` (bọc InMemoryFamilyStore thật) để ép lỗi ở đúng hai điểm đồng bộ của repository:
// getter `snapshot` và lời gọi `commitThenCleanUpMedia`.
//
// RED hợp lệ: chạy được và ĐỎ về hành vi (lời gọi ném đồng bộ) trên mã hiện tại.
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/data/models/family_state.dart';
import 'package:nepnha/data/repositories/store_person_repository.dart';
import 'package:nepnha/data/repositories/store_recording_repository.dart';
import 'package:nepnha/data/stores/family_store.dart';
import 'package:nepnha/data/stores/in_memory_family_store.dart';
import 'package:nepnha/domain/entities/stored_reminder.dart';
import 'package:nepnha/domain/repositories/media_storage.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import '../data_test_helpers.dart';
import '../fake_media_storage.dart';

final class _Boom extends Error {}

/// Store bọc `InMemoryFamilyStore` thật, có thể ném đồng bộ ở getter `snapshot` hoặc `commitThenCleanUpMedia`.
final class _FaultyStore implements FamilyStore {
  _FaultyStore(this.inner);

  final InMemoryFamilyStore inner;
  Object? throwOnSnapshot;
  Object? throwOnCommitThenCleanUp;

  @override
  FamilySnapshot get snapshot {
    final error = throwOnSnapshot;
    if (error != null) throw error;
    return inner.snapshot;
  }

  @override
  List<StoredReminder> get reminders => inner.reminders;

  @override
  Set<String> get pendingMediaDeletions => inner.pendingMediaDeletions;

  @override
  Stream<T> watchSnapshot<T>(T Function(FamilySnapshot s) read) => inner.watchSnapshot(read);

  @override
  Stream<List<StoredReminder>> watchReminders() => inner.watchReminders();

  @override
  Future<Result<void>> commit(FamilyChange change) => inner.commit(change);

  @override
  Future<Result<void>> commitThenCleanUpMedia(FamilyChange change, MediaStorage media) {
    final error = throwOnCommitThenCleanUp;
    if (error != null) throw error;
    return inner.commitThenCleanUpMedia(change, media);
  }

  @override
  Future<Result<void>> cleanUpUnreferencedMedia(MediaStorage media, Iterable<String> candidates) =>
      inner.cleanUpUnreferencedMedia(media, candidates);

  @override
  Future<void> dispose() => inner.dispose();
}

/// Kỳ vọng: lời gọi KHÔNG ném (đồng bộ), Future hoàn tất `Err(Unknown(cause))`.
Future<void> _expectErrNotThrown(
  Future<Result<void>> Function() call,
  Object cause,
) async {
  late Future<Result<void>> future;
  expect(() => future = call(), returnsNormally, reason: 'delete không được ném đồng bộ');
  final result = await future;
  expect(result, isErrUnknown());
  expect(((result as Err<void>).failure as Unknown).cause, same(cause));
}

void main() {
  late _FaultyStore store;
  late FakeMediaStorage media;
  late StorePersonRepository persons;
  late StoreRecordingRepository recordings;
  final recordingId = sampleFamily().recordings.single.id;

  setUp(() {
    store = _FaultyStore(InMemoryFamilyStore(initial: sampleFamily()));
    media = FakeMediaStorage();
    persons = StorePersonRepository(store, media);
    recordings = StoreRecordingRepository(store, media);
    addTearDown(store.dispose);
  });

  group('FIND-M2-03 Person.delete: kiểm đồng bộ không ném', () {
    test('AC#2 store.snapshot ném → Err(Unknown(cause)), không ném đồng bộ, không gọi media.delete', () async {
      final error = _Boom();
      store.throwOnSnapshot = error;

      await _expectErrNotThrown(() => persons.delete(minhId), error);

      expect(media.deleteCalls, isEmpty);
    });

    test('AC#2 commitThenCleanUpMedia ném đồng bộ → Err(Unknown(cause)), không ném, snapshot nguyên', () async {
      final error = _Boom();
      store.throwOnCommitThenCleanUp = error;

      await _expectErrNotThrown(() => persons.delete(minhId), error);

      expect(store.inner.snapshot, equals(sampleFamily()));
      expect(media.deleteCalls, isEmpty);
    });

    test('AC#2 hồi quy: store lành thì id vắng → Ok, id thật → Ok và người mất', () async {
      expect(await persons.delete(missingId), isA<Ok<void>>());
      expect(await persons.delete(phongId), isA<Ok<void>>());

      expect(store.inner.snapshot.personById(phongId), isNull);
    });

    test('AC#2 sau một lần lỗi ném, store lành lại thì delete chạy bình thường (không kẹt trạng thái)', () async {
      store.throwOnSnapshot = _Boom();
      expect(await persons.delete(phongId), isErrUnknown());
      store.throwOnSnapshot = null;

      expect(await persons.delete(phongId), isA<Ok<void>>());
      expect(store.inner.snapshot.personById(phongId), isNull);
    });
  });

  group('FIND-M2-03 Recording.delete: kiểm đồng bộ không ném', () {
    test('AC#2 store.snapshot ném → Err(Unknown(cause)), không ném đồng bộ, không gọi media.delete', () async {
      final error = _Boom();
      store.throwOnSnapshot = error;

      await _expectErrNotThrown(() => recordings.delete(recordingId), error);

      expect(media.deleteCalls, isEmpty);
    });

    test('AC#2 commitThenCleanUpMedia ném đồng bộ → Err(Unknown(cause)), không ném, bản ghi nguyên', () async {
      final error = _Boom();
      store.throwOnCommitThenCleanUp = error;

      await _expectErrNotThrown(() => recordings.delete(recordingId), error);

      expect(store.inner.snapshot.recordings, hasLength(1));
      expect(media.deleteCalls, isEmpty);
    });

    test('AC#2 hồi quy: store lành thì id vắng → Ok, id thật → Ok và bản ghi mất', () async {
      expect(await recordings.delete(missingId), isA<Ok<void>>());
      expect(await recordings.delete(recordingId), isA<Ok<void>>());

      expect(store.inner.snapshot.recordings, isEmpty);
    });

    test('AC#2 sau một lần lỗi ném, store lành lại thì delete chạy bình thường', () async {
      store.throwOnSnapshot = _Boom();
      expect(await recordings.delete(recordingId), isErrUnknown());
      store.throwOnSnapshot = null;

      expect(await recordings.delete(recordingId), isA<Ok<void>>());
      expect(store.inner.snapshot.recordings, isEmpty);
    });
  });
}
