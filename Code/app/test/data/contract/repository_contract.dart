// Story 1.3 · M2 Data Extraction (RED) · CONTRACT SUITE dùng chung cho mọi FamilyStore.
//
// Không phải file test (không có main, không hậu tố _test): chỉ được import. Mỗi store gọi
//   runRepositoryContract('<tên>', () async => FamilyStoreFixture(<store mới>));
// CP2 chạy lại đúng suite này trên PersistentFamilyStore (NativeDatabase.memory()) để ép cùng
// semantics (plan §10: "một contract test suite chạy trên cả hai store").
//
// Nguồn hợp đồng: CLEAN-ARCHITECTURE-MVVM-PLAN §9.2/§9.3, active-story.json M2 (AC-M2-05/06),
// reports/PKG-D1-cp1-qa-report.md (D1-01…D1-12). Bảng mã → ca nằm trong ARCH-M2-qa-report.md.
//
// Nguyên tắc:
//  - Chỉ dùng hợp đồng PUBLIC của FamilyStore + 6 Store*Repository (không dùng update/updateReminders
//    của InMemoryFamilyStore) để chạy được trên store bất đồng bộ.
//  - Đồng bộ stream/cleanup bằng StreamProbe (event/done) + DeleteGate (Completer), không dùng
//    Future.delayed/flush() (D1-09/D1-12).
//  - Không khẳng định chuỗi thông điệp lỗi của store cụ thể (chỉ Err(Unknown)); thông điệp CP1 của
//    InMemoryFamilyStore được khóa ở in_memory_family_store_commit_test.dart.
//  - `appliesSynchronously: true` chỉ cho store áp dụng ĐỒNG BỘ ngay lúc gọi (InMemoryFamilyStore;
//    plan §9.2): thêm nhóm khẳng định thời điểm áp dụng. PersistentFamilyStore (CP2) để false.
//
// RED hợp lệ ở baseline f830187: các URI canonical (data/models, data/stores/family_store,
// data/repositories/store_*) chưa tồn tại → lỗi biên dịch uri_does_not_exist.
import 'dart:async';
import 'dart:collection';

import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/data/models/family_state.dart';
import 'package:nepnha/data/repositories/store_death_date_repository.dart';
import 'package:nepnha/data/repositories/store_family_repository.dart';
import 'package:nepnha/data/repositories/store_family_rules_repository.dart';
import 'package:nepnha/data/repositories/store_person_repository.dart';
import 'package:nepnha/data/repositories/store_recording_repository.dart';
import 'package:nepnha/data/repositories/store_reminder_repository.dart';
import 'package:nepnha/data/stores/family_store.dart';
import 'package:nepnha/domain/entities/media_cleanup_incomplete.dart';
import 'package:nepnha/domain/entities/stored_reminder.dart';
import 'package:nepnha/domain/repositories/death_date_repository.dart';
import 'package:nepnha/domain/repositories/family_repository.dart';
import 'package:nepnha/domain/repositories/family_rules_repository.dart';
import 'package:nepnha/domain/repositories/person_repository.dart';
import 'package:nepnha/domain/repositories/recording_repository.dart';
import 'package:nepnha/domain/repositories/reminder_repository.dart';
import 'package:nepnha/domain/services/media_path_rules.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import '../data_test_helpers.dart';
import '../fake_media_storage.dart';
import '../stream_probe.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Fixture
// ─────────────────────────────────────────────────────────────────────────────

/// Một store + media giả điều khiển được + 6 repository dựng từ `Store*Repository`.
final class FamilyStoreFixture {
  FamilyStoreFixture(this.store, [FakeMediaStorage? media])
    : media = media ?? FakeMediaStorage() {
    family = StoreFamilyRepository(store);
    persons = StorePersonRepository(store, this.media);
    deathDates = StoreDeathDateRepository(store);
    recordings = StoreRecordingRepository(store, this.media);
    rules = StoreFamilyRulesRepository(store);
    reminders = StoreReminderRepository(store);
  }

  final FamilyStore store;
  final FakeMediaStorage media;
  late final FamilyRepository family;
  late final PersonRepository persons;
  late final DeathDateRepository deathDates;
  late final RecordingRepository recordings;
  late final FamilyRulesRepository rules;
  late final ReminderRepository reminders;

  /// Tạo một tệp media thật trong kho giả, trả đường dẫn tương đối.
  Future<String> newFile(String extension) async =>
      okValue(await media.saveBytes([1, 2, 3], extension: extension));

  bool fileExists(String path) => media.inner.files.containsKey(path);

  /// Mở mọi cổng xóa rồi đóng store (dùng trong tearDown; dispose lặp là no-op).
  Future<void> close() async {
    media.releaseAll();
    await store.dispose();
  }
}

/// Nhà máy fixture: mỗi lần gọi trả một store MỚI nạp `sampleFamily()` và 0 nhắc.
typedef FixtureFactory = Future<FamilyStoreFixture> Function();

typedef _Open = Future<FamilyStoreFixture> Function();

/// Chạy toàn bộ contract trên store do [create] tạo.
void runRepositoryContract(
  String name,
  FixtureFactory create, {
  bool appliesSynchronously = false,
}) {
  Future<FamilyStoreFixture> open() async {
    final f = await create();
    addTearDown(f.close);
    return f;
  }

  group('Contract[$name]', () {
    _d101MediaPathIntegrity(open);
    _integrity(open);
    _d102SharedAndReservation(open);
    _d103MediaCleanupIncomplete(open);
    _d104ReminderOnPersonDelete(open);
    _d105Dispose(open);
    _d106CommitGuards(open);
    _d106ReminderCopy(open);
    _d107ExceptionToResult(open);
    _d108OverlappingCleanup(open);
    _d109StreamDeterminism(open);
    _d110NestedWriteWhileCopying(open);
    _d111SecondCleanupSemantics(open);
    _d112ImmediateEmission(open);
    _commitSemantics(open);
    _commitThenCleanUpMedia(open);
    _concurrentWrites(open);
    _crud(open);
    _fixLoopReplaceAllIdentical(open);
    _immutability(open);
    if (appliesSynchronously) _synchronousApplication(open);
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// Dữ liệu và matcher dùng chung
// ─────────────────────────────────────────────────────────────────────────────

final _sample = sampleFamily();
final _sampleRec = _sample.recordings.single;

const _recAId = '2d0b5e80-7f3c-4e4d-9a91-3c4d5e6f7081';
const _recBId = '3e1c6f91-8a4d-4f5e-8ba2-4d5e6f708192';
const _marriageNewId = '503e8b13-ac6f-4b70-8dc4-6f7081920314';
const _sourceNewId = '614f9c24-bd70-4c81-9ed5-708192031425';
const _ruleNewId = '725a0d35-ce81-4d92-8fe6-819203142536';

Recording _rec(
  String id, {
  required String teller,
  required String subject,
  required String path,
}) => Recording(
  id: id,
  tellerId: teller,
  subjectId: subject,
  filePath: path,
  consentRecorded: true,
  durationSeconds: 60,
  createdAt: DateTime.utc(2026, 12, 1, 8),
);

StoredReminder _reminder(String id, {int day = 5, String? personId}) =>
    StoredReminder(
      id: id,
      kind: ReminderKind.holiday,
      personId: personId,
      solarDate: SolarDate(2027, 1, day),
      offsetDays: 0,
      scheduled: false,
    );

final _r0 = _reminder('3f1e2d4c-5b6a-4789-8abc-def012345678', day: 1);
final _rA = _reminder('4a2f3e5d-6c7b-4890-9bcd-ef0123456789', day: 2);
final _rB = _reminder('5b3a4f6e-7d8c-4901-8cde-f01234567890', day: 3);
final _rC = _reminder('6c4b5a7f-8e9d-4a12-9def-012345678901', day: 4);
final _rD = _reminder('7d5c6b80-9fae-4b23-8ef0-123456789012', day: 6);

Person _withPhoto(FamilySnapshot s, String id, String photo) =>
    s.personById(id)!.copyWith(photoPath: photo);

FamilySnapshot _snapWithPhoto(FamilySnapshot s, String id, String photo) =>
    s.copyWith(
      persons: [
        for (final p in s.persons) p.id == id ? p.copyWith(photoPath: photo) : p,
      ],
    );

FamilySnapshot _snapWithHometown(FamilySnapshot s, String hometown) =>
    s.copyWith(
      persons: [
        for (final p in s.persons)
          p.id == khangId ? p.copyWith(hometown: hometown) : p,
      ],
    );

/// Thay đổi chỉ chạm snapshot, giữ nguyên danh sách nhắc.
FamilyChange _snap(FamilySnapshot Function(FamilySnapshot s) edit) =>
    (c) => FamilyState(edit(c.snapshot), c.reminders);

/// Thay đổi chỉ chạm danh sách nhắc, giữ nguyên snapshot.
FamilyChange _rems(List<StoredReminder> Function(List<StoredReminder> r) edit) =>
    (c) => FamilyState(c.snapshot, edit(c.reminders));

Matcher _errCause(Object cause) => isA<Err<void>>().having(
  (e) => e.failure,
  'failure',
  isA<Unknown>().having((u) => u.cause, 'cause', same(cause)),
);

Matcher _cleanupIncomplete(List<String> paths) => isA<Err<void>>().having(
  (e) => e.failure,
  'failure',
  isA<Unknown>().having(
    (u) => u.cause,
    'cause',
    isA<MediaCleanupIncomplete>().having(
      (c) => c.failedPaths,
      'failedPaths',
      equals(paths),
    ),
  ),
);

/// Lỗi giả lập (so sánh bằng `same` để chứng minh cause được giữ nguyên).
final class _Boom extends Error {}

/// Chạy [act]; kỳ vọng `Err(Unknown)`, dữ liệu và nhắc không đổi, KHÔNG phát gì.
Future<void> _expectRejected(
  FamilyStoreFixture f,
  Future<Result<void>> Function() act,
) async {
  final before = f.store.snapshot;
  final beforeReminders = f.store.reminders;
  final snapshots = StreamProbe(f.store.watchSnapshot((s) => s));
  final reminders = StreamProbe(f.store.watchReminders());

  final result = await act();

  expect(result, isErrUnknown());
  expect(f.store.snapshot, equals(before), reason: 'Err giữ nguyên snapshot');
  expect(f.store.reminders, equals(beforeReminders));
  await f.store.dispose();
  await snapshots.done;
  await reminders.done;
  expect(snapshots.values, equals([before]), reason: 'Err không phát snapshot');
  expect(reminders.values, equals([beforeReminders]));
}

/// Chạy [act] rồi đóng store: trả đầy đủ các snapshot đã phát (gồm giá trị đầu).
Future<List<FamilySnapshot>> _snapshotsAround(
  FamilyStoreFixture f,
  Future<void> Function() act,
) async {
  final probe = StreamProbe(f.store.watchSnapshot((s) => s));
  await act();
  await f.store.dispose();
  await probe.done;
  return probe.values;
}

/// List chỉ đọc: lần đọc ĐẦU của mỗi chỉ số trả `_first[i]`, các lần SAU trả `_later[i]`;
/// mỗi lần đọc chạy [onRead]. Sao chép đúng một lần ⇒ chỉ thấy `_first`.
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
  void operator []=(int index, StoredReminder value) =>
      throw UnsupportedError('chỉ đọc');
}

/// Chạy [action] đúng một lần ở lần gọi đầu.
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

/// Person.delete(Minh) đang chờ cổng xóa ảnh; ảnh [path] của Minh đã đặt chỗ.
Future<({String path, DeleteGate gate, Future<Result<void>> deleting})>
_startBlockedPersonDelete(FamilyStoreFixture f) async {
  final path = await f.newFile('jpg');
  okValue(await f.persons.save(_withPhoto(f.store.snapshot, minhId, path)));
  final gate = f.media.gate(path);
  final deleting = f.persons.delete(minhId);
  await gate.entered;
  return (path: path, gate: gate, deleting: deleting);
}

// ─────────────────────────────────────────────────────────────────────────────
// D1-01 · integrity kiểm đường dẫn media (cả Person.photoPath và Recording.filePath)
// ─────────────────────────────────────────────────────────────────────────────

const _badPaths = <String>[
  '../x.jpg',
  'media/../x.jpg',
  '/abs/x.jpg',
  r'C:\x.jpg',
  r'media\x.jpg',
  'media//x.jpg',
  'media/a:b.jpg',
  'x.jpg',
];

void _d101MediaPathIntegrity(_Open open) {
  group('D1-01 integrity kiểm path media', () {
    for (final bad in _badPaths) {
      test('D1-01 AC#4 Person.save photoPath="$bad" → Err(Unknown), không đổi, không phát',
          () async {
        final f = await open();
        await _expectRejected(
          f,
          () => f.persons.save(_withPhoto(f.store.snapshot, khangId, bad)),
        );
      });

      test('D1-01 AC#4 Recording.save filePath="$bad" → Err(Unknown), không đổi, không phát',
          () async {
        final f = await open();
        await _expectRejected(
          f,
          () => f.recordings.save(_sampleRec.copyWith(filePath: bad)),
        );
      });

      test('D1-01 AC#3 replaceAll photoPath="$bad" → Err(Unknown), không đổi, không phát',
          () async {
        final f = await open();
        await _expectRejected(
          f,
          () => f.family.replaceAll(_snapWithPhoto(_sample, khangId, bad)),
        );
      });

      test('D1-01 AC#3 replaceAll Recording.filePath="$bad" → Err(Unknown), không đổi, không phát',
          () async {
        final f = await open();
        await _expectRejected(
          f,
          () => f.family.replaceAll(
            _sample.copyWith(recordings: [_sampleRec.copyWith(filePath: bad)]),
          ),
        );
      });

      test('D1-01 AC#4 store.commit photoPath="$bad" → Err(Unknown), không đổi, không phát',
          () async {
        final f = await open();
        await _expectRejected(
          f,
          () => f.store.commit(_snap((s) => _snapWithPhoto(s, khangId, bad))),
        );
      });
    }

    test('D1-01 AC#4 path hợp lệ lồng thư mục và photoPath null vẫn được nhận (hồi quy)',
        () async {
      final f = await open();

      expect(await f.persons.save(_withPhoto(f.store.snapshot, khangId, 'media/a/b/c.jpg')),
          isA<Ok<void>>());
      expect(
        await f.recordings.save(_sampleRec.copyWith(filePath: 'media/a/b/c.m4a')),
        isA<Ok<void>>(),
      );
      expect(
        await f.family.replaceAll(
          _snapWithPhoto(f.store.snapshot, khangId, 'media/x/y.jpg'),
        ),
        isA<Ok<void>>(),
      );
      expect(
        await f.persons.save(f.store.snapshot.personById(hoaId)!),
        isA<Ok<void>>(),
        reason: 'photoPath null hợp lệ',
      );
      expect(isValidMediaPath('media/x/y.jpg'), isTrue);
    });
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// Toàn vẹn dữ liệu (§9.3: integrityProblem trước mọi commit; Err không phát, không đổi)
// ─────────────────────────────────────────────────────────────────────────────

void _integrity(_Open open) {
  group('Toàn vẹn: trùng khóa, tham chiếu thiếu, lệch household', () {
    final duplicates = <String, FamilySnapshot Function()>{
      'person': () =>
          _sample.copyWith(persons: [..._sample.persons, _sample.persons.first]),
      'marriage': () => _sample.copyWith(
        marriages: [..._sample.marriages, _sample.marriages.first],
      ),
      'death_date': () => _sample.copyWith(
        deathDates: [..._sample.deathDates, _sample.deathDates.first],
      ),
      'date_source': () => _sample.copyWith(
        dateSources: [..._sample.dateSources, _sample.dateSources.first],
      ),
      'recording': () => _sample.copyWith(
        recordings: [..._sample.recordings, _sample.recordings.first],
      ),
      'custom_rule': () => _sample.copyWith(
        customRules: [..._sample.customRules, _sample.customRules.first],
      ),
    };
    duplicates.forEach((table, build) {
      test('AC#3 replaceAll trùng id trong $table → Err(Unknown), không đổi, không phát',
          () async {
        final f = await open();
        await _expectRejected(f, () => f.family.replaceAll(build()));
      });
    });

    test('AC#2 Person.save cha không tồn tại → Err', () async {
      final f = await open();
      await _expectRejected(
        f,
        () => f.persons.save(
          const Person(id: newPersonId, fullName: 'Con mồ côi', fatherId: missingId),
        ),
      );
    });

    test('AC#2 Person.save mẹ không tồn tại → Err', () async {
      final f = await open();
      await _expectRejected(
        f,
        () => f.persons.save(
          const Person(id: newPersonId, fullName: 'Con mồ côi', motherId: missingId),
        ),
      );
    });

    test('AC#2 saveMarriage với một bên không tồn tại → Err', () async {
      final f = await open();
      await _expectRejected(
        f,
        () => f.persons.saveMarriage(
          const Marriage(
            id: _marriageNewId,
            personAId: minhId,
            personBId: missingId,
            orderIndex: 2,
          ),
        ),
      );
      final g = await open();
      await _expectRejected(
        g,
        () => g.persons.saveMarriage(
          const Marriage(
            id: _marriageNewId,
            personAId: missingId,
            personBId: minhId,
            orderIndex: 2,
          ),
        ),
      );
    });

    test('AC#2 DeathDate.save / saveSource cho người không tồn tại → Err', () async {
      final f = await open();
      await _expectRejected(
        f,
        () => f.deathDates.save(const DeathDate(personId: missingId)),
      );
      final g = await open();
      await _expectRejected(
        g,
        () => g.deathDates.saveSource(
          const DateSource(
            id: _sourceNewId,
            personId: missingId,
            kind: DateSourceKind.oral,
          ),
        ),
      );
    });

    test('AC#2 Recording.save người kể hoặc người được kể không tồn tại → Err', () async {
      final f = await open();
      await _expectRejected(
        f,
        () => f.recordings.save(
          _rec(_recAId, teller: missingId, subject: minhId, path: 'media/a.m4a'),
        ),
      );
      final g = await open();
      await _expectRejected(
        g,
        () => g.recordings.save(
          _rec(_recAId, teller: minhId, subject: missingId, path: 'media/a.m4a'),
        ),
      );
    });

    test('AC#2 household/nếp nhà/quy ước lệch householdId → Err', () async {
      final f = await open();
      await _expectRejected(
        f,
        () => f.rules.saveHousehold(_sample.household.copyWith(id: 'nha-khac')),
      );
      final g = await open();
      await _expectRejected(
        g,
        () => g.rules.saveRules(_sample.familyRules.copyWith(householdId: 'nha-khac')),
      );
      final h = await open();
      await _expectRejected(
        h,
        () => h.rules.saveCustomRule(
          const CustomRule(
            id: _ruleNewId,
            householdId: 'nha-khac',
            title: 't',
            body: 'b',
          ),
        ),
      );
    });
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// D1-02 · chỉ xóa tệp không còn tham chiếu; đặt chỗ; chung path; không treo
// ─────────────────────────────────────────────────────────────────────────────

void _d102SharedAndReservation(_Open open) {
  group('D1-02 tham chiếu dùng chung và đặt chỗ xóa media', () {
    test('D1-02 AC#4 hai người chung photoPath: xóa một người tệp còn, xóa người cuối tệp bị xóa',
        () async {
      final f = await open();
      final p = await f.newFile('jpg');
      okValue(await f.persons.save(_withPhoto(f.store.snapshot, minhId, p)));
      okValue(await f.persons.save(_withPhoto(f.store.snapshot, lanId, p)));

      expect(await f.persons.delete(minhId), isA<Ok<void>>());
      expect(f.fileExists(p), isTrue);
      expect(f.media.deleteCount(p), 0);
      expect(await f.persons.delete(lanId), isA<Ok<void>>());

      expect(f.fileExists(p), isFalse);
      expect(f.media.deleteCount(p), 1);
      expect(f.store.pendingMediaDeletions, isEmpty);
    });

    test('D1-02 AC#4 chéo Person↔Recording: xóa người, recording cùng path còn giữ tệp; '
        'xóa recording thì tệp bị xóa', () async {
      final f = await open();
      final p = await f.newFile('jpg');
      okValue(await f.persons.save(_withPhoto(f.store.snapshot, minhId, p)));
      okValue(
        await f.recordings.save(_rec(_recAId, teller: anId, subject: binhId, path: p)),
      );

      expect(await f.persons.delete(minhId), isA<Ok<void>>());
      expect(f.fileExists(p), isTrue, reason: 'recording vẫn tham chiếu');
      expect(f.media.deleteCount(p), 0);
      expect(await f.recordings.delete(_recAId), isA<Ok<void>>());

      expect(f.fileExists(p), isFalse);
      expect(f.media.deleteCount(p), 1);
    });

    test('D1-02 AC#4 chéo Recording↔Person: xóa recording, ảnh người cùng path còn; '
        'xóa người thì tệp bị xóa', () async {
      final f = await open();
      final p = await f.newFile('jpg');
      okValue(await f.persons.save(_withPhoto(f.store.snapshot, minhId, p)));
      okValue(
        await f.recordings.save(_rec(_recAId, teller: anId, subject: binhId, path: p)),
      );

      expect(await f.recordings.delete(_recAId), isA<Ok<void>>());
      expect(f.fileExists(p), isTrue, reason: 'ảnh của Minh vẫn tham chiếu');
      expect(await f.persons.delete(minhId), isA<Ok<void>>());

      expect(f.fileExists(p), isFalse);
      expect(f.media.deleteCount(p), 1);
    });

    test('D1-02 AC#4 cascade: ảnh và recording bị xóa theo cùng một path → delete gọi đúng 1 lần',
        () async {
      final f = await open();
      final p = await f.newFile('jpg');
      okValue(await f.persons.save(_withPhoto(f.store.snapshot, minhId, p)));
      okValue(
        await f.recordings.save(_rec(_recAId, teller: minhId, subject: lanId, path: p)),
      );

      expect(await f.persons.delete(minhId), isA<Ok<void>>());

      expect(f.media.deleteCalls, equals([p]));
      expect(f.fileExists(p), isFalse);
    });

    test('D1-02 AC#4 cascade giữ path còn dùng bởi recording khác không bị xóa theo', () async {
      final f = await open();
      final p = await f.newFile('m4a');
      okValue(
        await f.recordings.save(_rec(_recAId, teller: minhId, subject: lanId, path: p)),
      );
      okValue(
        await f.recordings.save(_rec(_recBId, teller: anId, subject: binhId, path: p)),
      );

      expect(await f.persons.delete(minhId), isA<Ok<void>>());

      expect(f.fileExists(p), isTrue, reason: 'recording của An còn tham chiếu');
      expect(f.media.deleteCalls, isEmpty);
    });

    group('ghi tham chiếu path đang đặt chỗ xóa → Err, dữ liệu nguyên', () {
      final writers =
          <String, Future<Result<void>> Function(FamilyStoreFixture f, String p)>{
            'Person.save': (f, p) =>
                f.persons.save(_withPhoto(f.store.snapshot, lanId, p)),
            'Recording.save (bản mới)': (f, p) => f.recordings.save(
              _rec(_recBId, teller: lanId, subject: anId, path: p),
            ),
            'FamilyRepository.replaceAll': (f, p) =>
                f.family.replaceAll(_snapWithPhoto(f.store.snapshot, lanId, p)),
            'store.commit': (f, p) =>
                f.store.commit(_snap((s) => _snapWithPhoto(s, lanId, p))),
          };
      writers.forEach((name, write) {
        test('D1-02 AC#4 $name tham chiếu path đang xóa → Err; sau khi xóa xong ghi path khác → Ok',
            () async {
          final f = await open();
          final blocked = await _startBlockedPersonDelete(f);
          final before = f.store.snapshot;
          expect(f.store.pendingMediaDeletions, equals({blocked.path}));

          expect(await write(f, blocked.path), isErrUnknown());
          expect(f.store.snapshot, equals(before), reason: 'Err giữ nguyên snapshot');

          blocked.gate.release();
          expect(await blocked.deleting, isA<Ok<void>>());
          expect(f.store.pendingMediaDeletions, isEmpty);
          expect(f.fileExists(blocked.path), isFalse);
        });
      });
    });

    test('D1-02 AC#4 đặt chỗ MỌI path cần xóa cùng lúc (ảnh + ghi âm), cổng chặn ở path đầu',
        () async {
      final f = await open();
      final a = await f.newFile('jpg');
      final b = await f.newFile('m4a');
      okValue(await f.persons.save(_withPhoto(f.store.snapshot, minhId, a)));
      okValue(
        await f.recordings.save(_rec(_recAId, teller: minhId, subject: lanId, path: b)),
      );
      final gate = f.media.gate(a);
      final deleting = f.persons.delete(minhId);
      await gate.entered;

      expect(f.store.pendingMediaDeletions, equals({a, b}));
      expect(
        await f.persons.save(_withPhoto(f.store.snapshot, lanId, b)),
        isErrUnknown(),
        reason: 'path xếp sau cũng đã đặt chỗ',
      );

      gate.release();
      expect(await deleting, isA<Ok<void>>());
      expect(f.fileExists(a), isFalse);
      expect(f.fileExists(b), isFalse);
      expect(f.media.deleteCalls, equals([a, b]));
    });

    test('D1-02 AC#4 trong lúc dọn, ghi path KHÔNG xung đột → Ok, được commit và phát', () async {
      final f = await open();
      final blocked = await _startBlockedPersonDelete(f);
      final other = await f.newFile('jpg');
      final probe = StreamProbe(f.family.watch());

      final result = await f.persons.save(_withPhoto(f.store.snapshot, lanId, other));
      blocked.gate.release();
      await blocked.deleting;
      await f.store.dispose();
      await probe.done;

      expect(result, isA<Ok<void>>());
      expect(f.store.snapshot.personById(lanId)!.photoPath, other);
      expect(probe.values.any((s) => s.personById(lanId)?.photoPath == other), isTrue);
      expect(f.fileExists(other), isTrue);
    });

    test('D1-02 AC#4 candidates ghi lại store lúc duyệt: tham chiếu Ok giữ p thì cleanup không xóa p',
        () async {
      final f = await open();
      final p = await f.newFile('jpg');
      final q = await f.newFile('jpg');
      Future<Result<void>>? write;
      Iterable<String> candidates() sync* {
        yield q;
        write = f.store.commit(_snap((s) => _snapWithPhoto(s, minhId, p)));
        yield p;
      }

      final result = await f.store.cleanUpUnreferencedMedia(f.media, candidates());
      final writeResult = await write!;

      final referencesP = f.store.snapshot.personById(minhId)!.photoPath == p;
      expect(
        !referencesP || f.fileExists(p),
        isTrue,
        reason: 'không để snapshot tham chiếu tệp đã bị xóa',
      );
      if (writeResult is Ok<void>) expect(referencesP, isTrue);
      expect(result, isA<Ok<void>>());
      expect(f.fileExists(q), isFalse, reason: 'q không ai tham chiếu → vẫn được dọn');
      expect(f.store.pendingMediaDeletions, isEmpty);
    });

    test('D1-02 AC#4 không deadlock: delete + save + replaceAll + Recording.delete đan xen đều hoàn tất',
        () async {
      final f = await open();
      final recFile = await f.newFile('m4a');
      okValue(
        await f.recordings.save(_rec(_recAId, teller: anId, subject: binhId, path: recFile)),
      );
      final blocked = await _startBlockedPersonDelete(f);
      final other = await f.newFile('jpg');

      // replaceAll đọc snapshot LÚC GỌI. Store bất đồng bộ (persistent) mới áp save/delete ở
      // lượt sau, nên snapshot "hiện tại" còn recA; ghi lại recA khi tệp của nó đang được đặt chỗ
      // xóa là Err ĐÚNG ngữ nghĩa. Vì vậy dựng ngay từ đầu trạng thái đích SAU cả hai thao tác
      // xếp hàng trước (lan có ảnh `other`, không còn recA) rồi đổi quê: kết quả đúng với mọi
      // thứ tự áp dụng (đồng bộ hay xếp hàng), assertion không bị làm yếu.
      final before = f.store.snapshot;
      final target = _snapWithHometown(_snapWithPhoto(before, lanId, other), 'Huế').copyWith(
        recordings: [
          for (final r in before.recordings)
            if (r.id != _recAId) r,
        ],
      );
      final pending = Future.wait<Result<void>>([
        f.persons.save(_withPhoto(before, lanId, other)),
        f.recordings.delete(_recAId),
        f.family.replaceAll(target),
      ]);
      blocked.gate.release();
      final results = await pending.timeout(const Duration(seconds: 5));
      final deleted = await blocked.deleting;

      expect(deleted, isA<Ok<void>>());
      expect(results.whereType<Err<void>>(), isEmpty);
      expect(f.store.pendingMediaDeletions, isEmpty);
      expect(f.fileExists(recFile), isFalse);
    });

    test('D1-02 D1-05 AC#2 AC#4 dispose khi dọn đang chờ: delete vẫn Ok, tệp đã xóa, watcher done, ghi mới → Err',
        () async {
      final f = await open();
      final blocked = await _startBlockedPersonDelete(f);
      final probe = StreamProbe(f.family.watch());
      await probe.untilCount(1);

      final disposing = f.store.dispose();
      blocked.gate.release();
      final result = await blocked.deleting;
      await disposing;
      await probe.done;

      expect(result, isA<Ok<void>>(), reason: 'cleanup đã bắt đầu chạy tới hết');
      expect(f.fileExists(blocked.path), isFalse);
      expect(
        await f.persons.save(_withPhoto(f.store.snapshot, lanId, 'media/x.jpg')),
        isErrUnknown(),
      );
      expect(probe.errors, isEmpty);
    });
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// D1-03 · MediaCleanupIncomplete: bản ghi xóa trước, tệp sau, không rollback, không Ok
// ─────────────────────────────────────────────────────────────────────────────

void _d103MediaCleanupIncomplete(_Open open) {
  group('D1-03 MediaCleanupIncomplete (partial failure, không rollback)', () {
    test('D1-03 AC#4 Person.delete: MediaStorage.delete trả Err → Err(Unknown(MediaCleanupIncomplete[ảnh])), '
        'người đã xóa và đã phát, tệp còn, đặt chỗ nhả', () async {
      final f = await open();
      final a = await f.newFile('jpg');
      okValue(await f.persons.save(_withPhoto(f.store.snapshot, minhId, a)));
      f.media.failOn.add(a);

      final seen = await _snapshotsAround(f, () async {
        final result = await f.persons.delete(minhId);
        expect(result, _cleanupIncomplete([a]));
        expect(result, isNot(isA<Ok<void>>()));
      });

      expect(f.store.snapshot.personById(minhId), isNull, reason: 'không rollback');
      expect(f.fileExists(a), isTrue);
      expect(f.store.pendingMediaDeletions, isEmpty);
      expect(seen, hasLength(2));
      expect(seen.last.personById(minhId), isNull);
    });

    test('D1-03 AC#4 Person.delete: MediaStorage.delete ném ngoại lệ → Err(MediaCleanupIncomplete[ảnh]), '
        'không ném ra ngoài', () async {
      final f = await open();
      final a = await f.newFile('jpg');
      okValue(await f.persons.save(_withPhoto(f.store.snapshot, minhId, a)));
      f.media.throwOn.add(a);

      final result = await f.persons.delete(minhId);

      expect(result, _cleanupIncomplete([a]));
      expect(f.store.snapshot.personById(minhId), isNull);
      expect(f.store.pendingMediaDeletions, isEmpty);
    });

    test('D1-03 AC#4 nhiều tệp, hai lỗi (Err và ném) một Ok → failedPaths đúng 2 path theo thứ tự, '
        'tệp Ok vẫn bị dọn, mỗi path gọi xóa 1 lần', () async {
      final f = await open();
      final a = await f.newFile('jpg');
      final b = await f.newFile('m4a');
      final c = await f.newFile('m4a');
      okValue(await f.persons.save(_withPhoto(f.store.snapshot, minhId, a)));
      okValue(
        await f.recordings.save(_rec(_recAId, teller: minhId, subject: lanId, path: b)),
      );
      okValue(
        await f.recordings.save(_rec(_recBId, teller: lanId, subject: minhId, path: c)),
      );
      f.media.failOn.add(a);
      f.media.throwOn.add(b);

      final result = await f.persons.delete(minhId);

      expect(result, _cleanupIncomplete([a, b]));
      expect(f.fileExists(c), isFalse, reason: 'không dừng ở lỗi đầu');
      expect(f.fileExists(a), isTrue);
      expect(f.fileExists(b), isTrue);
      expect(f.media.deleteCalls, equals([a, b, c]));
    });

    test('D1-03 AC#4 failedPaths không sửa được từ bên ngoài', () async {
      final f = await open();
      final a = await f.newFile('jpg');
      okValue(await f.persons.save(_withPhoto(f.store.snapshot, minhId, a)));
      f.media.failOn.add(a);

      final result = await f.persons.delete(minhId) as Err<void>;
      final cause = (result.failure as Unknown).cause as MediaCleanupIncomplete;

      expect(() => cause.failedPaths.add('media/x.jpg'), throwsUnsupportedError);
    });

    test('D1-03 AC#4 sau Err(MediaCleanupIncomplete), gọi lại delete(id) → Ok và không thử lại tệp lỗi',
        () async {
      final f = await open();
      final a = await f.newFile('jpg');
      okValue(await f.persons.save(_withPhoto(f.store.snapshot, minhId, a)));
      f.media.failOn.add(a);
      expect(await f.persons.delete(minhId), _cleanupIncomplete([a]));

      final again = await f.persons.delete(minhId);

      expect(again, isA<Ok<void>>(), reason: 'người đã xóa → Ok (D1-R1: không retry failedPaths)');
      expect(f.media.deleteCount(a), 1);
    });

    test('D1-03 AC#4 Recording.delete: delete trả Err → Err(MediaCleanupIncomplete[path]), bản ghi đã xóa',
        () async {
      final f = await open();
      final p = await f.newFile('m4a');
      okValue(
        await f.recordings.save(_rec(_recAId, teller: minhId, subject: lanId, path: p)),
      );
      f.media.failOn.add(p);

      final result = await f.recordings.delete(_recAId);

      expect(result, _cleanupIncomplete([p]));
      expect(okValue(await f.recordings.byId(_recAId)), isNull);
      expect(f.fileExists(p), isTrue);
      expect(f.store.pendingMediaDeletions, isEmpty);
    });

    test('D1-03 AC#4 Recording.delete: delete ném → Err(MediaCleanupIncomplete[path]), không ném ra ngoài',
        () async {
      final f = await open();
      final p = await f.newFile('m4a');
      okValue(
        await f.recordings.save(_rec(_recAId, teller: minhId, subject: lanId, path: p)),
      );
      f.media.throwOn.add(p);

      expect(await f.recordings.delete(_recAId), _cleanupIncomplete([p]));
      expect(okValue(await f.recordings.byId(_recAId)), isNull);
    });

    test('D1-03 AC#4 tệp hợp lệ nhưng đã vắng → Ok (idempotent); id vắng → Ok, không gọi delete, không phát',
        () async {
      final f = await open();
      okValue(
        await f.recordings.save(
          _rec(_recAId, teller: minhId, subject: lanId, path: 'media/da-mat.m4a'),
        ),
      );

      expect(await f.recordings.delete(_recAId), isA<Ok<void>>());
      final calls = f.media.deleteCalls.length;
      final seen = await _snapshotsAround(f, () async {
        expect(await f.recordings.delete(_recBId), isA<Ok<void>>());
        expect(await f.persons.delete(missingId), isA<Ok<void>>());
      });

      expect(f.media.deleteCalls, hasLength(calls));
      expect(seen, hasLength(1), reason: 'id vắng → không phát');
    });
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// D1-04 · reminder khi xóa người — Q2 / M-2 (người dùng duyệt 05/12/2026; TV1 đồng ý nghiệp vụ)
//
// THAY hành vi CP1 ("Person.delete giữ nhắc của người bị xóa") bằng hành vi Q2: xóa người xóa
// MỌI nhắc có personId của người đó ngay trong CÙNG commit với snapshot; nhắc ngày lễ
// (personId null) và nhắc của người khác còn nguyên, giữ thứ tự; stream nhắc phát lại đúng một
// lần; không có nhắc nào bị đụng thì stream nhắc KHÔNG phát lại. Mọi assertion không liên quan
// của file này giữ nguyên (M-2). Nhóm này chạy cho CẢ InMemoryFamilyStore lẫn
// PersistentFamilyStore (FK CASCADE ở DB + lambda xóa người dùng chung).
// ─────────────────────────────────────────────────────────────────────────────

/// Nhắc giỗ (`gio`) của [personId].
StoredReminder _gio(String id, String personId, {int day = 8}) => StoredReminder(
  id: id,
  kind: ReminderKind.gio,
  personId: personId,
  solarDate: SolarDate(2027, 2, day),
  offsetDays: 0,
  scheduled: false,
);

const _gioMinh1Id = '8e6d7c91-a0bf-4c34-9f01-23456789a013';
const _gioMinh2Id = '9f7e8da2-b1c0-4d45-8012-3456789ab124';
const _gioLanId = 'a08f9eb3-c2d1-4e56-9123-456789abc235';

void _d104ReminderOnPersonDelete(_Open open) {
  group('D1-04 Q2 (M-2): xóa người xóa nhắc của người đó trong cùng commit', () {
    test('D1-04 Q2 AC#2 Person.delete xóa mọi nhắc có personId của người đó; nhắc lễ và nhắc người khác còn, giữ thứ tự',
        () async {
      final f = await open();
      final gioMinh1 = _gio(_gioMinh1Id, minhId, day: 8);
      final gioLan = _gio(_gioLanId, lanId, day: 9);
      final gioMinh2 = _gio(_gioMinh2Id, minhId, day: 10);
      okValue(await f.reminders.save(gioMinh1));
      okValue(await f.reminders.save(_rA));
      okValue(await f.reminders.save(gioLan));
      okValue(await f.reminders.save(gioMinh2));
      okValue(await f.reminders.save(_rB));

      expect(await f.persons.delete(minhId), isA<Ok<void>>());

      expect(f.store.reminders, equals([_rA, gioLan, _rB]));
      expect(okValue(await f.reminders.all()), equals([_rA, gioLan, _rB]));
      expect(f.store.snapshot.personById(minhId), isNull);
    });

    test('D1-04 Q2 AC#2 stream nhắc phát lại đúng MỘT lần với danh sách đã lọc', () async {
      final f = await open();
      final gioMinh = _gio(_gioMinh1Id, minhId);
      final gioLan = _gio(_gioLanId, lanId, day: 9);
      okValue(await f.reminders.save(gioMinh));
      okValue(await f.reminders.save(_rA));
      okValue(await f.reminders.save(gioLan));
      final probe = StreamProbe(f.reminders.watchAll());

      expect(await f.persons.delete(minhId), isA<Ok<void>>());
      await f.store.dispose();
      await probe.done;

      expect(
        probe.values,
        equals([
          [gioMinh, _rA, gioLan],
          [_rA, gioLan],
        ]),
        reason: 'giá trị đầu rồi đúng một lần sau xóa',
      );
    });

    test('D1-04 Q2 AC#3 snapshot và nhắc đổi cùng một commit: lúc stream snapshot phát bản không còn người, '
        'nhắc của người đó đã mất', () async {
      final f = await open();
      okValue(await f.reminders.save(_gio(_gioMinh1Id, minhId)));
      okValue(await f.reminders.save(_rA));
      final remindersWhenPersonGone = <List<StoredReminder>>[];
      final done = Completer<void>();
      final sub = f.family.watch().listen(
        (s) {
          if (s.personById(minhId) == null) {
            remindersWhenPersonGone.add(f.store.reminders);
          }
        },
        onDone: done.complete,
      );
      addTearDown(sub.cancel);

      expect(await f.persons.delete(minhId), isA<Ok<void>>());
      await f.store.dispose();
      await done.future.timeout(probeWait);

      expect(remindersWhenPersonGone, equals([[_rA]]));
    });

    test('D1-04 Q2 AC#2 xóa người KHÔNG có nhắc riêng → stream nhắc không phát lại, nhắc nguyên', () async {
      final f = await open();
      okValue(await f.reminders.save(_rA));
      okValue(await f.reminders.save(_gio(_gioLanId, lanId, day: 9)));
      final probe = StreamProbe(f.reminders.watchAll());

      expect(await f.persons.delete(minhId), isA<Ok<void>>());
      await f.store.dispose();
      await probe.done;

      expect(probe.values, hasLength(1), reason: 'chỉ giá trị đầu');
      expect(f.store.reminders, equals([_rA, _gio(_gioLanId, lanId, day: 9)]));
    });

    test('D1-04 Q2 AC#4 xóa người có ảnh mà dọn tệp lỗi: nhắc của người đó VẪN bị xóa (đã commit), '
        'Err(MediaCleanupIncomplete)', () async {
      final f = await open();
      final photo = await f.newFile('jpg');
      okValue(await f.persons.save(_withPhoto(f.store.snapshot, minhId, photo)));
      okValue(await f.reminders.save(_gio(_gioMinh1Id, minhId)));
      okValue(await f.reminders.save(_rA));
      f.media.failOn.add(photo);

      final result = await f.persons.delete(minhId);

      expect(result, _cleanupIncomplete([photo]));
      expect(f.store.snapshot.personById(minhId), isNull);
      expect(f.store.reminders, equals([_rA]));
    });

    test('D1-04 Q2 AC#2 xóa id vắng → Ok, nhắc nguyên, không phát', () async {
      final f = await open();
      okValue(await f.reminders.save(_gio(_gioMinh1Id, minhId)));
      final probe = StreamProbe(f.reminders.watchAll());

      expect(await f.persons.delete(missingId), isA<Ok<void>>());
      await f.store.dispose();
      await probe.done;

      expect(probe.values, hasLength(1));
      expect(f.store.reminders, hasLength(1));
    });

    test('D1-04 Q2 AC#2 chỉ Person.delete xóa nhắc theo người: Person.save, Recording.delete và '
        'DeathDate.save không đụng nhắc', () async {
      final f = await open();
      final gioMinh = _gio(_gioMinh1Id, minhId);
      okValue(await f.reminders.save(gioMinh));
      okValue(await f.reminders.save(_rA));

      okValue(await f.persons.save(f.store.snapshot.personById(minhId)!.copyWith(hometown: 'Huế')));
      okValue(await f.recordings.delete(_sampleRec.id));
      okValue(await f.deathDates.save(const DeathDate(personId: minhId)));

      expect(f.store.reminders, equals([gioMinh, _rA]));
    });

    test('D1-04 Q2 AC#2 xóa nhiều người liên tiếp: mỗi lần chỉ nhắc của người vừa xóa mất', () async {
      final f = await open();
      final gioMinh = _gio(_gioMinh1Id, minhId);
      final gioLan = _gio(_gioLanId, lanId, day: 9);
      okValue(await f.reminders.save(gioMinh));
      okValue(await f.reminders.save(gioLan));
      okValue(await f.reminders.save(_rA));

      expect(await f.persons.delete(lanId), isA<Ok<void>>());
      expect(f.store.reminders, equals([gioMinh, _rA]));
      expect(await f.persons.delete(minhId), isA<Ok<void>>());
      expect(f.store.reminders, equals([_rA]));
    });
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// D1-05 · dispose
// ─────────────────────────────────────────────────────────────────────────────

void _d105Dispose(_Open open) {
  group('D1-05 dispose', () {
    final writes =
        <String, Future<Result<void>> Function(FamilyStoreFixture f)>{
          'Person.save': (f) => f.persons.save(_withPhoto(f.store.snapshot, khangId, 'media/a.jpg')),
          'Person.delete(id có thật)': (f) => f.persons.delete(khangId),
          'PersonRepository.saveMarriage': (f) => f.persons.saveMarriage(
            const Marriage(
              id: _marriageNewId,
              personAId: minhId,
              personBId: lanId,
              orderIndex: 2,
            ),
          ),
          'DeathDate.save': (f) => f.deathDates.save(const DeathDate(personId: minhId)),
          'Recording.save': (f) => f.recordings.save(_sampleRec.copyWith(durationSeconds: 1)),
          'Recording.delete(id có thật)': (f) => f.recordings.delete(_sampleRec.id),
          'FamilyRules.saveRules': (f) => f.rules.saveRules(_sample.familyRules.copyWith(reminderHour: 9)),
          'Reminder.save': (f) => f.reminders.save(_rA),
          'Reminder.replaceAll': (f) => f.reminders.replaceAll([_rA]),
          'FamilyRepository.replaceAll': (f) => f.family.replaceAll(_snapWithHometown(_sample, 'Huế')),
          'store.commit': (f) => f.store.commit(_snap((s) => _snapWithHometown(s, 'Huế'))),
          'store.commitThenCleanUpMedia': (f) =>
              f.store.commitThenCleanUpMedia(_snap((s) => _snapWithHometown(s, 'Huế')), f.media),
          'store.cleanUpUnreferencedMedia': (f) =>
              f.store.cleanUpUnreferencedMedia(f.media, const ['media/z.jpg']),
        };
    writes.forEach((name, write) {
      test('D1-05 AC#3 $name sau dispose → Err(Unknown), dữ liệu cũ nguyên, không gọi media.delete',
          () async {
        final f = await open();
        final before = f.store.snapshot;
        await f.store.dispose();

        expect(await write(f), isErrUnknown());

        expect(f.store.snapshot, equals(before));
        expect(f.store.reminders, isEmpty);
        expect(f.media.deleteCalls, isEmpty);
      });
    });

    test('D1-05 AC#2 đọc sau dispose vẫn trả dữ liệu cuối', () async {
      final f = await open();
      okValue(await f.persons.save(_withPhoto(f.store.snapshot, khangId, 'media/a.jpg')));
      okValue(await f.reminders.save(_rA));
      final last = f.store.snapshot;
      await f.store.dispose();

      expect(f.family.snapshot(), equals(last));
      expect(await f.family.exportSnapshot(), equals(last));
      expect(okValue(await f.persons.byId(khangId))!.photoPath, 'media/a.jpg');
      expect(okValue(await f.reminders.all()), equals([_rA]));
    });

    test('D1-05 AC#2 dispose lặp là no-op, không ném', () async {
      final f = await open();

      await f.store.dispose();
      await f.store.dispose();
    });

    test('D1-05 AC#2 người nghe đang mở nhận done khi dispose, không lỗi', () async {
      final f = await open();
      final snapshots = StreamProbe(f.family.watch());
      final reminders = StreamProbe(f.reminders.watchAll());
      await snapshots.untilCount(1);
      await reminders.untilCount(1);

      await f.store.dispose();
      await snapshots.done;
      await reminders.done;

      expect(snapshots.errors, isEmpty);
      expect(reminders.errors, isEmpty);
      expect(snapshots.values, hasLength(1));
    });

    test('D1-05 AC#2 watch() sau dispose phát giá trị hiện tại đúng một lần rồi done', () async {
      final f = await open();
      await f.store.dispose();

      final probe = StreamProbe(f.family.watch());
      await probe.done;

      expect(probe.values, equals([_sample]));
      expect(probe.errors, isEmpty);
    });
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// D1-06 · commit guard: dispose trong change, ghi lồng, ngoại lệ, cờ được hạ
// ─────────────────────────────────────────────────────────────────────────────

void _d106CommitGuards(_Open open) {
  group('D1-06 dispose trong change / ghi lồng', () {
    test('D1-06 AC#3 change gọi dispose() rồi trả snapshot hợp lệ → Err, snapshot nguyên, không phát',
        () async {
      final f = await open();
      final before = f.store.snapshot;
      final probe = StreamProbe(f.store.watchSnapshot((s) => s));

      final result = await f.store.commit((c) {
        unawaited(f.store.dispose());
        return FamilyState(_snapWithHometown(c.snapshot, 'Huế'), c.reminders);
      });
      await probe.done;

      expect(result, isErrUnknown());
      expect(f.store.snapshot, equals(before));
      expect(probe.values, equals([before]));
    });

    test('D1-06 AC#3 change gọi dispose() rồi trả null → Err (không báo Ok khi store đã đóng)',
        () async {
      final f = await open();
      final probe = StreamProbe(f.store.watchSnapshot((s) => s));

      final result = await f.store.commit((_) {
        unawaited(f.store.dispose());
        return null;
      });
      await probe.done;

      expect(result, isErrUnknown());
      expect(probe.values, equals([_sample]));
    });

    test('D1-06 AC#2 change gọi dispose() rồi trả nhắc mới → Err, nhắc nguyên', () async {
      final f = await open();

      final result = await f.store.commit((c) {
        unawaited(f.store.dispose());
        return FamilyState(c.snapshot, [_rA]);
      });

      expect(result, isErrUnknown());
      expect(f.store.reminders, isEmpty);
    });

    test('D1-06 AC#3 change trả null → Ok, không phát', () async {
      final f = await open();

      final seen = await _snapshotsAround(f, () async {
        expect(await f.store.commit((_) => null), isA<Ok<void>>());
      });

      expect(seen, equals([_sample]));
    });

    test('D1-06 AC#3 ghi lồng trong change (store.commit, repo.save/delete/replaceAll) → Err và không chạy; '
        'ngoài Ok; chỉ một lần phát', () async {
      final f = await open();
      var innerRan = 0;
      final inner = <Future<Result<void>>>[];

      final outer = await _snapshotsAround(f, () async {
        final result = await f.store.commit((c) {
          inner.add(
            f.store.commit((x) {
              innerRan++;
              return null;
            }),
          );
          inner.add(f.persons.save(_withPhoto(c.snapshot, lanId, 'media/in.jpg')));
          inner.add(f.persons.delete(minhId));
          inner.add(f.reminders.save(_rA));
          inner.add(f.family.replaceAll(_snapWithHometown(c.snapshot, 'Nghệ An')));
          return FamilyState(_snapWithHometown(c.snapshot, 'Huế'), c.reminders);
        });
        expect(result, isA<Ok<void>>());
      });
      final innerResults = await Future.wait(inner.map((e) => e.timeout(probeWait)));

      expect(innerResults, everyElement(isErrUnknown()));
      expect(innerRan, 0, reason: 'change lồng không được chạy');
      expect(f.store.snapshot, equals(_snapWithHometown(_sample, 'Huế')));
      expect(f.store.reminders, isEmpty);
      expect(f.media.deleteCalls, isEmpty);
      expect(outer, hasLength(2), reason: 'giá trị đầu + đúng một commit ngoài');
    });
  });
}

void _d106ReminderCopy(_Open open) {
  group('D1-06 ReminderRepository.replaceAll: danh sách caller chạy mã khi đọc', () {
    for (final index in [0, 1]) {
      test('D1-06 AC#2 đọc phần tử [$index] gọi store.dispose() → Err, nhắc nguyên, chỉ phát giá trị đầu',
          () async {
        final f = await open();
        okValue(await f.reminders.save(_r0));
        final probe = StreamProbe(f.store.watchReminders());
        var disposed = false;
        final list = _ReadHookList([_rA, _rB], onRead: (i) {
          if (i == index && !disposed) {
            disposed = true;
            unawaited(f.store.dispose());
          }
        });

        final result = await f.reminders.replaceAll(list);
        await probe.done;

        expect(disposed, isTrue, reason: 'fixture: phần tử phải được đọc');
        expect(result, isErrUnknown());
        expect(f.store.reminders, equals([_r0]));
        expect(probe.values, equals([[_r0]]));
        expect(probe.errors, isEmpty);
      });
    }

    test('D1-06 AC#2 copy đúng MỘT lần: lần đọc đầu [A,B], lần sau [A,A] → commit [A,B]', () async {
      final f = await open();
      final list = _ReadHookList([_rA, _rB], later: [_rA, _rA]);

      final result = await f.reminders.replaceAll(list);

      expect(result, isA<Ok<void>>());
      expect(f.store.reminders, equals([_rA, _rB]));
      expect(list.reads.values, everyElement(1), reason: 'mỗi phần tử đọc đúng một lần');
    });

    test('D1-06 AC#2 lần đọc đầu [A,B], lần sau [C,D] → commit [A,B]', () async {
      final f = await open();

      final result = await f.reminders.replaceAll(
        _ReadHookList([_rA, _rB], later: [_rC, _rD]),
      );

      expect(result, isA<Ok<void>>());
      expect(f.store.reminders, equals([_rA, _rB]));
    });

    test('D1-06 AC#2 kiểm id trên bản copy: lần đọc đầu trùng id [A,A], lần sau [A,B] → Err, nguyên, không phát',
        () async {
      final f = await open();
      okValue(await f.reminders.save(_r0));
      final probe = StreamProbe(f.store.watchReminders());

      final result = await f.reminders.replaceAll(
        _ReadHookList([_rA, _rA], later: [_rA, _rB]),
      );
      await f.store.dispose();
      await probe.done;

      expect(result, isErrUnknown());
      expect(f.store.reminders, equals([_r0]));
      expect(probe.values, equals([[_r0]]));
    });

    test('D1-06 AC#2 change ném → Err(Unknown(cause)); cờ được hạ, ghi tiếp Ok (không kẹt "ghi lồng")',
        () async {
      final f = await open();
      final error = _Boom();

      final failed = await f.store.commit((_) => throw error);

      expect(failed, _errCause(error));
      expect(await f.reminders.save(_rA), isA<Ok<void>>());
      expect(await f.persons.save(_withPhoto(f.store.snapshot, khangId, 'media/k.jpg')),
          isA<Ok<void>>());
      expect(f.store.reminders, equals([_rA]));
    });
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// D1-07 · ngoại lệ → Result (không ném qua ranh giới lớp, ADR-006)
// ─────────────────────────────────────────────────────────────────────────────

void _d107ExceptionToResult(_Open open) {
  group('D1-07 ngoại lệ → Err(Unknown(cause)), không ném', () {
    test('D1-07 AC#2 store.commit: change ném → Err(Unknown(cause giữ nguyên)), dữ liệu nguyên, không phát',
        () async {
      final f = await open();
      final error = _Boom();

      await _expectRejected(f, () async {
        final r = await f.store.commit((_) => throw error);
        expect(r, _errCause(error));
        return r;
      });
    });

    for (final where in ['trước phần tử đầu', 'sau phần tử đầu']) {
      test('D1-07 AC#4 cleanUpUnreferencedMedia: iterable ném $where → Err(Unknown(cause)), 0 delete, đặt chỗ rỗng',
          () async {
        final f = await open();
        final p = await f.newFile('jpg');
        final error = _Boom();
        Iterable<String> candidates() sync* {
          if (where.startsWith('sau')) yield p;
          throw error;
        }

        final result = await f.store.cleanUpUnreferencedMedia(f.media, candidates());

        expect(result, _errCause(error));
        expect(f.media.deleteCalls, isEmpty);
        expect(f.store.pendingMediaDeletions, isEmpty);
        expect(f.fileExists(p), isTrue);
      });
    }

    test('D1-07 AC#4 sau lỗi chuẩn bị, thao tác kế tiếp không treo và chạy đúng', () async {
      final f = await open();
      final p = await f.newFile('jpg');
      Iterable<String> broken() sync* {
        throw _Boom();
      }

      expect(await f.store.cleanUpUnreferencedMedia(f.media, broken()), isErrUnknown());
      expect(await f.store.cleanUpUnreferencedMedia(f.media, [p]), isA<Ok<void>>());

      expect(f.fileExists(p), isFalse);
      expect(f.store.pendingMediaDeletions, isEmpty);
    });

    test('D1-07 AC#4 commitThenCleanUpMedia: change ném → Err(Unknown(cause)), 0 delete', () async {
      final f = await open();
      final error = _Boom();

      final result = await f.store.commitThenCleanUpMedia((_) => throw error, f.media);

      expect(result, _errCause(error));
      expect(f.media.deleteCalls, isEmpty);
      expect(f.store.pendingMediaDeletions, isEmpty);
    });

    test('D1-07 AC#2 ReminderRepository.replaceAll: phần tử ném khi đọc → Err(Unknown(cause)), không ném ra ngoài',
        () async {
      final f = await open();
      final error = _Boom();

      final result = await f.reminders.replaceAll(
        _ReadHookList([_rA, _rB], onRead: (i) {
          if (i == 1) throw error;
        }),
      );

      expect(result, _errCause(error));
      expect(f.store.reminders, isEmpty);
    });

    test('D1-07 AC#4 Person.delete với MediaStorage ném: không ném ra ngoài, Err(MediaCleanupIncomplete)',
        () async {
      final f = await open();
      final a = await f.newFile('jpg');
      okValue(await f.persons.save(_withPhoto(f.store.snapshot, minhId, a)));
      f.media.throwOn.add(a);

      await expectLater(f.persons.delete(minhId), completion(_cleanupIncomplete([a])));
    });
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// D1-08 · hai cleanup chồng nhau trên cùng path; lý do/đặt chỗ nhả sau xóa lỗi
// ─────────────────────────────────────────────────────────────────────────────

void _d108OverlappingCleanup(_Open open) {
  group('D1-08 cleanup chồng nhau', () {
    test('D1-08 AC#4 hai cleanup chồng cùng p, chủ xóa lỗi: lần hai Ok (bỏ qua p), chủ Err(MediaCleanupIncomplete[p]), '
        'delete(p) đúng 1 lần, tệp còn, đặt chỗ nhả, ghi p sau đó Ok', () async {
      final f = await open();
      final p = await f.newFile('jpg');
      f.media.failOn.add(p);
      final gate = f.media.gate(p);

      final owner = f.store.cleanUpUnreferencedMedia(f.media, [p]);
      await gate.entered;
      expect(f.store.pendingMediaDeletions, equals({p}));
      final second = await f.store.cleanUpUnreferencedMedia(f.media, [p]);
      expect(second, isA<Ok<void>>(), reason: 'p đang do cleanup khác giữ → bỏ qua, không tính lỗi');
      expect(f.media.deleteCount(p), 1);

      gate.release();
      expect(await owner, _cleanupIncomplete([p]));

      expect(f.media.deleteCount(p), 1);
      expect(f.fileExists(p), isTrue, reason: 'xóa lỗi → tệp còn');
      expect(f.store.pendingMediaDeletions, isEmpty, reason: 'đặt chỗ nhả sau lỗi xóa');
      expect(
        await f.persons.save(_withPhoto(f.store.snapshot, minhId, p)),
        isA<Ok<void>>(),
      );
    });

    test('D1-08 AC#4 Person.delete đang xóa P: save Y photoPath=P bị từ chối; '
        'sau đó P bị xóa đúng 1 lần', () async {
      final f = await open();
      final p = await f.newFile('jpg');
      okValue(await f.persons.save(_withPhoto(f.store.snapshot, minhId, p)));
      final gate = f.media.gate(p);
      final first = f.persons.delete(minhId);
      await gate.entered;

      final save = await f.persons.save(_withPhoto(f.store.snapshot, lanId, p));
      gate.release();
      final firstResult = await first;

      expect(save, isErrUnknown());
      expect(firstResult, isA<Ok<void>>());
      expect(f.media.deleteCount(p), 1);
      expect(f.fileExists(p), isFalse);
    });
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// D1-09 · đồng bộ stream bằng tín hiệu xác định (event/done)
// ─────────────────────────────────────────────────────────────────────────────

void _d109StreamDeterminism(_Open open) {
  group('D1-09 chuỗi event xác định (StreamProbe: event/done, không lượt timer)', () {
    test('D1-09 AC#2 chuỗi snapshot đầy đủ: lưu Ok phát, lưu Err không phát, xóa phát, id vắng không phát',
        () async {
      final f = await open();
      const added = Person(
        id: newPersonId,
        fullName: 'Trần Văn Mới',
        gender: Gender.male,
        fatherId: minhId,
        motherId: lanId,
      );

      final seen = await _snapshotsAround(f, () async {
        expect(await f.persons.save(added), isA<Ok<void>>());
        expect(
          await f.persons.save(added.copyWith(id: newPerson2Id, fatherId: missingId)),
          isErrUnknown(),
        );
        expect(await f.persons.delete(newPersonId), isA<Ok<void>>());
        expect(await f.persons.delete(missingId), isA<Ok<void>>());
      });

      expect(seen, hasLength(3));
      expect(seen[0], equals(_sample));
      expect(seen[1].personById(newPersonId), added);
      expect(seen[2], equals(_sample));
    });

    test('D1-09 AC#2 chuỗi nhắc đầy đủ: save/delete/replaceAll phát; id trùng và id vắng không phát', () async {
      final f = await open();
      final probe = StreamProbe(f.reminders.watchAll());

      expect(await f.reminders.replaceAll([_rA, _rB]), isA<Ok<void>>());
      expect(await f.reminders.save(_rC), isA<Ok<void>>());
      expect(await f.reminders.delete(_rA.id), isA<Ok<void>>());
      expect(await f.reminders.replaceAll([_rA, _rA]), isErrUnknown());
      expect(await f.reminders.delete(missingId), isA<Ok<void>>());
      await f.store.dispose();
      await probe.done;

      expect(
        probe.values,
        equals([
          <StoredReminder>[],
          [_rA, _rB],
          [_rA, _rB, _rC],
          [_rB, _rC],
        ]),
      );
    });

    test('D1-09 AC#2 mọi watcher cùng store thấy cùng một thay đổi (người nghe qua repository khác)',
        () async {
      final f = await open();
      final names = StreamProbe(f.rules.watchHousehold());
      final family = StreamProbe(f.family.watch());

      okValue(await f.rules.saveHousehold(_sample.household.copyWith(name: 'Nhà đổi tên')));
      await f.store.dispose();
      await names.done;
      await family.done;

      expect(names.values.map((h) => h.name), equals([_sample.household.name, 'Nhà đổi tên']));
      expect(family.values.last.household.name, 'Nhà đổi tên');
    });
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// D1-10 · ghi lồng trong lúc sao chép danh sách nhắc của caller (lost update)
// ─────────────────────────────────────────────────────────────────────────────

void _d110NestedWriteWhileCopying(_Open open) {
  group('D1-10 ghi lồng khi store sao chép danh sách của caller', () {
    test('D1-10 AC#2 phần tử gọi store.commit(nhắc) khi sao chép → lồng Err, ngoài Ok, nhắc = bản ngoài, '
        'không phát trạng thái của lệnh lồng', () async {
      final f = await open();
      okValue(await f.reminders.save(_r0));
      final probe = StreamProbe(f.store.watchReminders());
      Future<Result<void>>? inner;
      final once = _Once(() => inner = f.store.commit(_rems((rs) => [...rs, _rD])));

      final outer = await f.reminders.replaceAll(_ReadHookList([_rA, _rB], onRead: (_) => once()));
      final innerResult = await inner!.timeout(probeWait);
      await f.store.dispose();
      await probe.done;

      expect(once.fired, isTrue, reason: 'fixture: ghi lồng phải chạy trong lúc sao chép');
      expect(innerResult, isErrUnknown());
      expect(outer, isA<Ok<void>>());
      expect(f.store.reminders, equals([_rA, _rB]));
      expect(probe.values, equals([[_r0], [_rA, _rB]]));
      expect(probe.errors, isEmpty);
    });

    test('D1-10 AC#2 phần tử gọi ReminderRepository.save(x) khi sao chép → lồng Err, x không có trong kết quả',
        () async {
      final f = await open();
      Future<Result<void>>? inner;
      final once = _Once(() => inner = f.reminders.save(_rD));

      final outer = await f.reminders.replaceAll(_ReadHookList([_rA, _rB], onRead: (_) => once()));
      final innerResult = await inner!.timeout(probeWait);

      expect(innerResult, isErrUnknown());
      expect(outer, isA<Ok<void>>());
      expect(f.store.reminders, equals([_rA, _rB]));
      expect(f.store.reminders.map((r) => r.id), isNot(contains(_rD.id)));
    });

    test('D1-10 AC#3 phần tử gọi store.commit(snapshot) khi sao chép → lồng Err, snapshot nguyên, không phát snapshot',
        () async {
      final f = await open();
      final before = f.store.snapshot;
      final snapshots = StreamProbe(f.store.watchSnapshot((s) => s));
      Future<Result<void>>? inner;
      final once = _Once(
        () => inner = f.store.commit(_snap((s) => _snapWithHometown(s, 'Huế'))),
      );

      final outer = await f.reminders.replaceAll(_ReadHookList([_rA, _rB], onRead: (_) => once()));
      final innerResult = await inner!.timeout(probeWait);
      await f.store.dispose();
      await snapshots.done;

      expect(innerResult, isErrUnknown());
      expect(outer, isA<Ok<void>>());
      expect(f.store.snapshot, equals(before));
      expect(snapshots.values, equals([before]));
      expect(f.store.reminders, equals([_rA, _rB]));
    });

    test('D1-10 AC#2 AC#3 phần tử ném khi sao chép → Err(Unknown(cause)), nguyên; sau đó ghi hợp lệ Ok (cờ đã hạ)',
        () async {
      final f = await open();
      okValue(await f.reminders.save(_r0));
      final before = f.store.snapshot;
      final error = _Boom();

      final outer = await f.reminders.replaceAll(
        _ReadHookList([_rA, _rB], onRead: (i) {
          if (i == 1) throw error;
        }),
      );

      expect(outer, _errCause(error));
      expect(f.store.reminders, equals([_r0]));
      expect(f.store.snapshot, equals(before));
      expect(await f.reminders.save(_rC), isA<Ok<void>>());
      expect(await f.store.commit(_snap((s) => _snapWithHometown(s, 'Huế'))), isA<Ok<void>>());
      expect(f.store.reminders, equals([_r0, _rC]));
    });
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// D1-11 · semantics cleanup thứ hai: Ok của lần hai KHÔNG xác nhận tệp đã mất
// ─────────────────────────────────────────────────────────────────────────────

void _d111SecondCleanupSemantics(_Open open) {
  group('D1-11 cleanup thứ hai trên path đang do cleanup khác giữ', () {
    test('D1-11 AC#4 lần hai trả Ok khi tệp vẫn còn (kết quả xóa do cleanup chủ báo), không gọi delete lần hai',
        () async {
      final f = await open();
      final p = await f.newFile('jpg');
      final gate = f.media.gate(p);
      final owner = f.store.cleanUpUnreferencedMedia(f.media, [p]);
      await gate.entered;

      final second = await f.store.cleanUpUnreferencedMedia(f.media, [p]);

      expect(second, isA<Ok<void>>());
      expect(f.fileExists(p), isTrue, reason: 'Ok lần hai KHÔNG nghĩa là tệp đã mất');
      expect(f.media.deleteCount(p), 1);

      gate.release();
      expect(await owner, isA<Ok<void>>());
      expect(f.fileExists(p), isFalse);
    });
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// D1-12 · nợ test dùng flush(): contract dùng tín hiệu xác định; stream phát ngay khi nghe
// ─────────────────────────────────────────────────────────────────────────────

void _d112ImmediateEmission(_Open open) {
  group('D1-12 mọi watch() phát giá trị hiện tại ngay khi nghe (không cần lượt timer)', () {
    test('D1-12 AC#2 sáu repository: giá trị đầu tiên của stream là trạng thái hiện hành', () async {
      final f = await open();
      okValue(await f.reminders.save(_rA));
      final family = StreamProbe(f.family.watch());
      final persons = StreamProbe(f.persons.watchAll());
      final person = StreamProbe(f.persons.watchById(khangId));
      final marriages = StreamProbe(f.persons.watchMarriages());
      final deaths = StreamProbe(f.deathDates.watchAll());
      final death = StreamProbe(f.deathDates.watchByPerson(khangId));
      final sources = StreamProbe(f.deathDates.watchSources(dinhId));
      final recordings = StreamProbe(f.recordings.watchAll());
      final bySubject = StreamProbe(f.recordings.watchBySubject(khangId));
      final household = StreamProbe(f.rules.watchHousehold());
      final rules = StreamProbe(f.rules.watchRules());
      final custom = StreamProbe(f.rules.watchCustomRules());
      final reminders = StreamProbe(f.reminders.watchAll());
      for (final p in <StreamProbe<Object?>>[
        family, persons, person, marriages, deaths, death, sources,
        recordings, bySubject, household, rules, custom, reminders,
      ]) {
        await p.untilCount(1);
      }

      expect(family.values.single, equals(_sample));
      expect(persons.values.single, equals(_sample.persons));
      expect(person.values.single, equals(_sample.personById(khangId)));
      expect(marriages.values.single, equals(_sample.marriages));
      expect(deaths.values.single, equals(_sample.deathDates));
      expect(death.values.single, equals(_sample.deathDates.firstWhere((d) => d.personId == khangId)));
      expect(sources.values.single, hasLength(2));
      expect(recordings.values.single, equals(_sample.recordings));
      expect(bySubject.values.single, equals(_sample.recordings));
      expect(household.values.single, equals(_sample.household));
      expect(rules.values.single, equals(_sample.familyRules));
      expect(custom.values.single, equals(_sample.customRules));
      expect(reminders.values.single, equals([_rA]));
    });

    test('D1-12 AC#3 snapshot() đọc đồng bộ khớp cache của store và export', () async {
      final f = await open();

      expect(f.family.snapshot(), equals(f.store.snapshot));
      expect(await f.family.exportSnapshot(), equals(f.store.snapshot));
    });
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// commit: ngữ nghĩa nguyên tử trên (snapshot + reminders)
// ─────────────────────────────────────────────────────────────────────────────

void _commitSemantics(_Open open) {
  group('commit: nguyên tử, phát đúng, change nhận trạng thái mới nhất', () {
    test('commit AC#3 change nhận FamilyState đã commit mới nhất (snapshot + nhắc)', () async {
      final f = await open();
      okValue(await f.reminders.save(_rA));
      FamilyState? seen;

      await f.store.commit((c) {
        seen = c;
        return null;
      });

      expect(seen!.snapshot, equals(f.store.snapshot));
      expect(seen!.reminders, equals([_rA]));
    });

    test('commit AC#3 thay đổi cả snapshot lẫn nhắc → Ok; cả hai áp dụng; mỗi luồng phát một lần', () async {
      final f = await open();
      final snapshots = StreamProbe(f.store.watchSnapshot((s) => s));
      final reminders = StreamProbe(f.store.watchReminders());

      final result = await f.store.commit(
        (c) => FamilyState(_snapWithHometown(c.snapshot, 'Huế'), [_rA, _rB]),
      );
      await f.store.dispose();
      await snapshots.done;
      await reminders.done;

      expect(result, isA<Ok<void>>());
      expect(snapshots.values, equals([_sample, _snapWithHometown(_sample, 'Huế')]));
      expect(reminders.values, equals([<StoredReminder>[], [_rA, _rB]]));
    });

    test('commit AC#3 chỉ đổi snapshot → không phát nhắc; chỉ đổi nhắc → không phát snapshot', () async {
      final f = await open();
      final snapshots = StreamProbe(f.store.watchSnapshot((s) => s));
      final reminders = StreamProbe(f.store.watchReminders());

      okValue(await f.store.commit(_snap((s) => _snapWithHometown(s, 'Huế'))));
      okValue(await f.store.commit(_rems((rs) => [...rs, _rA])));
      await f.store.dispose();
      await snapshots.done;
      await reminders.done;

      expect(snapshots.values, hasLength(2), reason: 'giá trị đầu + một thay đổi snapshot');
      expect(reminders.values, equals([<StoredReminder>[], [_rA]]));
    });

    test('commit AC#3 NGUYÊN TỬ: snapshot hợp lệ + nhắc trùng id → Err, KHÔNG bên nào được áp, không phát',
        () async {
      final f = await open();
      await _expectRejected(
        f,
        () => f.store.commit(
          (c) => FamilyState(_snapWithHometown(c.snapshot, 'Huế'), [_rA, _rA]),
        ),
      );
    });

    test('commit AC#3 NGUYÊN TỬ: snapshot vi phạm toàn vẹn + nhắc hợp lệ mới → Err, KHÔNG bên nào được áp, không phát',
        () async {
      final f = await open();
      await _expectRejected(
        f,
        () => f.store.commit(
          (c) => FamilyState(
            c.snapshot.copyWith(persons: [...c.snapshot.persons, c.snapshot.persons.first]),
            [_rA, _rB],
          ),
        ),
      );
    });

    test('commit AC#2 nhắc trùng id → Err, nhắc cũ nguyên, không phát', () async {
      final f = await open();
      okValue(await f.reminders.save(_r0));
      await _expectRejected(f, () => f.store.commit(_rems((_) => [_rA, _rB, _rA])));
      expect(f.store.reminders, equals([_r0]));
    });

    test('commit AC#4 snapshot mới tham chiếu path đang đặt chỗ xóa → Err, và FamilyState.reminders mới cũng không được áp',
        () async {
      final f = await open();
      final blocked = await _startBlockedPersonDelete(f);
      final before = f.store.snapshot;

      final result = await f.store.commit(
        (c) => FamilyState(_snapWithPhoto(c.snapshot, lanId, blocked.path), [_rA]),
      );
      blocked.gate.release();
      await blocked.deleting;

      expect(result, isErrUnknown());
      expect(f.store.snapshot, equals(before));
      expect(f.store.reminders, isEmpty, reason: 'nguyên tử: nhắc mới không được áp');
    });

    test('commit AC#3 snapshot được gán cache TRƯỚC khi phát: khi nhận sự kiện thay đổi, store.snapshot đã là giá trị đó '
        '(sự kiện đầu — trạng thái lúc nghe — bỏ qua vì giao bất đồng bộ)', () async {
      final f = await open();
      final seenInListener = <FamilySnapshot>[];
      final seenReminders = <List<StoredReminder>>[];
      var snapshotEvents = 0;
      var reminderEvents = 0;
      final sub1 = f.store.watchSnapshot((s) => s).listen((s) {
        if (snapshotEvents++ == 0) return;
        seenInListener.add(f.store.snapshot);
        expect(f.store.snapshot, equals(s));
      });
      final sub2 = f.store.watchReminders().listen((r) {
        if (reminderEvents++ == 0) return;
        seenReminders.add(f.store.reminders);
        expect(f.store.reminders, equals(r));
      });
      addTearDown(sub1.cancel);
      addTearDown(sub2.cancel);

      okValue(
        await f.store.commit(
          (c) => FamilyState(_snapWithHometown(c.snapshot, 'Huế'), [_rA]),
        ),
      );
      await f.store.dispose();

      expect(seenInListener.last, equals(_snapWithHometown(_sample, 'Huế')));
      expect(seenReminders.last, equals([_rA]));
    });

    test('commit AC#3 FamilyState.reminders được sao chép: sửa danh sách gốc sau commit không đổi store',
        () async {
      final f = await open();
      final mutable = <StoredReminder>[_rA, _rB];

      okValue(await f.store.commit((c) => FamilyState(c.snapshot, mutable)));
      mutable
        ..add(_rC)
        ..removeAt(0);

      expect(f.store.reminders, equals([_rA, _rB]));
    });
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// commitThenCleanUpMedia: xóa mediaPathsOf(trước) − mediaPathsOf(sau)
// ─────────────────────────────────────────────────────────────────────────────

void _commitThenCleanUpMedia(_Open open) {
  group('commitThenCleanUpMedia: commit rồi đặt chỗ + xóa path không còn tham chiếu', () {
    test('AC#4 xóa path mất tham chiếu sau commit; path còn tham chiếu và path chưa từng tham chiếu giữ nguyên',
        () async {
      final f = await open();
      final gone = await f.newFile('jpg');
      final kept = await f.newFile('jpg');
      final orphan = await f.newFile('jpg');
      okValue(await f.persons.save(_withPhoto(f.store.snapshot, binhId, gone)));
      okValue(await f.persons.save(_withPhoto(f.store.snapshot, cuongId, kept)));

      // Bình là nút lá (không con, không hôn nhân): bỏ khỏi danh sách vẫn toàn vẹn.
      final result = await f.store.commitThenCleanUpMedia(
        _snap(
          (s) => s.copyWith(persons: [for (final p in s.persons) if (p.id != binhId) p]),
        ),
        f.media,
      );

      expect(result, isA<Ok<void>>());
      expect(f.fileExists(gone), isFalse);
      expect(f.fileExists(kept), isTrue);
      expect(f.fileExists(orphan), isTrue, reason: 'chỉ xóa (trước − sau), không dọn tệp mồ côi khác');
      expect(f.media.deleteCalls, equals([gone]));
      expect(f.store.pendingMediaDeletions, isEmpty);
    });

    test('AC#4 path mới được thêm bởi commit không bị xóa', () async {
      final f = await open();
      final fresh = await f.newFile('jpg');

      final result = await f.store.commitThenCleanUpMedia(
        _snap((s) => _snapWithPhoto(s, minhId, fresh)),
        f.media,
      );

      expect(result, isA<Ok<void>>());
      expect(f.fileExists(fresh), isTrue);
      expect(f.media.deleteCalls, isEmpty);
    });

    test('AC#4 path trước có mặt ở nhiều nơi: mỗi path xóa tối đa một lần', () async {
      final f = await open();
      final p = await f.newFile('jpg');
      okValue(await f.persons.save(_withPhoto(f.store.snapshot, minhId, p)));
      okValue(await f.persons.save(_withPhoto(f.store.snapshot, lanId, p)));

      final result = await f.store.commitThenCleanUpMedia(
        _snap(
          (s) => s.copyWith(
            persons: [
              for (final x in s.persons)
                if (x.id == minhId || x.id == lanId) _withoutPhoto(x) else x,
            ],
          ),
        ),
        f.media,
      );

      expect(result, isA<Ok<void>>());
      expect(f.media.deleteCalls, equals([p]));
      expect(f.fileExists(p), isFalse);
    });

    test('AC#4 change trả null → Ok, 0 delete; chỉ đổi nhắc → 0 delete', () async {
      final f = await open();

      expect(await f.store.commitThenCleanUpMedia((_) => null, f.media), isA<Ok<void>>());
      expect(
        await f.store.commitThenCleanUpMedia(_rems((rs) => [...rs, _rA]), f.media),
        isA<Ok<void>>(),
      );

      expect(f.media.deleteCalls, isEmpty);
      expect(f.store.reminders, equals([_rA]));
    });

    test('AC#4 commit Err (integrity) → Err, KHÔNG xóa gì, không đặt chỗ, dữ liệu nguyên', () async {
      final f = await open();
      final p = await f.newFile('jpg');
      okValue(await f.persons.save(_withPhoto(f.store.snapshot, minhId, p)));

      await _expectRejected(
        f,
        () => f.store.commitThenCleanUpMedia(
          _snap(
            (s) => s.copyWith(
              persons: [for (final x in s.persons) if (x.id != minhId) x],
            ),
          ), // còn hôn nhân/con trỏ tới Minh → vi phạm toàn vẹn
          f.media,
        ),
      );
      expect(f.media.deleteCalls, isEmpty);
      expect(f.fileExists(p), isTrue);
      expect(f.store.pendingMediaDeletions, isEmpty);
    });

    test('AC#4 path đang do cleanup khác giữ → bỏ qua; delete(p) đúng 1 lần', () async {
      final f = await open();
      final p = await f.newFile('jpg');
      okValue(await f.persons.save(_withPhoto(f.store.snapshot, minhId, p)));
      final gate = f.media.gate(p);
      final owner = f.store.commitThenCleanUpMedia(
        _snap((s) => s.copyWith(persons: [for (final x in s.persons) x.id == minhId ? _withoutPhoto(x) : x])),
        f.media,
      );
      await gate.entered;

      final other = await f.store.cleanUpUnreferencedMedia(f.media, [p]);
      gate.release();
      final ownerResult = await owner;

      expect(other, isA<Ok<void>>());
      expect(ownerResult, isA<Ok<void>>());
      expect(f.media.deleteCount(p), 1);
    });

    test('AC#4 lỗi xóa (Err và ném) → Err(Unknown(MediaCleanupIncomplete)) đúng danh sách, KHÔNG rollback, nhả đặt chỗ',
        () async {
      final f = await open();
      final a = await f.newFile('jpg');
      final b = await f.newFile('m4a');
      okValue(await f.persons.save(_withPhoto(f.store.snapshot, minhId, a)));
      okValue(await f.persons.save(_withPhoto(f.store.snapshot, lanId, b)));
      f.media.failOn.add(a);
      f.media.throwOn.add(b);

      final result = await f.store.commitThenCleanUpMedia(
        _snap(
          (s) => s.copyWith(
            persons: [
              for (final x in s.persons)
                if (x.id == minhId || x.id == lanId) _withoutPhoto(x) else x,
            ],
          ),
        ),
        f.media,
      );

      expect(result, _cleanupIncomplete([a, b]));
      expect(f.store.snapshot.personById(minhId)!.photoPath, isNull, reason: 'không rollback');
      expect(f.store.pendingMediaDeletions, isEmpty);
    });

    test('AC#4 đặt chỗ hoàn tất trong lúc xóa: ghi tham chiếu path đang xóa → Err', () async {
      final f = await open();
      final p = await f.newFile('jpg');
      okValue(await f.persons.save(_withPhoto(f.store.snapshot, minhId, p)));
      final gate = f.media.gate(p);
      final running = f.store.commitThenCleanUpMedia(
        _snap((s) => s.copyWith(persons: [for (final x in s.persons) x.id == minhId ? _withoutPhoto(x) : x])),
        f.media,
      );
      await gate.entered;

      final rewrite = await f.persons.save(_withPhoto(f.store.snapshot, lanId, p));
      gate.release();
      await running;

      expect(rewrite, isErrUnknown());
      expect(f.store.pendingMediaDeletions, isEmpty);
    });
  });
}

Person _withoutPhoto(Person p) => Person(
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
);

// ─────────────────────────────────────────────────────────────────────────────
// Ghi đồng thời không mất cập nhật
// ─────────────────────────────────────────────────────────────────────────────

void _concurrentWrites(_Open open) {
  group('ghi đồng thời không mất cập nhật', () {
    test('AC#3 hai commit khởi chạy liền nhau: change thứ hai nhận trạng thái đã có kết quả thứ nhất, cả hai còn',
        () async {
      final f = await open();
      FamilyState? seenBySecond;

      final first = f.store.commit(
        _snap((s) => s.copyWith(household: s.household.copyWith(name: 'Nhà A'))),
      );
      final second = f.store.commit((c) {
        seenBySecond = c;
        return FamilyState(_snapWithHometown(c.snapshot, 'Huế'), c.reminders);
      });
      final results = await Future.wait([first, second]);

      expect(results, everyElement(isA<Ok<void>>()));
      expect(seenBySecond!.snapshot.household.name, 'Nhà A');
      expect(f.store.snapshot.household.name, 'Nhà A');
      expect(f.store.snapshot.personById(khangId)!.hometown, 'Huế');
    });

    test('AC#2 AC#3 bốn lệnh ghi khác repository chạy cùng lúc: không lệnh Ok nào bị mất', () async {
      final f = await open();
      const added = Person(id: newPersonId, fullName: 'Người mới', fatherId: minhId, motherId: lanId);

      final results = await Future.wait<Result<void>>([
        f.persons.save(added),
        f.rules.saveHousehold(_sample.household.copyWith(name: 'Nhà đồng thời')),
        f.reminders.save(_rA),
        f.deathDates.save(const DeathDate(personId: minhId)),
      ]);

      expect(results, everyElement(isA<Ok<void>>()));
      expect(f.store.snapshot.personById(newPersonId), added);
      expect(f.store.snapshot.household.name, 'Nhà đồng thời');
      expect(f.store.reminders, equals([_rA]));
      expect(f.store.snapshot.deathDates.any((d) => d.personId == minhId), isTrue);
    });

    test('AC#2 hai lệnh ghi cùng một bảng (save hai người) cùng lúc: cả hai có mặt theo thứ tự gọi', () async {
      final f = await open();
      const a = Person(id: newPersonId, fullName: 'A');
      const b = Person(id: newPerson2Id, fullName: 'B');

      final results = await Future.wait<Result<void>>([f.persons.save(a), f.persons.save(b)]);

      expect(results, everyElement(isA<Ok<void>>()));
      expect(f.store.snapshot.persons.map((p) => p.id).toList().sublist(25), equals([newPersonId, newPerson2Id]));
    });

    test('AC#3 một lệnh Err trong nhóm cùng lúc không làm hỏng các lệnh còn lại', () async {
      final f = await open();
      const ok1 = Person(id: newPersonId, fullName: 'A');
      const bad = Person(id: newPerson2Id, fullName: 'B', fatherId: missingId);

      final results = await Future.wait<Result<void>>([
        f.persons.save(ok1),
        f.persons.save(bad),
        f.reminders.save(_rA),
      ]);

      expect(results[0], isA<Ok<void>>());
      expect(results[1], isErrUnknown());
      expect(results[2], isA<Ok<void>>());
      expect(f.store.snapshot.personById(newPerson2Id), isNull);
      expect(f.store.snapshot.personById(newPersonId), ok1);
    });
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// CRUD / export / replaceAll: hành vi nghiệp vụ của 6 repository (không đổi so với CP1)
// ─────────────────────────────────────────────────────────────────────────────

void _crud(_Open open) {
  group('FamilyRepository: snapshot, export, replaceAll', () {
    test('AC#3 AC#5 snapshot có 25 người và == sampleFamily(); exportSnapshot() == snapshot()', () async {
      final f = await open();

      expect(f.family.snapshot().persons, hasLength(25));
      expect(f.family.snapshot(), equals(_sample));
      expect(await f.family.exportSnapshot(), equals(f.family.snapshot()));
    });

    test('AC#3 replaceAll hợp lệ → Ok; snapshot()/export/stream thấy bản mới; nhắc không bị đổi', () async {
      final f = await open();
      okValue(await f.reminders.save(_rA));
      final next = _snapWithHometown(_sample, 'Huế');

      final seen = await _snapshotsAround(f, () async {
        expect(await f.family.replaceAll(next), isA<Ok<void>>());
      });

      expect(f.family.snapshot(), equals(next));
      expect(seen, equals([_sample, next]));
      expect(f.store.reminders, equals([_rA]));
    });

    test('AC#3 replaceAll snapshot rỗng (chỉ household + nếp nhà) → Ok', () async {
      final f = await open();
      final empty = FamilySnapshot(
        household: _sample.household,
        persons: const [],
        marriages: const [],
        deathDates: const [],
        dateSources: const [],
        recordings: const [],
        familyRules: _sample.familyRules,
        customRules: const [],
      );

      expect(await f.family.replaceAll(empty), isA<Ok<void>>());
      expect(f.family.snapshot(), equals(empty));
      expect(f.family.snapshot().persons, isEmpty);
    });
  });

  group('PersonRepository', () {
    test('AC#2 all()/byId()', () async {
      final f = await open();

      expect(okValue(await f.persons.all()), equals(_sample.persons));
      expect(okValue(await f.persons.byId(khangId)), equals(_sample.personById(khangId)));
      expect(okValue(await f.persons.byId(missingId)), isNull);
    });

    test('AC#2 save người mới → thêm cuối; save người đã có → thay tại chỗ giữ thứ tự; stream phát',
        () async {
      final f = await open();
      const added = Person(id: newPersonId, fullName: 'Người mới', fatherId: minhId, motherId: lanId);
      final probe = StreamProbe(f.persons.watchAll());
      final updated = _sample.personById(hoaId)!.copyWith(hometown: 'Thái Bình');

      expect(await f.persons.save(added), isA<Ok<void>>());
      expect(await f.persons.save(updated), isA<Ok<void>>());
      await f.store.dispose();
      await probe.done;

      final all = probe.values.last;
      expect(all, hasLength(26));
      expect(all.last, added);
      expect(all.indexWhere((p) => p.id == hoaId), _sample.persons.indexWhere((p) => p.id == hoaId));
      expect(all.firstWhere((p) => p.id == hoaId), updated);
      expect(probe.values, hasLength(3));
    });

    test('AC#2 watchById phát người hiện tại (hoặc null) rồi bản cập nhật', () async {
      final f = await open();
      final present = StreamProbe(f.persons.watchById(hoaId));
      final absent = StreamProbe(f.persons.watchById(missingId));
      final updated = _sample.personById(hoaId)!.copyWith(biography: 'Bà nội');

      okValue(await f.persons.save(updated));
      await f.store.dispose();
      await present.done;
      await absent.done;

      expect(present.values, equals([_sample.personById(hoaId), updated]));
      expect(absent.values.first, isNull);
    });

    test('AC#2 delete id vắng → Ok, không phát, không gọi media', () async {
      final f = await open();

      final seen = await _snapshotsAround(f, () async {
        expect(await f.persons.delete(missingId), isA<Ok<void>>());
      });

      expect(seen, equals([_sample]));
      expect(f.media.deleteCalls, isEmpty);
    });

    test('AC#2 AC#4 delete cascade: con mất liên kết cha/mẹ, xóa hôn nhân/ngày mất/nguồn/ghi âm liên quan; '
        'tệp ghi âm bị xóa', () async {
      final f = await open();

      expect(await f.persons.delete(khangId), isA<Ok<void>>());

      final s = f.store.snapshot;
      expect(s.personById(khangId), isNull);
      expect(s.persons, hasLength(24));
      for (final childId in [minhId, hanhId, namId]) {
        expect(s.personById(childId)!.fatherId, isNull, reason: 'con mất liên kết cha');
        expect(s.personById(childId)!.motherId, hoaId, reason: 'mẹ giữ nguyên');
      }
      expect(s.marriages.any((m) => m.personAId == khangId || m.personBId == khangId), isFalse);
      expect(s.deathDates.any((d) => d.personId == khangId), isFalse);
      expect(s.recordings, isEmpty);
      expect(s.dateSources, equals(_sample.dateSources));
      expect(f.media.deleteCalls, equals([_sampleRec.filePath]));
    });

    test('AC#2 hôn nhân: save mới thêm cuối, save cũ thay tại chỗ; delete id vắng Ok không phát; delete có thật xóa',
        () async {
      final f = await open();
      final probe = StreamProbe(f.persons.watchMarriages());
      const added = Marriage(id: _marriageNewId, personAId: minhId, personBId: hanhId, orderIndex: 2);
      final changed = _sample.marriages.first.copyWith(orderIndex: 5);

      expect(await f.persons.saveMarriage(added), isA<Ok<void>>());
      expect(await f.persons.saveMarriage(changed), isA<Ok<void>>());
      expect(await f.persons.deleteMarriage(missingId), isA<Ok<void>>());
      expect(await f.persons.deleteMarriage(_marriageNewId), isA<Ok<void>>());
      await f.store.dispose();
      await probe.done;

      expect(probe.values, hasLength(4), reason: 'giá trị đầu + 3 thay đổi (id vắng không phát)');
      expect(probe.values[1].last, added);
      expect(probe.values[2].first, changed);
      expect(probe.values.last, equals([changed, ..._sample.marriages.skip(1)]));
    });
  });

  group('DeathDateRepository', () {
    test('AC#2 byPerson: có → Ok(value); chưa có → Ok(null)', () async {
      final f = await open();

      expect(okValue(await f.deathDates.byPerson(khangId))!.personId, khangId);
      expect(okValue(await f.deathDates.byPerson(minhId)), isNull);
    });

    test('AC#2 save người chưa có thêm cuối; người đã có thay tại chỗ; delete id vắng Ok không phát', () async {
      final f = await open();
      final probe = StreamProbe(f.deathDates.watchAll());
      const added = DeathDate(personId: minhId, estimatedYear: 2030, status: DateStatus.estimated);
      final changed = _sample.deathDates.first.copyWith(estimatedYear: 1969);

      expect(await f.deathDates.save(added), isA<Ok<void>>());
      expect(await f.deathDates.save(changed), isA<Ok<void>>());
      expect(await f.deathDates.delete(missingId), isA<Ok<void>>());
      expect(await f.deathDates.delete(minhId), isA<Ok<void>>());
      await f.store.dispose();
      await probe.done;

      expect(probe.values, hasLength(4));
      expect(probe.values[1].last, added);
      expect(probe.values[2].first, changed);
      expect(probe.values.last, equals([changed, ..._sample.deathDates.skip(1)]));
    });

    test('AC#2 watchByPerson phát giá trị hiện tại rồi bản mới; nguồn ngày mất: lọc theo người, upsert, xóa',
        () async {
      final f = await open();
      final death = StreamProbe(f.deathDates.watchByPerson(minhId));
      final sources = StreamProbe(f.deathDates.watchSources(dinhId));
      const added = DeathDate(personId: minhId, estimatedYear: 2030);
      const newSource = DateSource(id: _sourceNewId, personId: dinhId, kind: DateSourceKind.document);

      okValue(await f.deathDates.save(added));
      okValue(await f.deathDates.saveSource(newSource));
      expect(await f.deathDates.deleteSource(missingId), isA<Ok<void>>());
      okValue(await f.deathDates.deleteSource(newSource.id));
      await f.store.dispose();
      await death.done;
      await sources.done;

      expect(death.values.first, isNull);
      expect(death.values.last, added);
      // watchSources phát lại sau MỌI thay đổi snapshot: [đầu, sau save ngày mất, sau saveSource, sau deleteSource].
      expect(sources.values, hasLength(4));
      expect(sources.values.first, hasLength(2));
      expect(sources.values[2], hasLength(3));
      expect(sources.values[2].last, newSource);
      expect(sources.values.last, hasLength(2));
    });
  });

  group('RecordingRepository', () {
    test('AC#2 byId; save mới thêm cuối; save cũ thay tại chỗ; watchBySubject lọc theo người được kể', () async {
      final f = await open();
      final bySubject = StreamProbe(f.recordings.watchBySubject(lanId));
      final all = StreamProbe(f.recordings.watchAll());
      final added = _rec(_recAId, teller: minhId, subject: lanId, path: 'media/a.m4a');
      final changed = _sampleRec.copyWith(durationSeconds: 999);

      expect(okValue(await f.recordings.byId(_sampleRec.id)), equals(_sampleRec));
      expect(okValue(await f.recordings.byId(missingId)), isNull);
      expect(await f.recordings.save(added), isA<Ok<void>>());
      expect(await f.recordings.save(changed), isA<Ok<void>>());
      await f.store.dispose();
      await bySubject.done;
      await all.done;

      expect(bySubject.values.first, isEmpty);
      expect(bySubject.values.last, equals([added]));
      expect(all.values.last, equals([changed, added]));
    });

    test('AC#2 delete id vắng → Ok, không phát, không gọi media; delete có thật → bản ghi mất, tệp bị xóa',
        () async {
      final f = await open();

      final seen = await _snapshotsAround(f, () async {
        expect(await f.recordings.delete(missingId), isA<Ok<void>>());
      });

      expect(seen, equals([_sample]));
      expect(f.media.deleteCalls, isEmpty);
    });

    test('AC#4 delete bản ghi mẫu → bản ghi mất và tệp media của nó bị yêu cầu xóa đúng 1 lần', () async {
      final f = await open();

      expect(await f.recordings.delete(_sampleRec.id), isA<Ok<void>>());

      expect(okValue(await f.recordings.byId(_sampleRec.id)), isNull);
      expect(f.media.deleteCalls, equals([_sampleRec.filePath]));
    });
  });

  group('FamilyRulesRepository', () {
    test('AC#2 household/rules đọc; saveHousehold/saveRules đổi và phát', () async {
      final f = await open();
      final household = StreamProbe(f.rules.watchHousehold());
      final rules = StreamProbe(f.rules.watchRules());
      final newRules = _sample.familyRules.copyWith(reminderHour: 9);

      expect(okValue(await f.rules.household()), equals(_sample.household));
      expect(okValue(await f.rules.rules()), equals(_sample.familyRules));
      expect(await f.rules.saveHousehold(_sample.household.copyWith(name: 'Nhà mới')), isA<Ok<void>>());
      expect(await f.rules.saveRules(newRules), isA<Ok<void>>());
      await f.store.dispose();
      await household.done;
      await rules.done;

      expect(household.values.last.name, 'Nhà mới');
      expect(rules.values.last, newRules);
      expect(okValue(await f.rules.rules()), newRules);
    });

    test('AC#2 quy ước riêng: save mới thêm cuối, save cũ thay tại chỗ, delete id vắng Ok không phát, delete có thật xóa',
        () async {
      final f = await open();
      final probe = StreamProbe(f.rules.watchCustomRules());
      final added = CustomRule(id: _ruleNewId, householdId: _sample.household.id, title: 'Mới', body: 'b');
      final changed = _sample.customRules.first.copyWith(title: 'Đổi tên');

      expect(await f.rules.saveCustomRule(added), isA<Ok<void>>());
      expect(await f.rules.saveCustomRule(changed), isA<Ok<void>>());
      expect(await f.rules.deleteCustomRule(missingId), isA<Ok<void>>());
      expect(await f.rules.deleteCustomRule(_ruleNewId), isA<Ok<void>>());
      await f.store.dispose();
      await probe.done;

      expect(probe.values, hasLength(4));
      expect(probe.values[1].last, added);
      expect(probe.values[2].first, changed);
      expect(probe.values.last, equals([changed]));
    });
  });

  group('ReminderRepository', () {
    test('AC#2 mặc định chưa có nhắc; save mới thêm cuối; save cũ thay tại chỗ; delete id vắng Ok không phát; delete xóa',
        () async {
      final f = await open();
      final probe = StreamProbe(f.reminders.watchAll());
      final changed = _rA.copyWith(offsetDays: -1);

      expect(okValue(await f.reminders.all()), isEmpty);
      expect(await f.reminders.save(_rA), isA<Ok<void>>());
      expect(await f.reminders.save(_rB), isA<Ok<void>>());
      expect(await f.reminders.save(changed), isA<Ok<void>>());
      expect(await f.reminders.delete(missingId), isA<Ok<void>>());
      expect(await f.reminders.delete(_rB.id), isA<Ok<void>>());
      await f.store.dispose();
      await probe.done;

      expect(
        probe.values,
        equals([
          <StoredReminder>[],
          [_rA],
          [_rA, _rB],
          [changed, _rB],
          [changed],
        ]),
      );
    });

    test('AC#2 AC#3 replaceAll hợp lệ thay toàn bộ; id trùng → Err, dữ liệu cũ nguyên; không đổi FamilySnapshot',
        () async {
      final f = await open();
      final snapshotBefore = f.store.snapshot;

      expect(await f.reminders.replaceAll([_rA, _rB]), isA<Ok<void>>());
      expect(await f.reminders.replaceAll([_rC, _rC]), isErrUnknown());

      expect(f.store.reminders, equals([_rA, _rB]));
      expect(f.store.snapshot, equals(snapshotBefore));
    });

    test('AC#2 nhắc nạp sẵn mỗi store mới là rỗng và store khác nhau không dùng chung dữ liệu', () async {
      final f = await open();
      final g = await open();

      okValue(await f.reminders.save(_rA));

      expect(okValue(await g.reminders.all()), isEmpty);
    });
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// Fix loop M2 · FIND-M2-01: replaceAll với đối số IDENTICAL với trạng thái hiện hành
// ─────────────────────────────────────────────────────────────────────────────
//
// Hành vi CP1 (git show HEAD:Code/app/lib/data/family_repository.dart + reminder_repository.dart):
//   FamilyRepository.replaceAll(s)   = _store.update((_) => s)          → luôn kiểm toàn vẹn rồi PHÁT
//   ReminderRepository.replaceAll(r) = _store.updateReminders((_) => r) → luôn sao chép, kiểm id, PHÁT
// kể cả khi `s`/`r` chính là đối tượng đang giữ trong store. `FamilyStore.commit` KHÔNG phát khi
// identical (đã khóa ở in_memory_family_store_commit_test.dart, D3-03) nên hai replaceAll của repository
// phải tự bảo toàn hành vi CP1 ở tầng repository. Các ca dưới đây ĐỎ trước khi sửa mã (RED có chủ đích).

void _fixLoopReplaceAllIdentical(_Open open) {
  group('FIND-M2-01 replaceAll(identical) phát đúng MỘT lần như CP1', () {
    test('FIND-M2-01 reminders.replaceAll(store.reminders) → Ok, watchAll phát đúng một lần nữa, dữ liệu nguyên',
        () async {
      final f = await open();
      okValue(await f.reminders.save(_rA));
      final probe = StreamProbe(f.reminders.watchAll());

      expect(await f.reminders.replaceAll(f.store.reminders), isA<Ok<void>>());
      await f.store.dispose();
      await probe.done;

      expect(
        probe.values,
        equals([
          [_rA],
          [_rA],
        ]),
        reason: 'CP1 updateReminders((_) => rs) phát một lần dù rs là danh sách hiện hành',
      );
      expect(f.store.reminders, equals([_rA]));
    });

    test('FIND-M2-01 reminders.replaceAll(okValue(await all())) (danh sách identical) → phát đúng một lần',
        () async {
      final f = await open();
      okValue(await f.reminders.save(_rA));
      okValue(await f.reminders.save(_rB));
      final current = okValue(await f.reminders.all());
      final probe = StreamProbe(f.reminders.watchAll());

      expect(await f.reminders.replaceAll(current), isA<Ok<void>>());
      await f.store.dispose();
      await probe.done;

      expect(
        probe.values,
        equals([
          [_rA, _rB],
          [_rA, _rB],
        ]),
      );
    });

    test('FIND-M2-01 reminders.replaceAll(identical) trên danh sách RỖNG cũng phát một lần', () async {
      final f = await open();
      final probe = StreamProbe(f.reminders.watchAll());

      expect(await f.reminders.replaceAll(f.store.reminders), isA<Ok<void>>());
      await f.store.dispose();
      await probe.done;

      expect(probe.values, equals([<StoredReminder>[], <StoredReminder>[]]));
    });

    test('FIND-M2-01 reminders.replaceAll(identical) không phát snapshot; rồi id trùng vẫn bị từ chối, nhắc nguyên',
        () async {
      final f = await open();
      okValue(await f.reminders.save(_rA));
      final snapshots = StreamProbe(f.family.watch());

      expect(await f.reminders.replaceAll(f.store.reminders), isA<Ok<void>>());
      expect(await f.reminders.replaceAll([_rC, _rC]), isErrUnknown());
      await f.store.dispose();
      await snapshots.done;

      expect(snapshots.values, equals([_sample]), reason: 'chỉ đổi nhắc → không phát snapshot');
      expect(f.store.reminders, equals([_rA]));
    });

    test('FIND-M2-01 family.replaceAll(store.snapshot) (chính snapshot hiện hành) → Ok, watch() phát đúng một lần nữa',
        () async {
      final f = await open();
      final current = f.store.snapshot;
      final snapshots = StreamProbe(f.family.watch());
      final reminders = StreamProbe(f.reminders.watchAll());

      expect(await f.family.replaceAll(current), isA<Ok<void>>());
      await f.store.dispose();
      await snapshots.done;
      await reminders.done;

      expect(snapshots.values, equals([_sample, _sample]), reason: 'CP1 update((_) => s) phát một lần');
      expect(reminders.values, equals([<StoredReminder>[]]), reason: 'replaceAll snapshot không đụng nhắc');
      expect(f.family.snapshot(), equals(_sample));
    });

    test('FIND-M2-01 family.replaceAll(f.family.snapshot()) và exportSnapshot() → mỗi lần phát đúng một lần',
        () async {
      final f = await open();
      final snapshots = StreamProbe(f.family.watch());

      expect(await f.family.replaceAll(f.family.snapshot()), isA<Ok<void>>());
      expect(await f.family.replaceAll(await f.family.exportSnapshot()), isA<Ok<void>>());
      await f.store.dispose();
      await snapshots.done;

      expect(snapshots.values, equals([_sample, _sample, _sample]));
    });
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// Bất biến dữ liệu vào/ra
// ─────────────────────────────────────────────────────────────────────────────

void _immutability(_Open open) {
  group('bất biến đầu vào/đầu ra', () {
    test('AC#2 replaceAll nhận List thay đổi được: sửa List gốc sau khi gọi không đổi store', () async {
      final f = await open();
      final input = <StoredReminder>[_rA, _rB];

      okValue(await f.reminders.replaceAll(input));
      input
        ..clear()
        ..add(_rC);

      expect(f.store.reminders, equals([_rA, _rB]));
    });

    test('AC#2 store.reminders và snapshot.persons chỉ đọc', () async {
      final f = await open();
      okValue(await f.reminders.save(_rA));

      expect(() => f.store.reminders.add(_rB), throwsUnsupportedError);
      expect(() => f.store.reminders.clear(), throwsUnsupportedError);
      expect(() => f.store.snapshot.persons.add(_sample.persons.first), throwsUnsupportedError);
      expect(() => f.store.snapshot.persons.clear(), throwsUnsupportedError);
    });

    test('AC#4 pendingMediaDeletions là bản sao chỉ đọc: sửa không ảnh hưởng đặt chỗ thật', () async {
      final f = await open();
      final blocked = await _startBlockedPersonDelete(f);
      final view = f.store.pendingMediaDeletions;

      expect(() => view.add('media/hack.jpg'), throwsUnsupportedError);
      expect(() => view.clear(), throwsUnsupportedError);
      expect(f.store.pendingMediaDeletions, equals({blocked.path}));

      blocked.gate.release();
      await blocked.deleting;
      expect(f.store.pendingMediaDeletions, isEmpty);
      expect(view, equals({blocked.path}), reason: 'bản chụp không đổi theo đặt chỗ');
    });

    test('AC#3 Err do vi phạm không làm lộ trạng thái dở dang: snapshot()/export vẫn là bản cũ', () async {
      final f = await open();

      okValue(await f.persons.save(_withPhoto(f.store.snapshot, khangId, 'media/a.jpg')));
      final good = f.family.snapshot();
      expect(await f.persons.save(_withPhoto(f.store.snapshot, khangId, '../x')), isErrUnknown());

      expect(f.family.snapshot(), equals(good));
      expect(await f.family.exportSnapshot(), equals(good));
    });
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// Thời điểm áp dụng ĐỒNG BỘ (chỉ store đồng bộ; plan §9.2, AC-M2-06 "thời điểm áp dụng đồng bộ")
// ─────────────────────────────────────────────────────────────────────────────

void _synchronousApplication(_Open open) {
  group('áp dụng đồng bộ ngay lúc gọi (trước await đầu tiên của repository)', () {
    final cases = <String, ({
      Future<Result<void>> Function(FamilyStoreFixture f) call,
      void Function(FamilyStoreFixture f) expectApplied,
    })>{
      'Person.save': (
        call: (f) => f.persons.save(const Person(id: newPersonId, fullName: 'Mới')),
        expectApplied: (f) => expect(f.store.snapshot.personById(newPersonId), isNotNull),
      ),
      'PersonRepository.saveMarriage': (
        call: (f) => f.persons.saveMarriage(
          const Marriage(id: _marriageNewId, personAId: minhId, personBId: hanhId, orderIndex: 2),
        ),
        expectApplied: (f) => expect(
          f.store.snapshot.marriages.any((m) => m.id == _marriageNewId),
          isTrue,
        ),
      ),
      'PersonRepository.deleteMarriage': (
        call: (f) => f.persons.deleteMarriage(_sample.marriages.first.id),
        expectApplied: (f) => expect(
          f.store.snapshot.marriages.any((m) => m.id == _sample.marriages.first.id),
          isFalse,
        ),
      ),
      'DeathDate.save': (
        call: (f) => f.deathDates.save(const DeathDate(personId: minhId)),
        expectApplied: (f) => expect(
          f.store.snapshot.deathDates.any((d) => d.personId == minhId),
          isTrue,
        ),
      ),
      'DeathDate.delete': (
        call: (f) => f.deathDates.delete(khangId),
        expectApplied: (f) => expect(
          f.store.snapshot.deathDates.any((d) => d.personId == khangId),
          isFalse,
        ),
      ),
      'DeathDate.saveSource': (
        call: (f) => f.deathDates.saveSource(
          const DateSource(id: _sourceNewId, personId: dinhId, kind: DateSourceKind.oral),
        ),
        expectApplied: (f) => expect(
          f.store.snapshot.dateSources.any((d) => d.id == _sourceNewId),
          isTrue,
        ),
      ),
      'DeathDate.deleteSource': (
        call: (f) => f.deathDates.deleteSource(_sample.dateSources.first.id),
        expectApplied: (f) => expect(
          f.store.snapshot.dateSources.any((d) => d.id == _sample.dateSources.first.id),
          isFalse,
        ),
      ),
      'Recording.save': (
        call: (f) => f.recordings.save(_sampleRec.copyWith(durationSeconds: 7)),
        expectApplied: (f) => expect(f.store.snapshot.recordings.single.durationSeconds, 7),
      ),
      'Recording.delete': (
        call: (f) => f.recordings.delete(_sampleRec.id),
        expectApplied: (f) => expect(f.store.snapshot.recordings, isEmpty),
      ),
      'FamilyRules.saveHousehold': (
        call: (f) => f.rules.saveHousehold(_sample.household.copyWith(name: 'Đồng bộ')),
        expectApplied: (f) => expect(f.store.snapshot.household.name, 'Đồng bộ'),
      ),
      'FamilyRules.saveRules': (
        call: (f) => f.rules.saveRules(_sample.familyRules.copyWith(reminderHour: 11)),
        expectApplied: (f) => expect(f.store.snapshot.familyRules.reminderHour, 11),
      ),
      'FamilyRules.saveCustomRule': (
        call: (f) => f.rules.saveCustomRule(
          CustomRule(id: _ruleNewId, householdId: _sample.household.id, title: 't', body: 'b'),
        ),
        expectApplied: (f) => expect(
          f.store.snapshot.customRules.any((c) => c.id == _ruleNewId),
          isTrue,
        ),
      ),
      'FamilyRules.deleteCustomRule': (
        call: (f) => f.rules.deleteCustomRule(_sample.customRules.first.id),
        expectApplied: (f) => expect(f.store.snapshot.customRules, isEmpty),
      ),
      'Reminder.save': (
        call: (f) => f.reminders.save(_rA),
        expectApplied: (f) => expect(f.store.reminders, equals([_rA])),
      ),
      'Reminder.replaceAll': (
        call: (f) => f.reminders.replaceAll([_rA, _rB]),
        expectApplied: (f) => expect(f.store.reminders, equals([_rA, _rB])),
      ),
      'FamilyRepository.replaceAll': (
        call: (f) => f.family.replaceAll(_snapWithHometown(_sample, 'Đồng bộ')),
        expectApplied: (f) => expect(f.store.snapshot, equals(_snapWithHometown(_sample, 'Đồng bộ'))),
      ),
      'Person.delete (commit ngay, đặt chỗ ngay)': (
        call: (f) => f.persons.delete(khangId),
        expectApplied: (f) => expect(f.store.snapshot.personById(khangId), isNull),
      ),
    };

    cases.forEach((name, c) {
      test('AC-M2-06 $name: sau lời gọi (chưa await) store đã đổi; Future trả về hoàn tất Ok', () async {
        final f = await open();

        final future = c.call(f);
        c.expectApplied(f);

        expect(await future, isA<Ok<void>>());
      });
    });

    test('AC-M2-06 Person.delete: đặt chỗ + gọi media.delete NGAY trong cùng lượt đồng bộ (không khe await)',
        () async {
      final f = await open();
      final p = await f.newFile('jpg');
      okValue(await f.persons.save(_withPhoto(f.store.snapshot, minhId, p)));
      final gate = f.media.gate(p);

      final deleting = f.persons.delete(minhId);

      expect(f.store.snapshot.personById(minhId), isNull);
      expect(f.store.pendingMediaDeletions, equals({p}), reason: 'đặt chỗ đồng bộ sau commit');
      expect(f.media.deleteCalls, equals([p]), reason: 'delete đã được gọi trong lượt đồng bộ');
      await expectLater(
        f.store.commit(_snap((s) => _snapWithPhoto(s, lanId, p))),
        completion(isErrUnknown()),
        reason: 'ghi tham chiếu p ngay sau lời gọi bị từ chối',
      );

      gate.release();
      expect(await deleting, isA<Ok<void>>());
    });

    test('AC-M2-06 Recording.delete: đặt chỗ + gọi media.delete NGAY trong cùng lượt đồng bộ', () async {
      final f = await open();
      final p = await f.newFile('m4a');
      okValue(await f.recordings.save(_rec(_recAId, teller: minhId, subject: lanId, path: p)));
      final gate = f.media.gate(p);

      final deleting = f.recordings.delete(_recAId);

      expect(f.store.snapshot.recordings.any((r) => r.id == _recAId), isFalse);
      expect(f.store.pendingMediaDeletions, equals({p}));
      expect(f.media.deleteCalls, equals([p]));

      gate.release();
      expect(await deleting, isA<Ok<void>>());
    });

    test('AC-M2-06 ghi liên tiếp không await: thứ tự áp dụng đúng thứ tự gọi, không mất cập nhật', () async {
      final f = await open();

      final a = f.persons.save(const Person(id: newPersonId, fullName: 'A'));
      final b = f.persons.save(const Person(id: newPerson2Id, fullName: 'B'));
      final c = f.reminders.save(_rA);

      expect(f.store.snapshot.persons.map((p) => p.id).toList().sublist(25), equals([newPersonId, newPerson2Id]));
      expect(f.store.reminders, equals([_rA]));
      expect(await Future.wait([a, b, c]), everyElement(isA<Ok<void>>()));
    });
  });
}
