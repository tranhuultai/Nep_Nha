// Story 1.3 · CP2-C (RED) · AC#3 AC#4 · PersistentFamilyStore: ghi tuần tự, ghi lồng, rollback không phát,
// thứ tự commit → gán cache → phát, dọn media không giữ khóa, dispose.
//
// Nguồn: TV2-CP2-PREP.md §3 (CP2-C Test: "ghi tuần tự, ghi lồng → Err, ghi khi đang dọn media, lỗi transaction
// không phát, dispose"), PKG-D1-CP2-drift-plan.md §7–§8 (hàng đợi ghi tuần tự, lambda `change` đồng bộ,
// `_inCallback`, commit → gán cache → phát stream; đặt chỗ media trong cùng khóa ghi, không `await` giữa commit và
// đặt chỗ), contract CP1 D1-05/D1-06/D1-10.
//
// API: xem đầu persistent_family_store_persistence_test.dart (PersistentFamilyStore.open, FamilyLocalDataSource,
// FamilyDao) và family_change_set_mapper_test.dart (FamilyChangeSet/RowChanges/diffFamilyState).
// Bổ sung quy tắc (QA chốt) cho store, kiểm bằng data source GIÁM SÁT `_SpyDataSource` bọc FamilyDao thật:
//  - Mỗi commit có thay đổi gọi `dataSource.apply` ĐÚNG MỘT lần với `diffFamilyState(cache, next)` (snapshot và nhắc
//    cùng một ChangeSet); ChangeSet rỗng (kể cả khi `change` trả null hoặc bản bằng giá trị) → KHÔNG gọi apply, nhưng
//    vẫn gán cache và phát như CP1 (FIND-M2-01: replaceAll bản sao bằng giá trị phát một lần).
//  - Không bao giờ có hai `apply` chạy chồng; `change` của commit sau chỉ chạy khi commit trước đã xong (thấy kết quả).
//  - Cache chỉ đổi SAU khi apply xong; phát SAU khi gán cache; apply ném → Err(Unknown(cause giữ nguyên)),
//    không gán, không phát, hàng đợi không kẹt.
//  - Đặt chỗ media được thực hiện trước khi nhả khóa ghi (ghi xếp ngay sau không thể chen vào khe); khóa ghi KHÔNG giữ
//    trong lúc xóa tệp.
//  - dispose: ghi mới → Err; commit đang apply chạy tới hết (Ok, đã phát) rồi mới đóng stream và đóng data source đúng
//    một lần; commit xếp hàng nhưng chưa bắt đầu → Err(Unknown), `change` không chạy.
//
// RED hợp lệ: các URI mới chưa tồn tại → lỗi biên dịch uri_does_not_exist.
import 'dart:async';
import 'dart:math' as math;

import 'package:drift/native.dart' show NativeDatabase;
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/data/datasources/local/family_local_data_source.dart';
import 'package:nepnha/data/models/family_change_set.dart';
import 'package:nepnha/data/models/family_state.dart';
import 'package:nepnha/data/repositories/store_family_repository.dart';
import 'package:nepnha/data/repositories/store_person_repository.dart';
import 'package:nepnha/data/repositories/store_reminder_repository.dart';
import 'package:nepnha/data/stores/persistent_family_store.dart';
import 'package:nepnha/domain/entities/stored_reminder.dart';
import 'package:nepnha/infrastructure/database/family_dao.dart';
import 'package:nepnha/infrastructure/database/family_database.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import '../data_test_helpers.dart';
import '../fake_media_storage.dart';
import '../stream_probe.dart';

final class _Boom extends Error {}

/// Data source giám sát: bọc data source thật, đếm và ghi nhật ký, có thể chặn/ném trước khi áp.
final class _SpyDataSource implements FamilyLocalDataSource {
  _SpyDataSource(this.inner);

  final FamilyLocalDataSource inner;
  int loadCount = 0;
  int applyCount = 0;
  int closeCount = 0;
  int maxRunning = 0;
  int _running = 0;
  bool failLoad = false;
  final List<FamilyChangeSet> applied = <FamilyChangeSet>[];
  final List<String> log = <String>[];

  /// Chạy trong `apply` TRƯỚC khi ghi vào DB; `call` đếm từ 1.
  Future<void> Function(int call)? beforeApply;

  @override
  Future<FamilyState> loadAll() {
    loadCount++;
    if (failLoad) throw StateError('loadAll giả lập lỗi');
    return inner.loadAll();
  }

  @override
  Future<void> apply(FamilyChangeSet changes) async {
    final call = ++applyCount;
    _running++;
    maxRunning = math.max(maxRunning, _running);
    log.add('apply:start:$call');
    try {
      await beforeApply?.call(call);
      await inner.apply(changes);
      applied.add(changes);
      log.add('apply:end:$call');
    } finally {
      _running--;
    }
  }

  @override
  Future<void> close() {
    closeCount++;
    log.add('close');
    return inner.close();
  }
}

/// Cổng chặn một lần `apply`: `entered` khi đã vào, `open()` để cho đi tiếp.
final class _ApplyGate {
  final Completer<void> _entered = Completer<void>();
  final Completer<void> _release = Completer<void>();

  Future<void> get entered => _entered.future.timeout(probeWait);

  Future<void> pass() {
    if (!_entered.isCompleted) _entered.complete();
    return _release.future;
  }

  void open() {
    if (!_release.isCompleted) _release.complete();
  }
}

final class _Harness {
  _Harness(this.spy, this.store) : media = FakeMediaStorage() {
    persons = StorePersonRepository(store, media);
    reminders = StoreReminderRepository(store);
    family = StoreFamilyRepository(store);
  }

  final _SpyDataSource spy;
  final PersistentFamilyStore store;
  final FakeMediaStorage media;
  late final StorePersonRepository persons;
  late final StoreReminderRepository reminders;
  late final StoreFamilyRepository family;

  /// Chặn `apply` số [call]; tự mở cổng trong tearDown (chạy trước dispose để không treo).
  _ApplyGate gateApply(int call) {
    final gate = _ApplyGate();
    spy.beforeApply = (n) => n == call ? gate.pass() : Future<void>.value();
    addTearDown(gate.open);
    return gate;
  }
}

Future<_Harness> _open() async {
  final dao = FamilyDao(FamilyDatabase(NativeDatabase.memory()));
  await dao.apply(FamilyChangeSet.replaceAll(FamilyState(sampleFamily(), const [])));
  final spy = _SpyDataSource(dao);
  final store = okValue(await PersistentFamilyStore.open(spy));
  addTearDown(store.dispose);
  return _Harness(spy, store);
}

FamilySnapshot _setHometown(FamilySnapshot s, String id, String? hometown) => s.copyWith(
  persons: [for (final p in s.persons) p.id == id ? p.copyWith(hometown: hometown) : p],
);

FamilyChange _hometown(String id, String value) =>
    (c) => FamilyState(_setHometown(c.snapshot, id, value), c.reminders);

StoredReminder _holiday(String id, {int day = 6}) => StoredReminder(
  id: id,
  kind: ReminderKind.holiday,
  solarDate: SolarDate(2027, 2, day),
  offsetDays: 0,
  scheduled: false,
);

String _uuid(int i) => '00000000-0000-4000-8000-${i.toString().padLeft(12, '0')}';

Matcher _errCause(Object cause) => isA<Err<void>>().having(
  (e) => e.failure,
  'failure',
  isA<Unknown>().having((u) => u.cause, 'cause', same(cause)),
);

void main() {
  group('AC#3 ghi tuần tự', () {
    test('AC#3 hai commit gọi liên tiếp không await: apply không chồng lấn; change thứ hai chỉ chạy sau khi '
        'commit đầu xong và thấy kết quả của nó; cache chỉ đổi sau apply', () async {
      final h = await _open();
      final gate = h.gateApply(1);
      var bRan = 0;
      String? bSawKhangHometown;

      final a = h.store.commit(_hometown(khangId, 'A'));
      final b = h.store.commit((c) {
        bRan++;
        bSawKhangHometown = c.snapshot.personById(khangId)!.hometown;
        return FamilyState(_setHometown(c.snapshot, minhId, 'B'), c.reminders);
      });
      await gate.entered;
      await pumpEventQueue();

      expect(bRan, 0, reason: 'change của commit sau chưa được chạy khi commit trước còn apply');
      expect(h.spy.applyCount, 1);
      expect(h.spy.maxRunning, 1);
      expect(h.store.snapshot.personById(khangId)!.hometown, isNull,
          reason: 'cache chưa đổi trong lúc apply (commit → gán cache)');

      gate.open();
      expect(await a, isA<Ok<void>>());
      expect(await b, isA<Ok<void>>());

      expect(bSawKhangHometown, 'A');
      expect(h.store.snapshot.personById(khangId)!.hometown, 'A');
      expect(h.store.snapshot.personById(minhId)!.hometown, 'B');
      expect(h.spy.applyCount, 2);
      expect(h.spy.maxRunning, 1);
    });

    test('AC#3 10 lần ghi nhắc đồng thời: thứ tự áp dụng = thứ tự gọi, không mất cập nhật, DB khớp cache',
        () async {
      final h = await _open();

      final results = await Future.wait([
        for (var i = 1; i <= 10; i++) h.reminders.save(_holiday(_uuid(i), day: i)),
      ]);

      expect(results, everyElement(isA<Ok<void>>()));
      expect(h.store.reminders.map((r) => r.id).toList(), equals([for (var i = 1; i <= 10; i++) _uuid(i)]));
      expect(h.spy.maxRunning, 1);
      expect(h.spy.applyCount, 10);
      final fromDb = await h.spy.inner.loadAll();
      expect(fromDb.reminders, equals(h.store.reminders));
      expect(fromDb.snapshot, equals(h.store.snapshot));
    });

    test('AC#3 commit gán cache rồi mới phát: lúc nghe thấy bản mới, apply đã xong và store.snapshot đã là bản đó',
        () async {
      final h = await _open();
      final seen = <bool>[];
      final sub = h.store.watchSnapshot((s) => s).listen((s) {
        seen.add(s == h.store.snapshot);
        h.spy.log.add('emit');
      });
      addTearDown(sub.cancel);
      await pumpEventQueue();
      h.spy.log.clear();
      seen.clear();

      okValue(await h.store.commit(_hometown(khangId, 'Huế')));
      await pumpEventQueue();

      expect(h.spy.log, equals(['apply:start:1', 'apply:end:1', 'emit']));
      expect(seen, equals([true]));
    });

    test('AC#3 snapshot và nhắc đổi trong cùng một commit → đúng MỘT apply mang cả hai; mỗi stream phát một lần',
        () async {
      final h = await _open();
      final snapshots = StreamProbe(h.store.watchSnapshot((s) => s));
      final reminders = StreamProbe(h.store.watchReminders());
      final holiday = _holiday(_uuid(1));

      okValue(
        await h.store.commit(
          (c) => FamilyState(_setHometown(c.snapshot, khangId, 'Huế'), [...c.reminders, holiday]),
        ),
      );
      await h.store.dispose();
      await snapshots.done;
      await reminders.done;

      expect(h.spy.applyCount, 1);
      final cs = h.spy.applied.single;
      expect(cs.persons.updated.map((p) => p.id).toList(), equals([khangId]));
      expect(cs.reminders.inserted, equals([holiday]));
      expect(snapshots.values, hasLength(2));
      expect(reminders.values, hasLength(2));
      expect(reminders.values.last, equals([holiday]));
    });

    test('AC#3 ChangeSet gửi đi là diff theo khóa: đổi quê Khang chỉ có persons.updated = [Khang]', () async {
      final h = await _open();

      okValue(await h.store.commit(_hometown(khangId, 'Huế')));

      final cs = h.spy.applied.single;
      expect(cs.replacement, isNull);
      expect(cs.persons.updated.single.id, khangId);
      expect(cs.persons.deleted, isEmpty);
      expect(cs.persons.inserted, isEmpty);
      expect(cs.household, isNull);
      expect(cs.familyRules, isNull);
      expect(cs.marriages.isEmpty, isTrue);
      expect(cs.deathDates.isEmpty, isTrue);
      expect(cs.dateSources.isEmpty, isTrue);
      expect(cs.recordings.isEmpty, isTrue);
      expect(cs.customRules.isEmpty, isTrue);
      expect(cs.reminders.isEmpty, isTrue);
    });

    test('AC#3 change trả null → Ok, không gọi apply, không phát', () async {
      final h = await _open();
      final probe = StreamProbe(h.store.watchSnapshot((s) => s));

      expect(await h.store.commit((_) => null), isA<Ok<void>>());
      await h.store.dispose();
      await probe.done;

      expect(h.spy.applyCount, 0);
      expect(probe.values, hasLength(1));
    });

    test('AC#3 FIND-M2-01 bản bằng giá trị (diff rỗng): không gọi apply nhưng vẫn phát đúng một lần '
        '(replaceAll nhắc và replaceAll snapshot)', () async {
      final h = await _open();
      final snapshots = StreamProbe(h.store.watchSnapshot((s) => s));
      final reminders = StreamProbe(h.store.watchReminders());

      expect(await h.reminders.replaceAll(const []), isA<Ok<void>>());
      expect(await h.family.replaceAll(h.store.snapshot.copyWith()), isA<Ok<void>>());
      await h.store.dispose();
      await snapshots.done;
      await reminders.done;

      expect(h.spy.applyCount, 0, reason: 'không có gì để ghi thì không mở transaction');
      expect(snapshots.values, hasLength(2));
      expect(reminders.values, hasLength(2));
    });

    test('AC#3 loadAll chỉ gọi một lần lúc open; các commit sau dùng cache, không nạp lại DB', () async {
      final h = await _open();

      okValue(await h.store.commit(_hometown(khangId, 'A')));
      okValue(await h.reminders.save(_holiday(_uuid(1))));
      okValue(await h.persons.delete(phongId));

      expect(h.spy.loadCount, 1);
    });
  });

  group('AC#3 ghi lồng', () {
    test('AC#3 ghi lồng trong change → Err(Unknown), change lồng không chạy, không treo; apply chỉ cho commit ngoài',
        () async {
      final h = await _open();
      var innerRan = 0;
      late Future<Result<void>> inner;

      final outer = await h.store.commit((c) {
        inner = h.store.commit((x) {
          innerRan++;
          return null;
        });
        return FamilyState(_setHometown(c.snapshot, khangId, 'Huế'), c.reminders);
      });

      expect(outer, isA<Ok<void>>());
      expect(await inner.timeout(probeWait), isErrUnknown());
      expect(innerRan, 0);
      expect(h.spy.applyCount, 1);
      expect(h.store.snapshot.personById(khangId)!.hometown, 'Huế');
    });

    test('AC#3 commit gọi KHI commit khác đang apply không phải ghi lồng: xếp hàng và Ok', () async {
      final h = await _open();
      final gate = h.gateApply(1);

      final first = h.store.commit(_hometown(khangId, 'A'));
      await gate.entered;
      final second = h.store.commit(_hometown(minhId, 'B'));
      await pumpEventQueue();
      gate.open();

      expect(await first, isA<Ok<void>>());
      expect(await second, isA<Ok<void>>());
      expect(h.store.snapshot.personById(minhId)!.hometown, 'B');
    });
  });

  group('AC#3 lỗi transaction: không gán cache, không phát, hàng đợi không kẹt', () {
    test('AC#3 apply ném → Err(Unknown(cause giữ nguyên)); cache/DB nguyên; không phát; commit xếp hàng sau vẫn chạy',
        () async {
      final h = await _open();
      final error = _Boom();
      h.spy.beforeApply = (n) async {
        if (n == 1) throw error;
      };
      final before = h.store.snapshot;
      final snapshots = StreamProbe(h.store.watchSnapshot((s) => s));
      final reminders = StreamProbe(h.store.watchReminders());
      String? bSawKhang = 'chưa chạy';

      final a = h.store.commit(
        (c) => FamilyState(_setHometown(c.snapshot, khangId, 'A'), [...c.reminders, _holiday(_uuid(1))]),
      );
      final b = h.store.commit((c) {
        bSawKhang = c.snapshot.personById(khangId)!.hometown;
        return FamilyState(_setHometown(c.snapshot, minhId, 'B'), c.reminders);
      });

      expect(await a, _errCause(error));
      expect(await b, isA<Ok<void>>(), reason: 'lỗi của commit trước không làm kẹt hàng đợi/cờ ghi lồng');
      // Đọc DB TRƯỚC dispose: dispose đóng data source (không mở lại được sau khi đóng).
      final fromDb = await h.spy.inner.loadAll();
      await h.store.dispose();
      await snapshots.done;
      await reminders.done;

      expect(bSawKhang, isNull, reason: 'commit lỗi không để lại dấu vết trong trạng thái cho commit sau');
      expect(h.store.snapshot.personById(khangId)!.hometown, isNull);
      expect(h.store.snapshot.personById(minhId)!.hometown, 'B');
      expect(h.store.reminders, isEmpty);
      expect(snapshots.values, equals([before, h.store.snapshot]), reason: 'chỉ commit thành công mới phát');
      expect(reminders.values, equals([<StoredReminder>[]]), reason: 'nhắc của commit lỗi không phát');
      expect(fromDb.snapshot.personById(khangId)!.hometown, isNull, reason: 'DB còn dữ liệu cũ sau apply ném');
      expect(fromDb.snapshot.personById(minhId)!.hometown, 'B');
      expect(fromDb.reminders, isEmpty);
    });

    test('AC#3 Person.delete mà apply lỗi: Err(Unknown) (không phải MediaCleanupIncomplete), người còn, tệp còn, '
        'không gọi media.delete, đặt chỗ rỗng', () async {
      final h = await _open();
      final path = okValue(await h.media.saveBytes([1, 2], extension: 'jpg'));
      okValue(
        await h.persons.save(h.store.snapshot.personById(minhId)!.copyWith(photoPath: path)),
      );
      h.spy.beforeApply = (n) async => throw _Boom();

      final result = await h.persons.delete(minhId);

      expect(result, isErrUnknown());
      expect((((result as Err<void>).failure) as Unknown).cause, isA<_Boom>());
      expect(h.store.snapshot.personById(minhId)!.photoPath, path);
      expect(h.media.deleteCalls, isEmpty);
      expect(h.media.inner.files.containsKey(path), isTrue);
      expect(h.store.pendingMediaDeletions, isEmpty);
    });
  });

  group('AC#4 dọn media không giữ khóa ghi; đặt chỗ trước khi nhả khóa', () {
    test('AC#4 trong lúc cổng xóa tệp còn chặn, một ghi KHÔNG liên quan vẫn hoàn tất (apply chạy tiếp)', () async {
      final h = await _open();
      final path = okValue(await h.media.saveBytes([1, 2], extension: 'jpg'));
      okValue(await h.persons.save(h.store.snapshot.personById(minhId)!.copyWith(photoPath: path)));
      final gate = h.media.gate(path);
      addTearDown(gate.release);
      final deleting = h.persons.delete(minhId);
      await gate.entered.timeout(probeWait);
      final appliedBefore = h.spy.applyCount;

      final other = await h.store
          .commit(_hometown(khangId, 'Huế'))
          .timeout(probeWait, onTimeout: () => fail('ghi khác bị giữ khóa trong lúc xóa tệp'));

      expect(other, isA<Ok<void>>());
      expect(h.spy.applyCount, appliedBefore + 1);
      expect(h.store.pendingMediaDeletions, equals({path}));
      gate.release();
      expect(await deleting, isA<Ok<void>>());
      expect(h.store.pendingMediaDeletions, isEmpty);
    });

    test('AC#4 không có khe giữa commit xóa và đặt chỗ: ghi xếp NGAY sau Person.delete mà tham chiếu tệp sắp xóa '
        '→ Err; tệp được xóa; người kia không giữ ảnh', () async {
      final h = await _open();
      final path = okValue(await h.media.saveBytes([1, 2], extension: 'jpg'));
      okValue(await h.persons.save(h.store.snapshot.personById(minhId)!.copyWith(photoPath: path)));
      final gate = h.media.gate(path);
      addTearDown(gate.release);

      final deleting = h.persons.delete(minhId);
      final racing = h.persons.save(h.store.snapshot.personById(lanId)!.copyWith(photoPath: path));
      await gate.entered.timeout(probeWait);

      expect(await racing.timeout(probeWait), isErrUnknown());
      gate.release();
      expect(await deleting, isA<Ok<void>>());
      expect(h.media.inner.files.containsKey(path), isFalse);
      expect(h.store.snapshot.personById(lanId)!.photoPath, isNull);
      expect(h.store.pendingMediaDeletions, isEmpty);
    });
  });

  group('AC#2 dispose', () {
    test('AC#2 dispose đóng data source đúng một lần (gọi lặp là no-op); đọc sau đó vẫn trả dữ liệu cuối', () async {
      final h = await _open();
      okValue(await h.store.commit(_hometown(khangId, 'Huế')));
      final last = h.store.snapshot;

      await h.store.dispose();
      await h.store.dispose();

      expect(h.spy.closeCount, 1);
      expect(h.store.snapshot, equals(last));
      expect(h.store.reminders, isEmpty);
      expect(h.store.pendingMediaDeletions, isEmpty);
    });

    test('AC#2 dispose khi một commit đang apply: không đóng data source cho tới khi apply xong; commit đó Ok và '
        'được phát; commit xếp hàng sau → Err và change không chạy', () async {
      final h = await _open();
      final gate = h.gateApply(1);
      final probe = StreamProbe(h.store.watchSnapshot((s) => s));
      var bRan = 0;

      final inflight = h.store.commit(_hometown(khangId, 'A'));
      final queued = h.store.commit((c) {
        bRan++;
        return null;
      });
      await gate.entered;
      final disposing = h.store.dispose();
      await pumpEventQueue();

      expect(h.spy.closeCount, 0, reason: 'không đóng DB khi transaction còn chạy');
      gate.open();

      expect(await inflight, isA<Ok<void>>());
      expect(await queued, isErrUnknown());
      await disposing;
      await probe.done;
      expect(bRan, 0);
      expect(h.spy.applyCount, 1);
      expect(h.spy.closeCount, 1);
      expect(probe.values, hasLength(2), reason: 'bản đã commit được phát trước khi stream đóng');
      expect(probe.values.last.personById(khangId)!.hometown, 'A');
      expect(h.store.snapshot.personById(khangId)!.hometown, 'A');
    });

    test('AC#2 ghi sau dispose → Err(Unknown); không gọi apply thêm; đóng không lặp', () async {
      final h = await _open();
      await h.store.dispose();

      expect(await h.store.commit(_hometown(khangId, 'Huế')), isErrUnknown());
      expect(await h.reminders.save(_holiday(_uuid(1))), isErrUnknown());

      expect(h.spy.applyCount, 0);
      expect(h.spy.closeCount, 1);
    });

    test('AC#2 snapshot/reminders/pendingMediaDeletions không bao giờ ném: trước, sau lỗi apply, sau dispose',
        () async {
      final h = await _open();
      expect(() => h.store.snapshot, returnsNormally);
      h.spy.beforeApply = (n) async => throw _Boom();
      expect(await h.store.commit(_hometown(khangId, 'A')), isErrUnknown());
      expect(() => h.store.snapshot, returnsNormally);
      expect(() => h.store.reminders, returnsNormally);
      expect(() => h.store.pendingMediaDeletions, returnsNormally);

      await h.store.dispose();

      expect(() => h.store.snapshot, returnsNormally);
      expect(h.store.snapshot, equals(sampleFamily()));
    });
  });

  group('AC#5 open lỗi', () {
    test('AC#5 loadAll ném → open trả Err(Unknown), không ném', () async {
      final dao = FamilyDao(FamilyDatabase(NativeDatabase.memory()));
      addTearDown(dao.close);
      await dao.apply(FamilyChangeSet.replaceAll(FamilyState(sampleFamily(), const [])));
      final spy = _SpyDataSource(dao)..failLoad = true;

      final result = await PersistentFamilyStore.open(spy);

      expect(result, isErrUnknown());
      expect(spy.loadCount, 1);
    });
  });
}
