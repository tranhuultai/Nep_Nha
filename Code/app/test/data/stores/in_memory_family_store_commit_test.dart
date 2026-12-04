// Story 1.3 · M2 Data Extraction (RED) · hợp đồng commit/commitThenCleanUpMedia của InMemoryFamilyStore.
//
// Nguồn: CLEAN-ARCHITECTURE-MVVM-PLAN §9.2/§9.3, active-story.json M2 (D3-02, D3-03, AC-M2-01…05),
// reports/PKG-D1-cp1-qa-report.md. Đặc thù in-memory (không áp cho store bất đồng bộ): commit áp dụng
// ĐỒNG BỘ ngay lúc gọi (§9.2), nên test kiểm trạng thái TRƯỚC `await` đầu tiên. Phần dùng chung cho
// mọi store nằm ở test/data/contract/repository_contract.dart.
//
// Đồng bộ bằng StreamProbe (event/done) + DeleteGate (Completer); không dùng Future.delayed/flush().
//
// RED hợp lệ ở baseline f830187: các URI canonical (data/models/family_state, data/stores/*) chưa tồn
// tại → lỗi biên dịch uri_does_not_exist.
import 'dart:async';
import 'dart:collection';

import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/data/models/family_state.dart';
import 'package:nepnha/data/repositories/store_family_repository.dart';
import 'package:nepnha/data/repositories/store_reminder_repository.dart';
import 'package:nepnha/data/stores/family_store.dart';
import 'package:nepnha/data/stores/in_memory_family_store.dart';
import 'package:nepnha/domain/entities/media_cleanup_incomplete.dart';
import 'package:nepnha/domain/entities/stored_reminder.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import '../data_test_helpers.dart';
import '../fake_media_storage.dart';
import '../stream_probe.dart';

const _timeout = Timeout(Duration(seconds: 10));

// Thông điệp CP1 của API cũ (update/updateReminders) — phải giữ nguyên khi store được dời chỗ.
const _disposedMessage = 'InMemoryFamilyStore đã đóng';
const _nestedWriteMessage = 'InMemoryFamilyStore: không ghi lồng trong callback';

final _sample = sampleFamily();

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

FamilySnapshot _withHometown(FamilySnapshot s, String hometown) => s.copyWith(
  persons: [
    for (final p in s.persons)
      p.id == khangId ? p.copyWith(hometown: hometown) : p,
  ],
);

FamilySnapshot _withPhoto(FamilySnapshot s, String id, String photo) =>
    s.copyWith(
      persons: [
        for (final p in s.persons) p.id == id ? p.copyWith(photoPath: photo) : p,
      ],
    );

/// Gỡ ảnh của người [id] (copyWith không xóa được null).
FamilySnapshot _withoutPhoto(FamilySnapshot s, String id) => s.copyWith(
  persons: [
    for (final p in s.persons)
      if (p.id == id)
        Person(
          id: p.id,
          fullName: p.fullName,
          isUnknownName: p.isUnknownName,
          gender: p.gender,
          fatherId: p.fatherId,
          motherId: p.motherId,
          birthOrder: p.birthOrder,
          birthYear: p.birthYear,
          hometown: p.hometown,
          burialPlace: p.burialPlace,
          biography: p.biography,
          isLiving: p.isLiving,
          isSelf: p.isSelf,
          needsInfo: p.needsInfo,
        )
      else
        p,
  ],
);

FamilyChange _snap(FamilySnapshot Function(FamilySnapshot s) edit) =>
    (c) => FamilyState(edit(c.snapshot), c.reminders);

FamilyChange _rems(List<StoredReminder> Function(List<StoredReminder> r) edit) =>
    (c) => FamilyState(c.snapshot, edit(c.reminders));

Recording _rec(String id, {required String teller, required String subject, required String path}) =>
    Recording(
      id: id,
      tellerId: teller,
      subjectId: subject,
      filePath: path,
      consentRecorded: true,
      durationSeconds: 60,
      createdAt: DateTime.utc(2026, 12, 1, 8),
    );

InMemoryFamilyStore _newStore({List<StoredReminder> reminders = const []}) {
  final store = InMemoryFamilyStore(initial: sampleFamily(), reminders: reminders);
  addTearDown(store.dispose);
  return store;
}

FakeMediaStorage _newMedia() {
  final media = FakeMediaStorage();
  addTearDown(media.releaseAll);
  return media;
}

Future<String> _newFile(FakeMediaStorage media, String ext) async =>
    okValue(await media.saveBytes([1, 2, 3], extension: ext));

Matcher _errCause(Object cause) => isA<Err<void>>().having(
  (e) => e.failure,
  'failure',
  isA<Unknown>().having((u) => u.cause, 'cause', same(cause)),
);

Matcher _errMessage(String message) => isA<Err<void>>().having(
  (e) => e.failure,
  'failure',
  isA<Unknown>().having((u) => u.cause, 'cause', message),
);

Matcher _cleanupIncomplete(List<String> paths) => isA<Err<void>>().having(
  (e) => e.failure,
  'failure',
  isA<Unknown>().having(
    (u) => u.cause,
    'cause',
    isA<MediaCleanupIncomplete>().having((c) => c.failedPaths, 'failedPaths', equals(paths)),
  ),
);

final class _Boom extends Error {}

/// Chạy [act]: kỳ vọng `Err(Unknown)`, cache snapshot/nhắc KHÔNG bị gán lại (cùng đối tượng), không phát.
Future<void> _expectNoEffect(
  InMemoryFamilyStore store,
  Future<Result<void>> Function() act,
) async {
  final snapshotBefore = store.snapshot;
  final remindersBefore = store.reminders;
  final snapshots = StreamProbe(store.watchSnapshot((s) => s));
  final reminders = StreamProbe(store.watchReminders());

  final result = await act();

  expect(result, isErrUnknown());
  expect(store.snapshot, same(snapshotBefore), reason: 'cache snapshot không bị gán lại');
  expect(store.reminders, same(remindersBefore), reason: 'cache nhắc không bị gán lại');
  await store.dispose();
  await snapshots.done;
  await reminders.done;
  expect(snapshots.values, equals([snapshotBefore]), reason: 'Err không phát snapshot');
  expect(reminders.values, equals([remindersBefore]), reason: 'Err không phát nhắc');
}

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

/// Iterable đếm số lần bị duyệt (mỗi lần lấy `iterator`); dùng khẳng định "không bị duyệt sau dispose".
final class _CountingIterable extends IterableBase<String> {
  _CountingIterable(this._items);

  final List<String> _items;
  int iterations = 0;

  @override
  Iterator<String> get iterator {
    iterations++;
    return _items.iterator;
  }
}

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

void main() {
  group('FamilyStore là port; InMemoryFamilyStore cài nó', () {
    test('AC-M2-01 InMemoryFamilyStore gán được cho FamilyStore và dùng được qua giao diện đó', () async {
      final store = InMemoryFamilyStore(initial: sampleFamily(), reminders: [_rA]);
      addTearDown(store.dispose);
      final FamilyStore port = store;

      expect(port, isA<InMemoryFamilyStore>());
      expect(port.snapshot, equals(_sample));
      expect(port.reminders, equals([_rA]));
      expect(port.pendingMediaDeletions, isEmpty);
      final probe = StreamProbe(port.watchSnapshot((s) => s.persons.length));
      final reminderProbe = StreamProbe(port.watchReminders());
      expect(await port.commit(_rems((rs) => [...rs, _rB])), isA<Ok<void>>());
      await port.dispose();
      await probe.done;
      await reminderProbe.done;
      expect(probe.values, equals([25]));
      expect(reminderProbe.values, equals([[_rA], [_rA, _rB]]));
    });

    test('AC-M2-01 FamilyState giữ nguyên hai thành phần; FamilyChange là hàm FamilyState → FamilyState?', () {
      final state = FamilyState(_sample, [_rA]);
      FamilyState? noChange(FamilyState c) => null;
      FamilyState? keep(FamilyState c) => c;
      final FamilyChange asNoChange = noChange;
      final FamilyChange asKeep = keep;

      expect(identical(state.snapshot, _sample), isTrue);
      expect(state.reminders, equals([_rA]));
      expect(asNoChange(state), isNull);
      expect(asKeep(state), same(state));
    });

    test('AC-M2-02 ctor mặc định: dữ liệu mẫu, 0 nhắc, nhắc nạp sẵn được sao chép và chỉ đọc', () {
      final empty = InMemoryFamilyStore();
      final seed = <StoredReminder>[_rA];
      final seeded = InMemoryFamilyStore(initial: sampleFamily(), reminders: seed);
      addTearDown(empty.dispose);
      addTearDown(seeded.dispose);
      seed.add(_rB);

      expect(empty.snapshot, equals(_sample));
      expect(empty.reminders, isEmpty);
      expect(seeded.reminders, equals([_rA]));
      expect(() => seeded.reminders.add(_rC), throwsUnsupportedError);
    });
  });

  group('commit áp dụng ĐỒNG BỘ ngay lúc gọi (D3-02; plan §9.2)', () {
    test('D3-02 sau lời gọi commit (chưa await) store.snapshot và store.reminders đã đổi; Future đã hoàn tất Ok',
        () async {
      final store = _newStore();
      final next = _withHometown(_sample, 'Huế');

      final future = store.commit((c) => FamilyState(next, [_rA]));

      expect(store.snapshot, equals(next), reason: 'áp dụng đồng bộ');
      expect(store.reminders, equals([_rA]));
      var completed = false;
      unawaited(future.then((_) => completed = true));
      await Future<void>.microtask(() {});
      expect(completed, isTrue, reason: 'Future trả về đã hoàn tất (Future.value), không chờ lượt sau');
      expect(await future, isA<Ok<void>>());
    }, timeout: _timeout);

    test('D3-02 commit trả null / Err cũng hoàn tất ngay, không treo', () async {
      final store = _newStore();

      expect(await store.commit((_) => null).timeout(probeWait), isA<Ok<void>>());
      expect(
        await store.commit((c) => FamilyState(c.snapshot, [_rA, _rA])).timeout(probeWait),
        isErrUnknown(),
      );
    }, timeout: _timeout);

    test('D3-02 commit liên tiếp không await: áp dụng đúng thứ tự gọi, change sau thấy kết quả change trước',
        () async {
      final store = _newStore();
      FamilyState? seenBySecond;

      final a = store.commit(_snap((s) => s.copyWith(household: s.household.copyWith(name: 'A'))));
      final b = store.commit((c) {
        seenBySecond = c;
        return FamilyState(c.snapshot, [_rA]);
      });

      expect(seenBySecond!.snapshot.household.name, 'A');
      expect(store.snapshot.household.name, 'A');
      expect(store.reminders, equals([_rA]));
      expect(await Future.wait([a, b]), everyElement(isA<Ok<void>>()));
    }, timeout: _timeout);

    test('D3-02 change nhận FamilyState đã commit MỚI NHẤT, kể cả sau API cũ update/updateReminders', () async {
      final store = _newStore();
      store.update((s) => _withHometown(s, 'Huế'));
      store.updateReminders((rs) => [...rs, _rA]);
      FamilyState? seen;

      await store.commit((c) {
        seen = c;
        return null;
      });

      expect(seen!.snapshot, equals(_withHometown(_sample, 'Huế')));
      expect(seen!.reminders, equals([_rA]));
    }, timeout: _timeout);

    test('D3-02 commit rồi update (API cũ) và ngược lại thấy kết quả của nhau; sự kiện theo thứ tự gọi', () async {
      final store = _newStore();
      final probe = StreamProbe(store.watchSnapshot((s) => s.household.name));

      store.commit(_snap((s) => s.copyWith(household: s.household.copyWith(name: 'B1'))));
      store.update((s) => s.copyWith(household: s.household.copyWith(name: '${s.household.name}-B2')));
      store.commit(_snap((s) => s.copyWith(household: s.household.copyWith(name: '${s.household.name}-B3'))));
      await store.dispose();
      await probe.done;

      expect(probe.values, equals([_sample.household.name, 'B1', 'B1-B2', 'B1-B2-B3']));
    }, timeout: _timeout);
  });

  group('commit: không đổi / phát đúng (D3-03)', () {
    test('D3-03 change trả null → Ok, không đổi, không phát', () async {
      final store = _newStore();
      final snapshotBefore = store.snapshot;
      final snapshots = StreamProbe(store.watchSnapshot((s) => s));
      final reminders = StreamProbe(store.watchReminders());

      expect(await store.commit((_) => null), isA<Ok<void>>());
      await store.dispose();
      await snapshots.done;
      await reminders.done;

      expect(store.snapshot, same(snapshotBefore));
      expect(snapshots.values, hasLength(1));
      expect(reminders.values, hasLength(1));
    }, timeout: _timeout);

    test('D3-03 change trả CHÍNH FamilyState hiện tại (cùng snapshot, cùng danh sách nhắc) → Ok, không phát gì',
        () async {
      final store = _newStore(reminders: [_rA]);
      final snapshots = StreamProbe(store.watchSnapshot((s) => s));
      final reminders = StreamProbe(store.watchReminders());

      expect(await store.commit((c) => c), isA<Ok<void>>());
      expect(await store.commit((c) => FamilyState(c.snapshot, c.reminders)), isA<Ok<void>>());
      await store.dispose();
      await snapshots.done;
      await reminders.done;

      expect(snapshots.values, hasLength(1), reason: 'snapshot identical → không phát');
      expect(reminders.values, hasLength(1), reason: 'danh sách nhắc identical → không phát');
    }, timeout: _timeout);

    test('D3-03 chỉ đổi snapshot → phát snapshot, KHÔNG phát nhắc; chỉ đổi nhắc → phát nhắc, KHÔNG phát snapshot',
        () async {
      final store = _newStore();
      final snapshots = StreamProbe(store.watchSnapshot((s) => s));
      final reminders = StreamProbe(store.watchReminders());

      await store.commit(_snap((s) => _withHometown(s, 'Huế')));
      await store.commit(_rems((rs) => [...rs, _rA]));
      await store.dispose();
      await snapshots.done;
      await reminders.done;

      expect(snapshots.values, equals([_sample, _withHometown(_sample, 'Huế')]));
      expect(reminders.values, equals([<StoredReminder>[], [_rA]]));
    }, timeout: _timeout);

    test('D3-03 đổi cả hai → mỗi luồng phát đúng một lần', () async {
      final store = _newStore();
      final snapshots = StreamProbe(store.watchSnapshot((s) => s));
      final reminders = StreamProbe(store.watchReminders());

      await store.commit((c) => FamilyState(_withHometown(c.snapshot, 'Huế'), [_rA, _rB]));
      await store.dispose();
      await snapshots.done;
      await reminders.done;

      expect(snapshots.values, hasLength(2));
      expect(reminders.values, equals([<StoredReminder>[], [_rA, _rB]]));
    }, timeout: _timeout);

    test('D3-03 snapshot MỚI bằng giá trị nhưng KHÔNG identical vẫn phát (đúng như update của CP1)', () async {
      final store = _newStore();
      final probe = StreamProbe(store.watchSnapshot((s) => s));

      await store.commit(_snap((s) => s.copyWith()));
      await store.dispose();
      await probe.done;

      expect(probe.values, hasLength(2));
    }, timeout: _timeout);

    test('D3-03 gán cache TRƯỚC khi phát: người nghe đọc store.snapshot/reminders thấy đúng giá trị vừa phát',
        () async {
      final store = _newStore();
      final cacheAtSnapshotEvent = <FamilySnapshot>[];
      final cacheAtReminderEvent = <List<StoredReminder>>[];
      final sub1 = store.watchSnapshot((s) => s).listen((_) => cacheAtSnapshotEvent.add(store.snapshot));
      final sub2 = store.watchReminders().listen((_) => cacheAtReminderEvent.add(store.reminders));
      addTearDown(sub1.cancel);
      addTearDown(sub2.cancel);

      await store.commit((c) => FamilyState(_withHometown(c.snapshot, 'Huế'), [_rA]));
      await store.dispose();

      expect(cacheAtSnapshotEvent.last, equals(_withHometown(_sample, 'Huế')));
      expect(cacheAtReminderEvent.last, equals([_rA]));
    }, timeout: _timeout);

    test('D3-03 danh sách nhắc từ change được sao chép: sửa danh sách gốc sau commit không đổi store; cache chỉ đọc',
        () async {
      final store = _newStore();
      final mutable = <StoredReminder>[_rA, _rB];

      await store.commit((c) => FamilyState(c.snapshot, mutable));
      mutable
        ..add(_rC)
        ..clear();

      expect(store.reminders, equals([_rA, _rB]));
      expect(() => store.reminders.add(_rC), throwsUnsupportedError);
    }, timeout: _timeout);
  });

  group('commit: kiểm TRƯỚC khi gán; Err không phát, không đổi', () {
    final bad = <String, FamilyState Function(FamilyState c)>{
      'trùng id người': (c) => FamilyState(
        c.snapshot.copyWith(persons: [...c.snapshot.persons, c.snapshot.persons.first]),
        c.reminders,
      ),
      'cha không tồn tại': (c) => FamilyState(
        c.snapshot.copyWith(
          persons: [...c.snapshot.persons, const Person(id: newPersonId, fullName: 'x', fatherId: missingId)],
        ),
        c.reminders,
      ),
      'household lệch nếp nhà': (c) => FamilyState(
        c.snapshot.copyWith(household: c.snapshot.household.copyWith(id: 'nha-khac')),
        c.reminders,
      ),
      'photoPath traversal (D1-01)': (c) => FamilyState(_withPhoto(c.snapshot, khangId, 'media/../x.jpg'), c.reminders),
      'photoPath tuyệt đối (D1-01)': (c) => FamilyState(_withPhoto(c.snapshot, khangId, '/etc/x.jpg'), c.reminders),
      'Recording.filePath sai (D1-01)': (c) => FamilyState(
        c.snapshot.copyWith(recordings: [c.snapshot.recordings.single.copyWith(filePath: r'C:\x.m4a')]),
        c.reminders,
      ),
      'nhắc trùng id': (c) => FamilyState(c.snapshot, [_rA, _rB, _rA]),
      'NGUYÊN TỬ: snapshot hợp lệ + nhắc trùng id': (c) =>
          FamilyState(_withHometown(c.snapshot, 'Huế'), [_rA, _rA]),
      'NGUYÊN TỬ: snapshot không hợp lệ + nhắc hợp lệ mới': (c) => FamilyState(
        c.snapshot.copyWith(persons: [...c.snapshot.persons, c.snapshot.persons.first]),
        [_rA, _rB],
      ),
    };
    bad.forEach((name, build) {
      test('D3-03 $name → Err(Unknown), không bên nào được áp, không phát', () async {
        final store = _newStore(reminders: [_r0]);

        await _expectNoEffect(store, () => store.commit(build));
      }, timeout: _timeout);
    });

    test('D3-03 integrityProblem kiểm path media mới: photoPath hợp lệ lồng thư mục được nhận', () async {
      final store = _newStore();

      expect(
        await store.commit(_snap((s) => _withPhoto(s, khangId, 'media/a/b/c.jpg'))),
        isA<Ok<void>>(),
      );
      expect(store.snapshot.personById(khangId)!.photoPath, 'media/a/b/c.jpg');
    }, timeout: _timeout);

    test('D3-03 snapshot mới tham chiếu path đang đặt chỗ xóa → Err, snapshot và nhắc mới đều không được áp',
        () async {
      final store = _newStore();
      final media = _newMedia();
      final p = await _newFile(media, 'jpg');
      final gate = media.gate(p);
      final cleaning = store.cleanUpUnreferencedMedia(media, [p]);
      await gate.entered;
      expect(store.pendingMediaDeletions, equals({p}));

      await _expectNoEffect(
        store,
        () => store.commit((c) => FamilyState(_withPhoto(c.snapshot, minhId, p), [_rA])),
      );

      gate.release();
      expect(await cleaning, isA<Ok<void>>());
    }, timeout: _timeout);
  });

  group('commit: dispose', () {
    test('D3-03 gọi commit sau dispose → Err(Unknown); cả khi change trả null', () async {
      final store = _newStore();
      await store.dispose();

      expect(await store.commit(_snap((s) => _withHometown(s, 'Huế'))), isErrUnknown());
      expect(await store.commit((_) => null), isErrUnknown());
      expect(store.snapshot, equals(_sample));
    }, timeout: _timeout);

    test('D3-03 change gọi dispose() rồi trả trạng thái hợp lệ → Err, không gán, không phát (kiểm trước khi gán)',
        () async {
      final store = _newStore(reminders: [_r0]);
      final snapshotBefore = store.snapshot;
      final snapshots = StreamProbe(store.watchSnapshot((s) => s));
      final reminders = StreamProbe(store.watchReminders());

      final result = await store.commit((c) {
        unawaited(store.dispose());
        return FamilyState(_withHometown(c.snapshot, 'Huế'), [_rA]);
      });
      await snapshots.done;
      await reminders.done;

      expect(result, isErrUnknown());
      expect(store.snapshot, same(snapshotBefore));
      expect(store.reminders, equals([_r0]));
      expect(snapshots.values, equals([snapshotBefore]));
      expect(reminders.values, equals([[_r0]]));
    }, timeout: _timeout);

    test('D3-03 change gọi dispose() rồi trả null → Err (không báo Ok khi store đã đóng)', () async {
      final store = _newStore();

      final result = await store.commit((_) {
        unawaited(store.dispose());
        return null;
      });

      expect(result, isErrUnknown());
    }, timeout: _timeout);

    test('D3-03 dispose trong lúc sao chép danh sách nhắc của change → Err, nhắc nguyên', () async {
      final store = _newStore(reminders: [_r0]);
      var disposed = false;
      final list = _ReadHookList([_rA, _rB], onRead: (i) {
        if (!disposed) {
          disposed = true;
          unawaited(store.dispose());
        }
      });

      final result = await store.commit((c) => FamilyState(c.snapshot, list));

      expect(disposed, isTrue);
      expect(result, isErrUnknown());
      expect(store.reminders, equals([_r0]));
    }, timeout: _timeout);
  });

  group('commit: ghi lồng và ngoại lệ', () {
    test('D3-03 ghi lồng trong change (commit/commitThenCleanUpMedia/update/updateReminders) → Err và KHÔNG chạy; '
        'lệnh ngoài vẫn Ok; chỉ một lần phát', () async {
      final store = _newStore();
      final media = _newMedia();
      var innerChangeRan = 0;
      final results = <Object>[];
      final snapshots = StreamProbe(store.watchSnapshot((s) => s));

      final outer = await store.commit((c) {
        results.add(store.update((s) {
          innerChangeRan++;
          return s;
        }));
        results.add(store.updateReminders((rs) {
          innerChangeRan++;
          return rs;
        }));
        results.add(store.commit((x) {
          innerChangeRan++;
          return null;
        }));
        results.add(store.commitThenCleanUpMedia((x) {
          innerChangeRan++;
          return null;
        }, media));
        return FamilyState(_withHometown(c.snapshot, 'Huế'), c.reminders);
      });
      final inner = [
        results[0],
        results[1],
        await (results[2] as Future<Result<void>>),
        await (results[3] as Future<Result<void>>),
      ];
      await store.dispose();
      await snapshots.done;

      expect(outer, isA<Ok<void>>());
      expect(inner, everyElement(isErrUnknown()));
      expect(results[0], _errMessage(_nestedWriteMessage), reason: 'update cũ giữ nguyên thông điệp CP1');
      expect(results[1], _errMessage(_nestedWriteMessage), reason: 'updateReminders cũ giữ nguyên thông điệp CP1');
      expect(innerChangeRan, 0, reason: 'change lồng không được chạy');
      expect(store.snapshot, equals(_withHometown(_sample, 'Huế')));
      expect(snapshots.values, hasLength(2));
      expect(media.deleteCalls, isEmpty);
    }, timeout: _timeout);

    test('D3-03 commit lồng trong callback của update và của updateReminders → Err, không chạy', () async {
      final store = _newStore();
      var ran = 0;
      Future<Result<void>>? fromUpdate;
      Future<Result<void>>? fromUpdateReminders;

      final a = store.update((s) {
        fromUpdate = store.commit((_) {
          ran++;
          return null;
        });
        return null;
      });
      final b = store.updateReminders((rs) {
        fromUpdateReminders = store.commit((_) {
          ran++;
          return null;
        });
        return rs;
      });

      expect(a, isA<Ok<void>>());
      expect(b, isA<Ok<void>>());
      expect(await fromUpdate, isErrUnknown());
      expect(await fromUpdateReminders, isErrUnknown());
      expect(ran, 0);
    }, timeout: _timeout);

    test('D3-03 change ném → Err(Unknown(cause giữ nguyên)), không đổi, không phát; cờ được hạ', () async {
      final store = _newStore();
      final error = _Boom();

      await _expectNoEffect(store, () async {
        final result = await store.commit((_) => throw error);
        expect(result, _errCause(error));
        return result;
      });
    }, timeout: _timeout);

    test('D3-03 change ném đối tượng không phải Error (String) → Err(Unknown(String))', () async {
      final store = _newStore();

      expect(await store.commit((_) => throw 'hỏng'), _errMessage('hỏng'));
    }, timeout: _timeout);

    test('D3-03 sau khi change ném, ghi kế tiếp (commit, update, updateReminders) đều Ok', () async {
      final store = _newStore();

      expect(await store.commit((_) => throw _Boom()), isErrUnknown());

      expect(await store.commit(_rems((rs) => [...rs, _rA])), isA<Ok<void>>());
      expect(store.update((s) => _withHometown(s, 'Huế')), isA<Ok<void>>());
      expect(store.updateReminders((rs) => [...rs, _rB]), isA<Ok<void>>());
      expect(store.reminders, equals([_rA, _rB]));
    }, timeout: _timeout);
  });

  group('commit: danh sách nhắc của caller chạy mã khi đọc (D1-06, D1-10)', () {
    test('D1-06 sao chép đúng MỘT lần: lần đọc đầu [A,B], lần sau [A,A] → commit [A,B], mỗi phần tử đọc 1 lần',
        () async {
      final store = _newStore();
      final list = _ReadHookList([_rA, _rB], later: [_rA, _rA]);

      final result = await store.commit((c) => FamilyState(c.snapshot, list));

      expect(result, isA<Ok<void>>());
      expect(store.reminders, equals([_rA, _rB]));
      expect(list.reads.values, everyElement(1));
    }, timeout: _timeout);

    test('D1-06 lần đọc đầu [A,B], lần sau [C,D] → commit [A,B]', () async {
      final store = _newStore();

      await store.commit((c) => FamilyState(c.snapshot, _ReadHookList([_rA, _rB], later: [_rC, _rD])));

      expect(store.reminders, equals([_rA, _rB]));
    }, timeout: _timeout);

    test('D1-06 kiểm id trên bản copy: lần đọc đầu có id trùng [A,A], lần sau [A,B] → Err, nguyên, không phát',
        () async {
      final store = _newStore(reminders: [_r0]);

      await _expectNoEffect(
        store,
        () => store.commit((c) => FamilyState(c.snapshot, _ReadHookList([_rA, _rA], later: [_rA, _rB]))),
      );
    }, timeout: _timeout);

    test('D1-10 ghi lồng (commit/update/updateReminders) khi đang sao chép → Err; lệnh ngoài Ok, nhắc = bản copy, '
        'không phát trạng thái lồng', () async {
      final store = _newStore(reminders: [_r0]);
      final reminders = StreamProbe(store.watchReminders());
      final snapshots = StreamProbe(store.watchSnapshot((s) => s));
      final inner = <Object>[];
      final once = _Once(() {
        inner
          ..add(store.commit(_rems((rs) => [...rs, _rD])))
          ..add(store.updateReminders((rs) => [...rs, _rD]))
          ..add(store.update((s) => _withHometown(s, 'Huế')));
      });

      final outer = await store.commit(
        (c) => FamilyState(c.snapshot, _ReadHookList([_rA, _rB], onRead: (_) => once())),
      );
      final innerCommit = await (inner[0] as Future<Result<void>>);
      await store.dispose();
      await reminders.done;
      await snapshots.done;

      expect(once.fired, isTrue);
      expect(innerCommit, isErrUnknown());
      expect(inner[1], isErrUnknown());
      expect(inner[2], isErrUnknown());
      expect(outer, isA<Ok<void>>());
      expect(store.reminders, equals([_rA, _rB]));
      expect(reminders.values, equals([[_r0], [_rA, _rB]]));
      expect(snapshots.values, hasLength(1), reason: 'update lồng không được áp');
    }, timeout: _timeout);

    test('D1-10 phần tử ném khi sao chép → Err(Unknown(cause)), nguyên; sau đó ghi hợp lệ Ok (cờ đã hạ)', () async {
      final store = _newStore(reminders: [_r0]);
      final error = _Boom();

      final result = await store.commit(
        (c) => FamilyState(c.snapshot, _ReadHookList([_rA, _rB], onRead: (i) {
          if (i == 1) throw error;
        })),
      );

      expect(result, _errCause(error));
      expect(store.reminders, equals([_r0]));
      expect(await store.commit(_rems((rs) => [...rs, _rC])), isA<Ok<void>>());
      expect(store.update((s) => _withHometown(s, 'Huế')), isA<Ok<void>>());
    }, timeout: _timeout);
  });

  group('API cũ của InMemoryFamilyStore giữ nguyên (additive)', () {
    test('AC-M2-02 update: null → Ok không phát; hợp lệ → Ok phát; sau dispose → Err với thông điệp CP1',
        () async {
      final store = _newStore();
      final probe = StreamProbe(store.watchSnapshot((s) => s));

      expect(store.update((_) => null), isA<Ok<void>>());
      expect(store.update((s) => _withHometown(s, 'Huế')), isA<Ok<void>>());
      await store.dispose();
      await probe.done;

      expect(probe.values, hasLength(2));
      expect(store.update((s) => s), _errMessage(_disposedMessage));
    }, timeout: _timeout);

    test('AC-M2-02 updateReminders: id trùng → Err("Trùng id nhắc: …") nguyên; ghi lồng và sau dispose đúng thông điệp CP1',
        () async {
      final store = _newStore(reminders: [_r0]);

      expect(store.updateReminders((rs) => [_rA, _rA]), _errMessage('Trùng id nhắc: ${_rA.id}'));
      expect(store.reminders, equals([_r0]));
      Result<void>? nested;
      expect(
        store.updateReminders((rs) {
          nested = store.updateReminders((x) => x);
          return rs;
        }),
        isA<Ok<void>>(),
      );
      expect(nested, _errMessage(_nestedWriteMessage));
      await store.dispose();
      expect(store.updateReminders((rs) => rs), _errMessage(_disposedMessage));
      expect(store.reminders, equals([_r0]), reason: 'đọc sau dispose trả dữ liệu cuối');
    }, timeout: _timeout);

    test('AC-M2-02 cleanUpUnreferencedMedia và pendingMediaDeletions vẫn có (chữ ký CP1)', () async {
      final store = _newStore();
      final media = _newMedia();
      final orphan = await _newFile(media, 'jpg');

      expect(await store.cleanUpUnreferencedMedia(media, [orphan]), isA<Ok<void>>());
      expect(media.inner.files.containsKey(orphan), isFalse);
      expect(store.pendingMediaDeletions, isEmpty);
      expect(() => store.pendingMediaDeletions.add('x'), throwsUnsupportedError);
    }, timeout: _timeout);

    test('AC-M2-02 dispose lặp là no-op; luồng đóng (done) cho cả snapshot và nhắc; watch sau dispose phát 1 lần rồi done',
        () async {
      final store = _newStore(reminders: [_rA]);
      final snapshots = StreamProbe(store.watchSnapshot((s) => s));
      final reminders = StreamProbe(store.watchReminders());

      await store.dispose();
      await store.dispose();
      await snapshots.done;
      await reminders.done;
      final afterClose = StreamProbe(store.watchReminders());
      await afterClose.done;

      expect(afterClose.values, equals([[_rA]]));
      expect(snapshots.values, hasLength(1));
    }, timeout: _timeout);
  });

  group('commitThenCleanUpMedia (D3-03)', () {
    test('D3-03 đặt chỗ ĐỒNG BỘ ngay sau commit, không có khe await: ngay sau lời gọi path đã đặt chỗ, media.delete '
        'đã được gọi, và update tham chiếu path đó bị từ chối', () async {
      final store = _newStore();
      final media = _newMedia();
      final p = await _newFile(media, 'jpg');
      store.update((s) => _withPhoto(s, minhId, p));
      final gate = media.gate(p);

      final future = store.commitThenCleanUpMedia(_snap((s) => _withoutPhoto(s, minhId)), media);

      expect(store.snapshot.personById(minhId)!.photoPath, isNull, reason: 'commit đã áp dụng đồng bộ');
      expect(store.pendingMediaDeletions, equals({p}));
      expect(media.deleteCalls, equals([p]));
      expect(
        store.update((s) => _withPhoto(s, lanId, p)),
        isErrUnknown(),
        reason: 'chen một ghi đồng bộ ngay sau lời gọi vẫn bị từ chối',
      );

      gate.release();
      expect(await future, isA<Ok<void>>());
      expect(store.pendingMediaDeletions, isEmpty);
      expect(media.inner.files.containsKey(p), isFalse);
    }, timeout: _timeout);

    test('D3-03 xóa đúng mediaPathsOf(trước) − mediaPathsOf(sau) theo thứ tự (ảnh người trước, ghi âm sau); '
        'mỗi path một lần', () async {
      final store = _newStore();
      final media = _newMedia();
      final photo = await _newFile(media, 'jpg');
      final audio = await _newFile(media, 'm4a');
      final kept = await _newFile(media, 'jpg');
      store.update((s) => _withPhoto(_withPhoto(s, binhId, photo), cuongId, kept));
      store.update(
        (s) => s.copyWith(
          recordings: [
            ...s.recordings,
            _rec('2d0b5e80-7f3c-4e4d-9a91-3c4d5e6f7081', teller: anId, subject: binhId, path: audio),
            _rec('3e1c6f91-8a4d-4f5e-8ba2-4d5e6f708192', teller: anId, subject: cuongId, path: photo),
          ],
        ),
      );

      // Gỡ ảnh của Bình, các ghi âm thêm; Cường giữ ảnh `kept`. `photo` cũng là path của một recording → bị xóa
      // chung khi mọi tham chiếu biến mất.
      final result = await store.commitThenCleanUpMedia(
        _snap(
          (s) => _withoutPhoto(s, binhId).copyWith(
            recordings: [s.recordings.first],
          ),
        ),
        media,
      );

      expect(result, isA<Ok<void>>());
      expect(media.deleteCalls, equals([photo, audio]));
      expect(media.inner.files.containsKey(kept), isTrue);
    }, timeout: _timeout);

    test('D3-03 path đang được tham chiếu bởi trạng thái sau (kể cả bởi bản ghi khác) không bị xóa; '
        'tệp mồ côi chưa từng được tham chiếu không bị dọn', () async {
      final store = _newStore();
      final media = _newMedia();
      final shared = await _newFile(media, 'jpg');
      final orphan = await _newFile(media, 'jpg');
      store.update((s) => _withPhoto(_withPhoto(s, binhId, shared), cuongId, shared));

      final result = await store.commitThenCleanUpMedia(_snap((s) => _withoutPhoto(s, binhId)), media);

      expect(result, isA<Ok<void>>());
      expect(media.deleteCalls, isEmpty);
      expect(media.inner.files.containsKey(shared), isTrue);
      expect(media.inner.files.containsKey(orphan), isTrue);
    }, timeout: _timeout);

    test('D3-03 change trả null, hoặc chỉ đổi nhắc → Ok, 0 delete, không đặt chỗ', () async {
      final store = _newStore();
      final media = _newMedia();

      expect(await store.commitThenCleanUpMedia((_) => null, media), isA<Ok<void>>());
      expect(await store.commitThenCleanUpMedia(_rems((rs) => [...rs, _rA]), media), isA<Ok<void>>());

      expect(media.deleteCalls, isEmpty);
      expect(store.reminders, equals([_rA]));
    }, timeout: _timeout);

    test('D3-03 commit Err (integrity) → Err, KHÔNG xóa gì, không đặt chỗ, không đổi, không phát', () async {
      final store = _newStore();
      final media = _newMedia();
      final p = await _newFile(media, 'jpg');
      store.update((s) => _withPhoto(s, minhId, p));

      await _expectNoEffect(
        store,
        () => store.commitThenCleanUpMedia(
          // Bỏ Minh nhưng giữ con/hôn nhân trỏ tới Minh → vi phạm toàn vẹn.
          _snap((s) => s.copyWith(persons: [for (final x in s.persons) if (x.id != minhId) x])),
          media,
        ),
      );
      expect(media.deleteCalls, isEmpty);
      expect(media.inner.files.containsKey(p), isTrue);
      expect(store.pendingMediaDeletions, isEmpty);
    }, timeout: _timeout);

    test('D3-03 sau dispose → Err, 0 delete; dispose trong change → Err, 0 delete', () async {
      final media = _newMedia();
      final a = _newStore();
      await a.dispose();
      final b = _newStore();

      final afterDispose = await a.commitThenCleanUpMedia(_snap((s) => _withHometown(s, 'Huế')), media);
      final inChange = await b.commitThenCleanUpMedia((c) {
        unawaited(b.dispose());
        return FamilyState(_withHometown(c.snapshot, 'Huế'), c.reminders);
      }, media);

      expect(afterDispose, isErrUnknown());
      expect(inChange, isErrUnknown());
      expect(media.deleteCalls, isEmpty);
      expect(b.snapshot, equals(_sample));
    }, timeout: _timeout);

    test('D3-03 change ném → Err(Unknown(cause)), 0 delete', () async {
      final store = _newStore();
      final media = _newMedia();
      final error = _Boom();

      expect(await store.commitThenCleanUpMedia((_) => throw error, media), _errCause(error));
      expect(media.deleteCalls, isEmpty);
      expect(store.pendingMediaDeletions, isEmpty);
    }, timeout: _timeout);

    test('D3-03 path đang do commitThenCleanUpMedia giữ → cleanup khác bỏ qua (Ok); delete(p) đúng 1 lần', () async {
      final store = _newStore();
      final media = _newMedia();
      final p = await _newFile(media, 'jpg');
      store.update((s) => _withPhoto(s, minhId, p));
      final gate = media.gate(p);
      final owner = store.commitThenCleanUpMedia(_snap((s) => _withoutPhoto(s, minhId)), media);
      await gate.entered;

      final second = await store.cleanUpUnreferencedMedia(media, [p]);
      expect(second, isA<Ok<void>>());
      expect(media.deleteCount(p), 1, reason: 'cleanup thứ hai không gọi delete(p)');
      gate.release();

      expect(await owner, isA<Ok<void>>());
      expect(media.deleteCount(p), 1);
      expect(media.inner.files.containsKey(p), isFalse);
    }, timeout: _timeout);

    test('D3-03 lỗi xóa (Err rồi ném) → Err(Unknown(MediaCleanupIncomplete[a, b])) đúng thứ tự; bản ghi KHÔNG rollback; '
        'nhả đặt chỗ; path còn lại vẫn được xóa', () async {
      final store = _newStore();
      final media = _newMedia();
      final a = await _newFile(media, 'jpg');
      final b = await _newFile(media, 'jpg');
      final c = await _newFile(media, 'jpg');
      store.update((s) => _withPhoto(_withPhoto(_withPhoto(s, binhId, a), cuongId, b), dungId, c));
      media.failOn.add(a);
      media.throwOn.add(b);
      final probe = StreamProbe(store.watchSnapshot((s) => s));

      final result = await store.commitThenCleanUpMedia(
        _snap(
          (s) => _withoutPhoto(_withoutPhoto(_withoutPhoto(s, binhId), cuongId), dungId),
        ),
        media,
      );
      await store.dispose();
      await probe.done;

      expect(result, _cleanupIncomplete([a, b]));
      expect(result, isNot(isA<Ok<void>>()));
      expect(store.snapshot.personById(binhId)!.photoPath, isNull, reason: 'không rollback');
      expect(probe.values, hasLength(2), reason: 'giá trị đầu + commit đã phát trước khi dọn');
      expect(media.inner.files.containsKey(c), isFalse, reason: 'không dừng ở lỗi đầu');
      expect(media.deleteCalls, equals([a, b, c]));
      expect(store.pendingMediaDeletions, isEmpty);
    }, timeout: _timeout);

    test('D3-03 dispose khi đang xóa: cleanup chạy tới hết, Ok, tệp đã xóa; ghi mới → Err', () async {
      final store = _newStore();
      final media = _newMedia();
      final p = await _newFile(media, 'jpg');
      store.update((s) => _withPhoto(s, minhId, p));
      final gate = media.gate(p);
      final running = store.commitThenCleanUpMedia(_snap((s) => _withoutPhoto(s, minhId)), media);
      await gate.entered;

      final disposing = store.dispose();
      gate.release();

      expect(await running, isA<Ok<void>>());
      await disposing;
      expect(media.inner.files.containsKey(p), isFalse);
      expect(store.update((s) => s), isErrUnknown());
    }, timeout: _timeout);

    test('D3-03 gọi được qua giao diện FamilyStore (commitThenCleanUpMedia, cleanUpUnreferencedMedia)', () async {
      final FamilyStore port = _newStore();
      final media = _newMedia();
      final orphan = await _newFile(media, 'jpg');

      expect(await port.commitThenCleanUpMedia((_) => null, media), isA<Ok<void>>());
      expect(await port.cleanUpUnreferencedMedia(media, [orphan]), isA<Ok<void>>());
      expect(media.inner.files.containsKey(orphan), isFalse);
    }, timeout: _timeout);
  });

  // ───────────────────────────────────────────────────────────────────────────
  // Fix loop M2 · FIND-M2-01 (đặc thù in-memory): replaceAll(identical) như CP1
  // ───────────────────────────────────────────────────────────────────────────
  // Đối chiếu CP1 gốc (`git show HEAD:Code/app/lib/data/family_repository.dart`):
  //   InMemoryFamilyRepository.replaceAll(s) => _store.update((_) => s)
  // và reminder_repository.dart: replaceAll(rs) => _store.updateReminders((_) => rs).
  // API cũ `update/updateReminders` của store vẫn nguyên văn nên làm "oracle" CP1 trong chính file này.
  group('FIND-M2-01 replaceAll(identical): bảo toàn hành vi CP1 (oracle = update/updateReminders cũ)', () {
    test('FIND-M2-01 oracle CP1: update((_) => s) và updateReminders((_) => rs) với đối tượng hiện hành vẫn PHÁT', () async {
      final store = _newStore(reminders: [_rA]);
      final snapshots = StreamProbe(store.watchSnapshot((s) => s));
      final reminders = StreamProbe(store.watchReminders());
      final s = store.snapshot;
      final rs = store.reminders;

      expect(store.update((_) => s), isA<Ok<void>>());
      expect(store.updateReminders((_) => rs), isA<Ok<void>>());
      await store.dispose();
      await snapshots.done;
      await reminders.done;

      expect(snapshots.values, hasLength(2), reason: 'CP1 phát lại snapshot hiện hành');
      expect(reminders.values, hasLength(2), reason: 'CP1 phát lại danh sách nhắc hiện hành');
    }, timeout: _timeout);

    test('FIND-M2-01 số sự kiện của StoreReminderRepository.replaceAll(store.reminders) == oracle updateReminders',
        () async {
      final oracleStore = _newStore(reminders: [_rA, _rB]);
      final repoStore = _newStore(reminders: [_rA, _rB]);
      final oracle = StreamProbe(oracleStore.watchReminders());
      final repo = StreamProbe(repoStore.watchReminders());

      oracleStore.updateReminders((_) => oracleStore.reminders);
      expect(await StoreReminderRepository(repoStore).replaceAll(repoStore.reminders), isA<Ok<void>>());
      await oracleStore.dispose();
      await repoStore.dispose();
      await oracle.done;
      await repo.done;

      expect(repo.values, equals(oracle.values));
      expect(repo.values, hasLength(2));
    }, timeout: _timeout);

    test('FIND-M2-01 số sự kiện của StoreFamilyRepository.replaceAll(store.snapshot) == oracle update((_) => s)',
        () async {
      final oracleStore = _newStore();
      final repoStore = _newStore();
      final oracle = StreamProbe(oracleStore.watchSnapshot((s) => s));
      final repo = StreamProbe(repoStore.watchSnapshot((s) => s));

      oracleStore.update((_) => oracleStore.snapshot);
      expect(await StoreFamilyRepository(repoStore).replaceAll(repoStore.snapshot), isA<Ok<void>>());
      await oracleStore.dispose();
      await repoStore.dispose();
      await oracle.done;
      await repo.done;

      expect(repo.values, equals(oracle.values));
      expect(repo.values, hasLength(2));
    }, timeout: _timeout);

    test('FIND-M2-01 snapshot khởi tạo VI PHẠM toàn vẹn: replaceAll(chính nó) → Err như CP1, dữ liệu nguyên, không phát',
        () async {
      final base = sampleFamily();
      final bad = base.copyWith(
        persons: [base.persons.first.copyWith(photoPath: 'media/../x.jpg'), ...base.persons.skip(1)],
      );
      final oracleStore = InMemoryFamilyStore(initial: bad);
      final store = InMemoryFamilyStore(initial: bad);
      addTearDown(oracleStore.dispose);
      addTearDown(store.dispose);
      final probe = StreamProbe(store.watchSnapshot((s) => s));

      expect(oracleStore.update((_) => bad), isErrUnknown(), reason: 'oracle CP1: update luôn kiểm toàn vẹn');
      expect(await StoreFamilyRepository(store).replaceAll(store.snapshot), isErrUnknown());
      expect(store.snapshot, same(bad), reason: 'dữ liệu giữ nguyên');
      await store.dispose();
      await probe.done;

      expect(probe.values, hasLength(1), reason: 'Err không phát');
    }, timeout: _timeout);

    test('FIND-M2-01 KHÓA identity: replaceAll(s) với s KHÁC instance hiện hành → snapshot()/stream là CHÍNH s (same)',
        () async {
      final store = _newStore();
      final repo = StoreFamilyRepository(store);
      final next = _withHometown(_sample, 'Huế');
      final probe = StreamProbe(repo.watch());

      expect(await repo.replaceAll(next), isA<Ok<void>>());
      expect(repo.snapshot(), same(next), reason: 'CP1 gán đúng s; không được thay bằng bản sao');
      expect(store.snapshot, same(next));
      await store.dispose();
      await probe.done;

      expect(probe.values, hasLength(2));
      expect(probe.values.last, same(next));
    }, timeout: _timeout);

    test('FIND-M2-01 replaceAll(s) khác instance giữ nguyên danh sách nhắc (cùng instance nhắc, không phát nhắc)',
        () async {
      final store = _newStore(reminders: [_rA]);
      final remindersBefore = store.reminders;
      final reminders = StreamProbe(store.watchReminders());

      expect(
        await StoreFamilyRepository(store).replaceAll(_withHometown(_sample, 'Huế')),
        isA<Ok<void>>(),
      );
      expect(store.reminders, same(remindersBefore));
      await store.dispose();
      await reminders.done;

      expect(reminders.values, equals([[_rA]]));
    }, timeout: _timeout);
  });

  // ───────────────────────────────────────────────────────────────────────────
  // Fix loop M2 · FIND-M2-02: sau dispose, mã của caller KHÔNG được chạy
  // ───────────────────────────────────────────────────────────────────────────
  // Các ca này XANH ngay với mã hiện tại (mã đã đúng: kiểm dispose ở đầu); chúng khóa hành vi để hai
  // đột biến D1-05a (bỏ kiểm đầu _commitNow) và D1-05d (bỏ kiểm đầu cleanUpUnreferencedMedia) bị bắt.
  group('FIND-M2-02 sau dispose: change/candidates của caller không được gọi/duyệt', () {
    test('FIND-M2-02 commit sau dispose → Err và change KHÔNG được gọi (cả khi change trả null)', () async {
      final store = _newStore();
      await store.dispose();
      var calls = 0;

      expect(
        await store.commit((c) {
          calls++;
          return null;
        }),
        isErrUnknown(),
      );
      expect(
        await store.commit((c) {
          calls++;
          return FamilyState(_withHometown(c.snapshot, 'Huế'), [_rA]);
        }),
        isErrUnknown(),
      );

      expect(calls, 0);
      expect(store.snapshot, equals(_sample));
      expect(store.reminders, isEmpty);
    }, timeout: _timeout);

    test('FIND-M2-02 commitThenCleanUpMedia sau dispose → Err, change KHÔNG được gọi, media.delete KHÔNG được gọi',
        () async {
      final store = _newStore();
      final media = _newMedia();
      final p = await _newFile(media, 'jpg');
      store.update((s) => _withPhoto(s, minhId, p));
      await store.dispose();
      var calls = 0;

      final result = await store.commitThenCleanUpMedia((c) {
        calls++;
        return FamilyState(_withoutPhoto(c.snapshot, minhId), c.reminders);
      }, media);

      expect(result, isErrUnknown());
      expect(calls, 0);
      expect(media.deleteCalls, isEmpty);
      expect(media.inner.files.containsKey(p), isTrue);
    }, timeout: _timeout);

    test('FIND-M2-02 API cũ update/updateReminders sau dispose → Err và change KHÔNG được gọi', () async {
      final store = _newStore();
      await store.dispose();
      var calls = 0;

      expect(
        store.update((s) {
          calls++;
          return null;
        }),
        isErrUnknown(),
      );
      expect(
        store.updateReminders((rs) {
          calls++;
          return rs;
        }),
        isErrUnknown(),
      );

      expect(calls, 0);
    }, timeout: _timeout);

    test('FIND-M2-02 cleanUpUnreferencedMedia sau dispose → Err, candidates KHÔNG bị duyệt, media.delete KHÔNG được gọi',
        () async {
      final store = _newStore();
      final media = _newMedia();
      final orphan = await _newFile(media, 'jpg');
      await store.dispose();
      final candidates = _CountingIterable([orphan]);

      final result = await store.cleanUpUnreferencedMedia(media, candidates);

      expect(result, isErrUnknown());
      expect(candidates.iterations, 0, reason: 'không duyệt iterable của caller sau dispose');
      expect(media.deleteCalls, isEmpty);
      expect(media.inner.files.containsKey(orphan), isTrue);
    }, timeout: _timeout);

    test('FIND-M2-02 đối chứng: store còn sống thì candidates được duyệt đúng một lần (bắt đếm sai)', () async {
      final store = _newStore();
      final media = _newMedia();
      final orphan = await _newFile(media, 'jpg');
      final candidates = _CountingIterable([orphan]);

      expect(await store.cleanUpUnreferencedMedia(media, candidates), isA<Ok<void>>());

      expect(candidates.iterations, 1);
      expect(media.inner.files.containsKey(orphan), isFalse);
    }, timeout: _timeout);
  });
}
