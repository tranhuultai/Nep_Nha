import 'dart:async';

import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'media_storage.dart';
import 'reminder_repository.dart';

part 'family_repository.g.dart';

/// Kho dữ liệu gia đình trong bộ nhớ, dùng chung cho mọi repository in-memory.
///
/// Giữ [FamilySnapshot] và danh sách [StoredReminder]. Mọi thay đổi nguyên tử:
/// tính bản mới đầy đủ, kiểm toàn vẹn, rồi mới gán và phát cho người nghe.
final class InMemoryFamilyStore {
  InMemoryFamilyStore({
    FamilySnapshot? initial,
    List<StoredReminder> reminders = const [],
  }) : _snapshot = initial ?? sampleFamily(),
       _reminders = List.unmodifiable(reminders);

  FamilySnapshot _snapshot;
  List<StoredReminder> _reminders;
  bool _disposed = false;
  bool _inCallback = false;
  final Set<String> _pendingDeletions = {};
  final _snapshotChanges = StreamController<FamilySnapshot>.broadcast();
  final _reminderChanges = StreamController<List<StoredReminder>>.broadcast();

  /// Snapshot hiện tại.
  FamilySnapshot get snapshot => _snapshot;

  /// Danh sách nhắc hiện tại (chỉ đọc).
  List<StoredReminder> get reminders => _reminders;

  /// Các path media đang được [cleanUpUnreferencedMedia] xóa (bản sao chỉ đọc).
  Set<String> get pendingMediaDeletions =>
      Set.unmodifiable({..._pendingDeletions});

  /// Áp [change] lên snapshot hiện tại; bản mới vi phạm toàn vẹn hoặc tham
  /// chiếu tệp media đang được xóa → `Err`, dữ liệu cũ giữ nguyên và không phát
  /// gì. [change] trả `null` = không đổi. Sau [dispose] (kể cả dispose trong
  /// [change]) → `Err`. Ghi lồng trong [change] → `Err`, không chạy.
  Result<void> update(FamilySnapshot? Function(FamilySnapshot current) change) {
    if (_disposed) return const Err(Unknown(_disposedMessage));
    if (_inCallback) return const Err(Unknown(_nestedWriteMessage));
    try {
      final FamilySnapshot? next;
      _inCallback = true;
      try {
        next = change(_snapshot);
      } finally {
        _inCallback = false;
      }
      if (_disposed) return const Err(Unknown(_disposedMessage));
      if (next == null) return const Ok(null);
      final problem = integrityProblem(next);
      if (problem != null) return Err(Unknown(problem));
      if (_pendingDeletions.isNotEmpty) {
        for (final path in _mediaPathsOf(next)) {
          if (_pendingDeletions.contains(path)) {
            return Err(Unknown('Tệp media đang được xóa: $path'));
          }
        }
      }
      _snapshot = next;
      _snapshotChanges.add(next);
      return const Ok(null);
    } catch (e) {
      return Err(Unknown(e));
    }
  }

  /// Thay danh sách nhắc; id trùng → `Err`, dữ liệu cũ giữ nguyên.
  /// Kết quả của [change] được sao chép đúng một lần; kiểm và commit trên bản
  /// sao. Sau [dispose] (kể cả dispose trong [change] hoặc lúc sao chép) →
  /// `Err`. Ghi lồng trong [change] hoặc lúc sao chép → `Err`, không chạy.
  Result<void> updateReminders(
    List<StoredReminder> Function(List<StoredReminder> current) change,
  ) {
    if (_disposed) return const Err(Unknown(_disposedMessage));
    if (_inCallback) return const Err(Unknown(_nestedWriteMessage));
    try {
      final copy = <StoredReminder>[];
      _inCallback = true;
      try {
        final next = change(_reminders);
        for (final r in next) {
          copy.add(r);
        }
      } finally {
        _inCallback = false;
      }
      if (_disposed) return const Err(Unknown(_disposedMessage));
      final ids = <String>{};
      for (final r in copy) {
        if (!ids.add(r.id)) return Err(Unknown('Trùng id nhắc: ${r.id}'));
      }
      if (_disposed) return const Err(Unknown(_disposedMessage));
      _reminders = List.unmodifiable(copy);
      _reminderChanges.add(_reminders);
      return const Ok(null);
    } catch (e) {
      return Err(Unknown(e));
    }
  }

  /// Xóa các tệp trong [candidates] mà snapshot hiện tại không còn tham chiếu.
  ///
  /// [candidates] được duyệt một lần vào tập nội bộ TRƯỚC khi đọc snapshot
  /// (mã của caller chạy lúc duyệt không làm lệch phép tính). Sau đó đặt chỗ
  /// đồng bộ các path cần xóa (bỏ qua path đang do cleanup khác giữ); trong
  /// lúc đặt chỗ, mọi [update] tham chiếu path đó bị từ chối. Mỗi path nhả đặt
  /// chỗ ngay khi xóa xong (Ok/Err/ngoại lệ). Lỗi chuẩn bị →
  /// `Err(Unknown(cause))`, không xóa gì; lỗi xóa →
  /// `Err(Unknown(MediaCleanupIncomplete(...)))`. Sau [dispose] (kể cả dispose
  /// lúc duyệt [candidates]) → `Err`.
  Future<Result<void>> cleanUpUnreferencedMedia(
    MediaStorage media,
    Iterable<String> candidates,
  ) async {
    final toDelete = <String>[];
    try {
      if (_disposed) return const Err(Unknown(_disposedMessage));
      final wanted = <String>{};
      for (final c in candidates) {
        wanted.add(c);
      }
      if (_disposed) return const Err(Unknown(_disposedMessage));
      final inUse = _mediaPathsOf(_snapshot).toSet();
      for (final path in wanted) {
        if (!inUse.contains(path) && !_pendingDeletions.contains(path)) {
          toDelete.add(path);
        }
      }
    } catch (e) {
      return Err(Unknown(e));
    }
    _pendingDeletions.addAll(toDelete);

    final failed = <String>[];
    for (final path in toDelete) {
      try {
        if (await media.delete(path) is Err<void>) failed.add(path);
      } catch (_) {
        failed.add(path);
      } finally {
        _pendingDeletions.remove(path);
      }
    }
    if (failed.isEmpty) return const Ok(null);
    return Err(Unknown(MediaCleanupIncomplete(List.unmodifiable(failed))));
  }

  /// Stream phát `read()` ngay khi nghe, rồi mỗi lần snapshot đổi.
  Stream<T> watchSnapshot<T>(T Function(FamilySnapshot s) read) =>
      _watch(_snapshotChanges.stream, () => _snapshot, read);

  /// Stream phát danh sách nhắc ngay khi nghe, rồi mỗi lần đổi.
  Stream<List<StoredReminder>> watchReminders() =>
      _watch(_reminderChanges.stream, () => _reminders, (r) => r);

  Stream<T> _watch<S, T>(
    Stream<S> changes,
    S Function() current,
    T Function(S) read,
  ) => Stream.multi((controller) {
        controller.add(read(current()));
        final sub = changes.listen(
          (v) => controller.add(read(v)),
          onDone: controller.close,
        );
        controller.onCancel = sub.cancel;
      });

  /// Đóng các stream (gọi khi provider bị hủy); người nghe nhận done.
  /// Sau đó mọi ghi trả `Err`, đọc vẫn trả dữ liệu cuối. Gọi lại là no-op.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _snapshotChanges.close();
    await _reminderChanges.close();
  }
}

const _disposedMessage = 'InMemoryFamilyStore đã đóng';
const _nestedWriteMessage =
    'InMemoryFamilyStore: không ghi lồng trong callback';

/// Mọi đường dẫn media mà [s] tham chiếu (`Person.photoPath` khác null,
/// `Recording.filePath`).
Iterable<String> _mediaPathsOf(FamilySnapshot s) => [
  for (final p in s.persons) ?p.photoPath,
  for (final r in s.recordings) r.filePath,
];

/// Mô tả vi phạm toàn vẹn đầu tiên của [s], hoặc `null` nếu hợp lệ.
///
/// Kiểm id trùng trong từng bảng, mọi tham chiếu tới person/household
/// (household của snapshot là household duy nhất) và đường dẫn media
/// (`Person.photoPath` khác null, `Recording.filePath`) theo [isValidMediaPath].
String? integrityProblem(FamilySnapshot s) {
  String? duplicate(String table, Iterable<String> ids) {
    final seen = <String>{};
    for (final id in ids) {
      if (!seen.add(id)) return 'Trùng id trong $table: $id';
    }
    return null;
  }

  final dup =
      duplicate('person', s.persons.map((p) => p.id)) ??
      duplicate('marriage', s.marriages.map((m) => m.id)) ??
      duplicate('death_date', s.deathDates.map((d) => d.personId)) ??
      duplicate('date_source', s.dateSources.map((d) => d.id)) ??
      duplicate('recording', s.recordings.map((r) => r.id)) ??
      duplicate('custom_rule', s.customRules.map((c) => c.id));
  if (dup != null) return dup;

  final personIds = {for (final p in s.persons) p.id};
  String? missingPerson(String table, String field, String? id) =>
      id == null || personIds.contains(id)
      ? null
      : '$table.$field trỏ tới người không tồn tại: $id';

  for (final p in s.persons) {
    final e =
        missingPerson('person', 'fatherId', p.fatherId) ??
        missingPerson('person', 'motherId', p.motherId);
    if (e != null) return e;
    final photo = p.photoPath;
    if (photo != null && !isValidMediaPath(photo)) {
      return 'person.photoPath không hợp lệ: $photo';
    }
  }
  for (final m in s.marriages) {
    final e =
        missingPerson('marriage', 'personAId', m.personAId) ??
        missingPerson('marriage', 'personBId', m.personBId);
    if (e != null) return e;
  }
  for (final d in s.deathDates) {
    final e = missingPerson('death_date', 'personId', d.personId);
    if (e != null) return e;
  }
  for (final d in s.dateSources) {
    final e = missingPerson('date_source', 'personId', d.personId);
    if (e != null) return e;
  }
  for (final r in s.recordings) {
    final e =
        missingPerson('recording', 'tellerId', r.tellerId) ??
        missingPerson('recording', 'subjectId', r.subjectId);
    if (e != null) return e;
    if (!isValidMediaPath(r.filePath)) {
      return 'recording.filePath không hợp lệ: ${r.filePath}';
    }
  }
  final householdId = s.household.id;
  if (s.familyRules.householdId != householdId) {
    return 'family_rules.householdId khác household: '
        '${s.familyRules.householdId}';
  }
  for (final c in s.customRules) {
    if (c.householdId != householdId) {
      return 'custom_rule.householdId khác household: ${c.householdId}';
    }
  }
  return null;
}

/// Thay phần tử có cùng khóa với [item] tại chỗ, hoặc thêm cuối nếu chưa có.
List<T> upsertBy<T>(List<T> items, T item, Object Function(T) key) {
  final k = key(item);
  final index = items.indexWhere((e) => key(e) == k);
  if (index < 0) return [...items, item];
  return [...items]..[index] = item;
}

/// Kho dữ liệu gia đình: cài port [FamilyReader] của lõi và thao tác toàn bộ.
abstract interface class FamilyRepository implements FamilyReader {
  /// Snapshot hiện tại.
  @override
  FamilySnapshot snapshot();

  /// Phát snapshot hiện tại ngay khi nghe, rồi mỗi lần đổi.
  @override
  Stream<FamilySnapshot> watch();

  /// Snapshot để sao lưu/xuất tệp.
  Future<FamilySnapshot> exportSnapshot();

  /// Thay toàn bộ dữ liệu; vi phạm toàn vẹn → `Err`, dữ liệu cũ giữ nguyên.
  Future<Result<void>> replaceAll(FamilySnapshot s);
}

/// [FamilyRepository] trên [InMemoryFamilyStore].
final class InMemoryFamilyRepository implements FamilyRepository {
  InMemoryFamilyRepository(this._store);

  final InMemoryFamilyStore _store;

  @override
  FamilySnapshot snapshot() => _store.snapshot;

  @override
  Stream<FamilySnapshot> watch() => _store.watchSnapshot((s) => s);

  @override
  Future<FamilySnapshot> exportSnapshot() async => _store.snapshot;

  @override
  Future<Result<void>> replaceAll(FamilySnapshot s) async =>
      _store.update((_) => s);
}

/// Kho trong bộ nhớ dùng chung của mọi repository (checkpoint 1: nạp dữ liệu mẫu).
@Riverpod(keepAlive: true)
InMemoryFamilyStore inMemoryFamilyStore(Ref ref) {
  final store = InMemoryFamilyStore(initial: sampleFamily());
  ref.onDispose(store.dispose);
  return store;
}

/// Kho dữ liệu gia đình.
@Riverpod(keepAlive: true)
FamilyRepository familyRepository(Ref ref) =>
    InMemoryFamilyRepository(ref.watch(inMemoryFamilyStoreProvider));

/// Port [FamilyReader] cho lõi: cùng đối tượng với [familyRepositoryProvider].
@Riverpod(keepAlive: true)
FamilyReader familyReader(Ref ref) => ref.watch(familyRepositoryProvider);
