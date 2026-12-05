// PKG-D1 CP1 vòng sửa 3 · Story 1.3 AC#2, AC#3, AC#4 · finding D1-02 (High), D1-06 (Medium), D1-07 (regression).
// Viết từ hợp đồng vòng sửa 3 (người dùng duyệt R7/R8) trước khi sửa mã sản phẩm (RED).
//
// D1-02: cleanUpUnreferencedMedia phải materialize `candidates` vào tập NỘI BỘ (vòng for) TRƯỚC khi đọc
//   snapshot; không gọi toSet()/difference/contains trên đối tượng của caller. Lỗi khi materialize →
//   Err(Unknown(cause)); dispose trong lúc materialize → Err(Unknown('InMemoryFamilyStore đã đóng')); cả hai:
//   0 lần delete, reservation rỗng. Invariant: ghi qua store trả Ok giữ tham chiếu p ⇒ cleanup không xóa p.
// D1-06: update: callback dispose() rồi trả null → Err(Unknown). updateReminders / ReminderRepository.replaceAll:
//   danh sách caller được copy ĐÚNG MỘT LẦN; kiểm id trên bản copy; kiểm _disposed sau copy và ngay trước
//   commit; commit chính bản copy.
// Đồng bộ: DeleteGate (Completer) + StreamProbe (event/done), timeout hữu hạn; không Future.delayed/flush().
import 'dart:async';
import 'dart:collection';

import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/data/repositories/store_family_repository.dart';
import 'package:nepnha/data/repositories/store_person_repository.dart';
import 'package:nepnha/data/repositories/store_recording_repository.dart';
import 'package:nepnha/data/repositories/store_reminder_repository.dart';
import 'package:nepnha/data/stores/in_memory_family_store.dart';
import 'package:nepnha/domain/entities/media_cleanup_incomplete.dart';
import 'package:nepnha/domain/entities/stored_reminder.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import 'data_test_helpers.dart';
import 'fake_media_storage.dart';
import 'stream_probe.dart';

const _timeout = Timeout(Duration(seconds: 5));
const _disposedMessage = 'InMemoryFamilyStore đã đóng';
const _rec2Id = '2d0b5e80-7f3c-4e4d-9a91-3c4d5e6f7081';

// ───────────────────────────── fixture media ─────────────────────────────

final class _Fixture {
  _Fixture() : store = InMemoryFamilyStore(initial: sampleFamily()), media = FakeMediaStorage() {
    family = InMemoryFamilyRepository(store);
    persons = InMemoryPersonRepository(store, media);
    recordings = InMemoryRecordingRepository(store, media);
    addTearDown(media.releaseAll);
  }

  final InMemoryFamilyStore store;
  final FakeMediaStorage media;
  late final InMemoryFamilyRepository family;
  late final InMemoryPersonRepository persons;
  late final InMemoryRecordingRepository recordings;

  Future<String> newFile(String ext) async => okValue(await media.saveBytes([1, 2, 3], extension: ext));

  bool fileExists(String path) => media.inner.files.containsKey(path);
}

FamilySnapshot _snapshotWithPhoto(FamilySnapshot s, String id, String photo) => s.copyWith(
  persons: [for (final p in s.persons) p.id == id ? p.copyWith(photoPath: photo) : p],
);

Person _withPhoto(FamilySnapshot s, String id, String photo) => s.personById(id)!.copyWith(photoPath: photo);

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

Matcher _cleanupIncomplete(List<String> paths) => isA<Err<void>>().having(
  (e) => e.failure,
  'failure',
  isA<Unknown>().having(
    (u) => u.cause,
    'cause',
    isA<MediaCleanupIncomplete>().having((c) => c.failedPaths, 'failedPaths', unorderedEquals(paths)),
  ),
);

Matcher _errUnknownCause(Object cause) => isA<Err<void>>().having(
  (e) => e.failure,
  'failure',
  isA<Unknown>().having((u) => u.cause, 'cause', same(cause)),
);

Matcher _errDisposed() => isA<Err<void>>().having(
  (e) => e.failure,
  'failure',
  isA<Unknown>().having((u) => u.cause, 'cause', _disposedMessage),
);

// ─────────────────────── collection đầu vào có tác dụng phụ ───────────────────────

/// Chạy [action] đúng một lần, ở lần gọi đầu tiên (từ bất kỳ hook nào).
final class _Once {
  _Once(this._action);

  final void Function() _action;
  bool fired = false;

  void call() {
    if (fired) return;
    fired = true;
    _action();
  }
}

/// Set tùy biến: `difference` chạy [onDifference] trước khi trả đúng hiệu hai tập; `iterator` chạy
/// [onIterate]; `toSet()` trả bản [_HookSet] mới (không duyệt qua iterator có hook).
final class _HookSet extends SetBase<String> {
  _HookSet(Iterable<String> items, {required this.onDifference, required this.onIterate})
    : _items = LinkedHashSet<String>.of(items);

  final Set<String> _items;
  final void Function() onDifference;
  final void Function() onIterate;

  @override
  bool add(String value) => _items.add(value);

  @override
  bool contains(Object? element) => _items.contains(element);

  @override
  String? lookup(Object? element) => _items.lookup(element);

  @override
  bool remove(Object? value) => _items.remove(value);

  @override
  Iterator<String> get iterator {
    onIterate();
    return _items.iterator;
  }

  @override
  int get length => _items.length;

  @override
  Set<String> toSet() => _HookSet(_items, onDifference: onDifference, onIterate: onIterate);

  @override
  Set<String> difference(Set<Object?> other) {
    onDifference();
    return _items.difference(other);
  }
}

/// Iterable tùy biến: `iterator` chạy [onIterate]; `toSet()` trả [_HookSet] có `difference` chạy [onDifference].
final class _HookIterable extends IterableBase<String> {
  _HookIterable(this._items, {required this.onDifference, required this.onIterate});

  final List<String> _items;
  final void Function() onDifference;
  final void Function() onIterate;

  @override
  Iterator<String> get iterator {
    onIterate();
    return _items.iterator;
  }

  @override
  Set<String> toSet() => _HookSet(_items, onDifference: onDifference, onIterate: onIterate);
}

/// Lỗi giả lập khi duyệt candidates (kiểm cause được giữ nguyên bằng `same`).
final class _MaterializeError extends Error {}

// ─────────────────────────── danh sách reminder tùy biến ───────────────────────────

/// List chỉ đọc: lần đọc ĐẦU của mỗi chỉ số trả [_first][i], các lần đọc SAU trả [_later][i].
/// Mỗi lần đọc chạy [onRead] (nếu có). Copy đúng một lần ⇒ chỉ thấy [_first].
final class _ReadHookList extends ListBase<StoredReminder> {
  _ReadHookList(this._first, {List<StoredReminder>? later, this.onRead})
    : _later = later ?? _first,
      assert(later == null || later.length == _first.length);

  final List<StoredReminder> _first;
  final List<StoredReminder> _later;
  final void Function(int index)? onRead;
  final Map<int, int> reads = <int, int>{};

  @override
  int get length => _first.length;

  @override
  set length(int newLength) => throw UnsupportedError('chỉ đọc');

  @override
  StoredReminder operator [](int index) {
    final n = reads.update(index, (v) => v + 1, ifAbsent: () => 1);
    onRead?.call(index);
    return n == 1 ? _first[index] : _later[index];
  }

  @override
  void operator []=(int index, StoredReminder value) => throw UnsupportedError('chỉ đọc');
}

StoredReminder _reminder(String id, {int day = 5}) => StoredReminder(
  id: id,
  kind: ReminderKind.holiday,
  solarDate: SolarDate(2027, 1, day),
  offsetDays: 0,
  scheduled: false,
);

final _r0 = _reminder('3f1e2d4c-5b6a-4789-8abc-def012345678', day: 1);
final _rA = _reminder('4a2f3e5d-6c7b-4890-9bcd-ef0123456789', day: 2);
final _rB = _reminder('5b3a4f6e-7d8c-4901-8cde-f01234567890', day: 3);
final _rC = _reminder('6c4b5a7f-8e9d-4a12-9def-012345678901', day: 4);
final _rD = _reminder('7d5c6b80-9fae-4b23-8ef0-123456789012', day: 6);

InMemoryFamilyStore _reminderStore() => InMemoryFamilyStore(initial: sampleFamily(), reminders: [_r0]);

FamilySnapshot _withHometown(FamilySnapshot s, String hometown) => s.copyWith(
  persons: [for (final p in s.persons) p.id == khangId ? p.copyWith(hometown: hometown) : p],
);

void main() {
  final sample = sampleFamily();

  // ════════════════════════════════════ D1-02 ════════════════════════════════════

  group('D1-02 AC#4 candidates tái nhập: ghi Ok tham chiếu p trong lúc cleanup chuẩn bị ⇒ p không bị xóa', () {
    for (final kind in ['Iterable tùy biến (toSet → Set tùy biến)', 'Set<String> tùy biến (override difference/toSet)']) {
      test('D1-02 AC#4 (1) $kind: difference/duyệt gọi store.update thêm tham chiếu p → p còn, snapshot tham chiếu p',
          () async {
        final f = _Fixture();
        final p = await f.newFile('jpg');
        final q = await f.newFile('jpg');
        Result<void>? write;
        final once = _Once(() => write = f.store.update((s) => _snapshotWithPhoto(s, minhId, p)));
        final Iterable<String> candidates = kind.startsWith('Iterable')
            ? _HookIterable([p, q], onDifference: once.call, onIterate: once.call)
            : _HookSet([p, q], onDifference: once.call, onIterate: once.call);

        final result = await f.store.cleanUpUnreferencedMedia(f.media, candidates);

        expect(once.fired, isTrue, reason: 'fixture: lần ghi tham chiếu p phải chạy trong lúc cleanup');
        expect(write, isA<Ok<void>>(), reason: 'ghi xảy ra trước khi đặt chỗ → hợp lệ');
        expect(f.store.snapshot.personById(minhId)!.photoPath, p, reason: 'snapshot cuối tham chiếu p');
        expect(f.media.deleteCalls, isNot(contains(p)),
            reason: 'ghi Ok giữ tham chiếu p ⇒ cleanup không được xóa p (đọc snapshot SAU khi materialize)');
        expect(f.fileExists(p), isTrue, reason: 'bytes của p phải còn');
        expect(f.fileExists(q), isFalse, reason: 'q không ai tham chiếu → vẫn được dọn');
        expect(result, isA<Ok<void>>());
        expect(f.store.pendingMediaDeletions, isEmpty);
      }, timeout: _timeout);
    }

    test('D1-02 AC#4 (2) iterable thêm tham chiếu p TRONG lúc duyệt → p không bị xóa, q bị xóa', () async {
      final f = _Fixture();
      final p = await f.newFile('jpg');
      final q = await f.newFile('jpg');
      Result<void>? write;
      Iterable<String> candidates() sync* {
        yield q;
        write = f.store.update((s) => _snapshotWithPhoto(s, minhId, p));
        yield p;
      }

      final result = await f.store.cleanUpUnreferencedMedia(f.media, candidates());

      expect(write, isA<Ok<void>>());
      expect(f.store.snapshot.personById(minhId)!.photoPath, p);
      expect(f.media.deleteCalls, isNot(contains(p)));
      expect(f.fileExists(p), isTrue);
      expect(f.fileExists(q), isFalse);
      expect(result, isA<Ok<void>>());
      expect(f.store.pendingMediaDeletions, isEmpty);
    }, timeout: _timeout);
  });

  group('D1-02 D1-07 AC#4 lỗi khi materialize candidates → Err(Unknown(cause)), 0 delete, reservation rỗng', () {
    for (final where in ['trước phần tử đầu', 'sau phần tử đầu']) {
      test('D1-07 AC#4 (3) iterable ném $where → Err(Unknown(cause giữ nguyên)), 0 delete', () async {
        final f = _Fixture();
        final p = await f.newFile('jpg');
        final error = _MaterializeError();
        Iterable<String> candidates() sync* {
          if (where.startsWith('sau')) yield p;
          throw error;
        }

        final result = await f.store.cleanUpUnreferencedMedia(f.media, candidates());

        expect(result, _errUnknownCause(error));
        expect(f.media.deleteCalls, isEmpty);
        expect(f.store.pendingMediaDeletions, isEmpty);
        expect(f.fileExists(p), isTrue);
      }, timeout: _timeout);
    }
  });

  group('D1-02 AC#2 AC#4 dispose trong lúc materialize candidates → Err, 0 delete, reservation rỗng', () {
    for (final where in ['trước phần tử đầu', 'sau phần tử đầu']) {
      test('D1-02 AC#4 (4) iterable gọi store.dispose() $where → Err(Unknown(đã đóng)), không xóa gì', () async {
        final f = _Fixture();
        final p = await f.newFile('jpg');
        final q = await f.newFile('jpg');
        Iterable<String> candidates() sync* {
          if (where.startsWith('sau')) yield p;
          unawaited(f.store.dispose());
          yield q;
          if (where.startsWith('trước')) yield p;
        }

        final result = await f.store.cleanUpUnreferencedMedia(f.media, candidates());

        expect(f.media.deleteCalls, isEmpty, reason: 'store đã đóng trước khi đặt chỗ → không gọi delete');
        expect(result, _errDisposed());
        expect(f.store.pendingMediaDeletions, isEmpty);
        expect(f.fileExists(p), isTrue);
        expect(f.fileExists(q), isTrue);
      }, timeout: _timeout);
    }
  });

  test('D1-02 D1-08 AC#4 (5) hai cleanup chồng cùng p, chủ xóa lỗi: lần hai Ok (bỏ qua p), chủ '
      'Err(MediaCleanupIncomplete[p]), delete(p) 1 lần, tệp còn, reservation nhả, ghi p sau đó Ok', () async {
    final f = _Fixture();
    final p = await f.newFile('jpg');
    f.media.failOn.add(p);
    final gate = f.media.gate(p);

    final owner = f.store.cleanUpUnreferencedMedia(f.media, [p]);
    await gate.entered;
    expect(f.store.pendingMediaDeletions, equals({p}));

    final second = await f.store.cleanUpUnreferencedMedia(f.media, [p]);
    expect(second, isA<Ok<void>>(), reason: 'p đang do cleanup khác giữ → bỏ qua, không tính lỗi');
    expect(f.media.deleteCount(p), 1, reason: 'cleanup thứ hai không gọi delete(p)');

    gate.release();
    expect(await owner, _cleanupIncomplete([p]));
    expect(f.media.deleteCount(p), 1);
    expect(f.fileExists(p), isTrue, reason: 'xóa lỗi → tệp còn');
    expect(f.store.pendingMediaDeletions, isEmpty, reason: 'reservation nhả sau lỗi xóa');

    expect(f.store.update((s) => _snapshotWithPhoto(s, minhId, p)), isA<Ok<void>>());
    expect(f.store.snapshot.personById(minhId)!.photoPath, p);
    expect(f.fileExists(p), isTrue, reason: 'tham chiếu mới trỏ tới tệp còn tồn tại');
  }, timeout: _timeout);

  group('D1-02 AC#4 (6) regression: đường ghi/xóa thường qua repository vẫn Ok và dọn đúng', () {
    test('D1-02 AC#4 (6a) Person.delete xóa ảnh + ghi âm; path dùng chung giữ tới khi hết tham chiếu; event đúng',
        () async {
      final f = _Fixture();
      final a = await f.newFile('jpg');
      final b = await f.newFile('m4a');
      final shared = await f.newFile('jpg');
      okValue(await f.persons.save(_withPhoto(f.store.snapshot, khangId, a)));
      okValue(await f.recordings.save(sample.recordings.single.copyWith(filePath: b)));
      okValue(await f.persons.save(_withPhoto(f.store.snapshot, minhId, shared)));
      okValue(await f.persons.save(_withPhoto(f.store.snapshot, lanId, shared)));
      final before = f.store.snapshot;
      final rec = StreamProbe(f.family.watch());

      expect(await f.persons.delete(khangId), isA<Ok<void>>());
      final afterKhang = f.store.snapshot;
      expect(f.fileExists(a), isFalse);
      expect(f.fileExists(b), isFalse);
      expect(f.media.deleteCalls, unorderedEquals([a, b]));

      expect(await f.persons.delete(minhId), isA<Ok<void>>());
      final afterMinh = f.store.snapshot;
      expect(f.fileExists(shared), isTrue, reason: 'Lan còn tham chiếu');
      expect(f.media.deleteCount(shared), 0);

      expect(await f.persons.delete(lanId), isA<Ok<void>>());
      final afterLan = f.store.snapshot;
      expect(f.fileExists(shared), isFalse);
      expect(f.media.deleteCount(shared), 1);
      expect(f.store.pendingMediaDeletions, isEmpty);

      await f.store.dispose();
      await rec.done;
      expect(rec.values, equals([before, afterKhang, afterMinh, afterLan]));
    }, timeout: _timeout);

    test('D1-02 AC#3 AC#4 (6b) FamilyRepository.replaceAll Ok; Recording.delete dọn tệp', () async {
      final f = _Fixture();
      final c = await f.newFile('m4a');
      final next = f.store.snapshot.copyWith(
        recordings: [...f.store.snapshot.recordings, _rec(_rec2Id, tellerId: minhId, subjectId: lanId, filePath: c)],
      );

      expect(await f.family.replaceAll(next), isA<Ok<void>>());
      expect(f.store.snapshot, equals(next));
      expect(await f.recordings.delete(_rec2Id), isA<Ok<void>>());
      expect(okValue(await f.recordings.byId(_rec2Id)), isNull);
      expect(f.fileExists(c), isFalse);
      expect(f.media.deleteCalls, equals([c]));
      expect(f.store.pendingMediaDeletions, isEmpty);
    }, timeout: _timeout);
  });

  // ════════════════════════════════════ D1-06 ════════════════════════════════════

  group('D1-06 AC#3 update: callback dispose() rồi trả null', () {
    test('D1-06 AC#3 (7) callback gọi dispose() rồi trả null → Err(Unknown), snapshot nguyên, không event', () async {
      final store = InMemoryFamilyStore(initial: sampleFamily());
      final before = store.snapshot;
      final rec = StreamProbe(store.watchSnapshot((s) => s));

      final result = store.update((_) {
        unawaited(store.dispose());
        return null;
      });
      await rec.done;

      expect(result, isErrUnknown(), reason: 'store đã đóng trong callback → không được báo Ok');
      expect(store.snapshot, same(before));
      expect(rec.values, equals([sample]), reason: 'chuỗi đầy đủ tới done: chỉ giá trị đầu');
      expect(rec.errors, isEmpty);
    }, timeout: _timeout);

    test('D1-06 AC#3 (7r) callback trả null (không dispose) → Ok, không event (regression)', () async {
      final store = InMemoryFamilyStore(initial: sampleFamily());
      final rec = StreamProbe(store.watchSnapshot((s) => s));

      final result = store.update((_) => null);
      await store.dispose();
      await rec.done;

      expect(result, isA<Ok<void>>());
      expect(rec.values, equals([sample]));
    }, timeout: _timeout);
  });

  group('D1-06 AC#2 ReminderRepository.replaceAll: danh sách caller chạy mã khi đọc', () {
    for (final index in [0, 1]) {
      test('D1-06 AC#2 (8) đọc phần tử [$index] gọi store.dispose() → Err, reminders nguyên, không event trước done',
          () async {
        final store = _reminderStore();
        final repo = InMemoryReminderRepository(store);
        final rec = StreamProbe(store.watchReminders());
        var disposed = false;
        final list = _ReadHookList([_rA, _rB], onRead: (i) {
          if (i == index && !disposed) {
            disposed = true;
            unawaited(store.dispose());
          }
        });

        final result = await repo.replaceAll(list);
        await rec.done;

        expect(disposed, isTrue, reason: 'fixture: getter phần tử phải được đọc');
        expect(store.reminders, equals([_r0]), reason: 'store đã đóng trước commit → không thay reminders');
        expect(result, isErrUnknown());
        expect(rec.values, equals([[_r0]]), reason: 'chuỗi đầy đủ tới done: chỉ giá trị đầu');
        expect(rec.errors, isEmpty);
      }, timeout: _timeout);
    }
  });

  group('D1-06 AC#2 ReminderRepository.replaceAll: commit đúng bản đã kiểm (copy một lần)', () {
    test('D1-06 AC#2 (9a) lần đọc đầu hợp lệ [A,B], lần đọc sau có id trùng [A,A] → commit [A,B]', () async {
      final store = _reminderStore();
      final repo = InMemoryReminderRepository(store);
      final rec = StreamProbe(store.watchReminders());
      final list = _ReadHookList([_rA, _rB], later: [_rA, _rA]);

      final result = await repo.replaceAll(list);
      await store.dispose();
      await rec.done;

      expect(store.reminders, equals([_rA, _rB]), reason: 'không được commit dữ liệu chưa kiểm');
      expect(result, isA<Ok<void>>());
      expect(rec.values, equals([[_r0], [_rA, _rB]]));
      expect(list.reads.values, everyElement(1), reason: 'mỗi phần tử được đọc đúng một lần');
    }, timeout: _timeout);

    test('D1-06 AC#2 (9b) lần đọc đầu [A,B], lần đọc sau nội dung khác [C,D] → commit [A,B]', () async {
      final store = _reminderStore();
      final repo = InMemoryReminderRepository(store);
      final list = _ReadHookList([_rA, _rB], later: [_rC, _rD]);

      final result = await repo.replaceAll(list);

      expect(store.reminders, equals([_rA, _rB]));
      expect(result, isA<Ok<void>>());
      await store.dispose();
    }, timeout: _timeout);

    test('D1-06 AC#2 (9c) lần đọc đầu có id trùng [A,A], lần đọc sau hợp lệ [A,B] → Err, reminders nguyên, '
        'không event', () async {
      final store = _reminderStore();
      final repo = InMemoryReminderRepository(store);
      final rec = StreamProbe(store.watchReminders());
      final list = _ReadHookList([_rA, _rA], later: [_rA, _rB]);

      final result = await repo.replaceAll(list);
      await store.dispose();
      await rec.done;

      expect(result, isErrUnknown());
      expect(store.reminders, equals([_r0]));
      expect(rec.values, equals([[_r0]]));
    }, timeout: _timeout);
  });

  group('D1-06 AC#2 AC#3 (10) cờ callback được hạ; ghi hợp lệ vẫn Ok (regression)', () {
    test('D1-06 AC#2 (10a) callback updateReminders ném → Err; ghi tiếp updateReminders và update đều Ok', () async {
      final store = _reminderStore();
      addTearDown(store.dispose);

      final failed = store.updateReminders((_) => throw StateError('lỗi trong callback'));
      final nextReminders = store.updateReminders((rs) => [...rs, _rA]);
      final nextSnapshot = store.update((s) => _withHometown(s, 'Huế'));

      expect(failed, isErrUnknown());
      expect(nextReminders, isA<Ok<void>>());
      expect(nextSnapshot, isA<Ok<void>>());
      expect(store.reminders, equals([_r0, _rA]));
      expect(store.snapshot, equals(_withHometown(sample, 'Huế')));
    }, timeout: _timeout);

    test('D1-06 AC#2 (10b) ReminderRepository.replaceAll list thường + save/delete → Ok, event đúng thứ tự', () async {
      final store = _reminderStore();
      final repo = InMemoryReminderRepository(store);
      final rec = StreamProbe(store.watchReminders());

      expect(await repo.replaceAll([_rA, _rB]), isA<Ok<void>>());
      expect(await repo.save(_rC), isA<Ok<void>>());
      expect(await repo.delete(_rA.id), isA<Ok<void>>());
      expect(await repo.replaceAll([_rA, _rA]), isErrUnknown(), reason: 'id trùng vẫn bị từ chối');
      await store.dispose();
      await rec.done;

      expect(store.reminders, equals([_rB, _rC]));
      expect(rec.values, equals([[_r0], [_rA, _rB], [_rA, _rB, _rC], [_rB, _rC]]));
    }, timeout: _timeout);
  });

  // ════════════════════════════════════ D1-10 ════════════════════════════════════
  // Hợp đồng vòng sửa 3b: vòng sao chép danh sách của caller nằm TRONG vùng `_inCallback = true` → mọi ghi
  // lồng khi đang sao chép → Err(Unknown(_nestedWriteMessage)), không đổi state; lệnh ngoài commit đúng bản đã
  // sao chép; cờ được hạ cả khi sao chép ném.

  group('D1-10 AC#2 AC#3 ghi lồng trong lúc updateReminders sao chép danh sách của caller', () {
    test('D1-10 AC#2 (11a) getter phần tử gọi store.updateReminders → inner Err(lồng), outer Ok, '
        'reminders == bản outer đã sao chép, không event lồng', () async {
      final store = _reminderStore();
      final repo = InMemoryReminderRepository(store);
      final rec = StreamProbe(store.watchReminders());
      Result<void>? inner;
      final once = _Once(() => inner = store.updateReminders((rs) => [...rs, _rD]));
      final list = _ReadHookList([_rA, _rB], onRead: (_) => once());

      final outer = await repo.replaceAll(list);
      await store.dispose();
      await rec.done;

      expect(once.fired, isTrue, reason: 'fixture: ghi lồng phải chạy trong lúc sao chép');
      expect(inner, _errNested(), reason: 'ghi lồng khi đang sao chép phải bị từ chối');
      expect(outer, isA<Ok<void>>());
      expect(store.reminders, equals([_rA, _rB]));
      expect(rec.values, equals([[_r0], [_rA, _rB]]), reason: 'không được phát trạng thái của lệnh lồng');
      expect(rec.errors, isEmpty);
    }, timeout: _timeout);

    test('D1-10 AC#2 (11b) getter phần tử gọi ReminderRepository.save(x) → inner Err(lồng), x không có trong '
        'state cuối, không event lồng', () async {
      final store = _reminderStore();
      final repo = InMemoryReminderRepository(store);
      final rec = StreamProbe(store.watchReminders());
      Future<Result<void>>? inner;
      final once = _Once(() => inner = repo.save(_rD));
      final list = _ReadHookList([_rA, _rB], onRead: (_) => once());

      final outer = await repo.replaceAll(list);
      expect(once.fired, isTrue, reason: 'fixture: save lồng phải chạy trong lúc sao chép');
      final innerResult = await inner!.timeout(probeWait);
      await store.dispose();
      await rec.done;

      expect(innerResult, _errNested(), reason: 'save lồng khi đang sao chép phải bị từ chối');
      expect(outer, isA<Ok<void>>());
      expect(store.reminders, equals([_rA, _rB]));
      expect(store.reminders.map((r) => r.id), isNot(contains(_rD.id)));
      expect(rec.values, equals([[_r0], [_rA, _rB]]));
      expect(rec.errors, isEmpty);
    }, timeout: _timeout);

    test('D1-10 AC#3 (11c) getter phần tử gọi store.update(snapshot) → inner Err(lồng), snapshot nguyên, '
        'không event snapshot; outer Ok', () async {
      final store = _reminderStore();
      final repo = InMemoryReminderRepository(store);
      final before = store.snapshot;
      final snapRec = StreamProbe(store.watchSnapshot((s) => s));
      Result<void>? inner;
      final once = _Once(() => inner = store.update((s) => _withHometown(s, 'Huế')));
      final list = _ReadHookList([_rA, _rB], onRead: (_) => once());

      final outer = await repo.replaceAll(list);
      await store.dispose();
      await snapRec.done;

      expect(once.fired, isTrue, reason: 'fixture: update lồng phải chạy trong lúc sao chép');
      expect(inner, _errNested(), reason: 'ghi snapshot lồng khi đang sao chép phải bị từ chối');
      expect(store.snapshot, same(before));
      expect(snapRec.values, equals([sample]), reason: 'chuỗi đầy đủ tới done: chỉ giá trị đầu');
      expect(outer, isA<Ok<void>>());
      expect(store.reminders, equals([_rA, _rB]));
    }, timeout: _timeout);

    test('D1-10 AC#2 AC#3 (11d) getter phần tử ném khi sao chép → outer Err(Unknown(cause)), state nguyên; '
        'sau đó ghi hợp lệ Ok (cờ đã hạ)', () async {
      final store = _reminderStore();
      final repo = InMemoryReminderRepository(store);
      final before = store.snapshot;
      final error = _MaterializeError();
      final list = _ReadHookList([_rA, _rB], onRead: (i) {
        if (i == 1) throw error;
      });

      final outer = await repo.replaceAll(list);

      expect(outer, _errUnknownCause(error));
      expect(store.reminders, equals([_r0]));
      expect(store.snapshot, same(before));

      expect(await repo.save(_rC), isA<Ok<void>>(), reason: 'cờ phải được hạ sau khi sao chép ném');
      expect(store.updateReminders((rs) => [...rs, _rD]), isA<Ok<void>>());
      expect(store.update((s) => _withHometown(s, 'Huế')), isA<Ok<void>>());
      expect(store.reminders, equals([_r0, _rC, _rD]));
      expect(store.snapshot, equals(_withHometown(sample, 'Huế')));
      await store.dispose();
    }, timeout: _timeout);
  });
}

Matcher _errNested() => isA<Err<void>>().having(
  (e) => e.failure,
  'failure',
  isA<Unknown>().having((u) => u.cause, 'cause', 'InMemoryFamilyStore: không ghi lồng trong callback'),
);
