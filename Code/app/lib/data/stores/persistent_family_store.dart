import 'dart:async';

import 'package:nepnha/data/datasources/local/family_local_data_source.dart';
import 'package:nepnha/data/mappers/family_change_set_mapper.dart';
import 'package:nepnha/data/models/family_change_set.dart';
import 'package:nepnha/data/models/family_state.dart';
import 'package:nepnha/data/stores/family_integrity.dart';
import 'package:nepnha/data/stores/family_store.dart';
import 'package:nepnha/domain/entities/media_cleanup_incomplete.dart';
import 'package:nepnha/domain/entities/stored_reminder.dart';
import 'package:nepnha/domain/repositories/media_storage.dart';
import 'package:nepnha/domain/services/media_path_rules.dart';
import 'package:nepnha_core/nepnha_core.dart';

/// Kho dữ liệu gia đình bền vững trên [FamilyLocalDataSource].
///
/// Cache trong bộ nhớ (nạp một lần lúc [open]) giữ `snapshot` đồng bộ. Mọi ghi
/// đi qua một hàng đợi tuần tự: chạy `change` (đồng bộ) trên trạng thái đã commit
/// mới nhất, kiểm toàn vẹn và đặt chỗ media, tính diff, `dataSource.apply(diff)`
/// (một giao dịch), rồi mới gán cache và phát stream. Lỗi ở bước nào → `Err`,
/// cache và DB nguyên, không phát.
final class PersistentFamilyStore implements FamilyStore {
  PersistentFamilyStore._(this._dataSource, FamilyState state)
    : _snapshot = state.snapshot,
      _reminders = List.unmodifiable(state.reminders);

  /// Nạp cache bằng `dataSource.loadAll()` và kiểm toàn vẹn dữ liệu nạp.
  ///
  /// Lỗi (nạp ném, chưa có household, dữ liệu vi phạm toàn vẹn) →
  /// `Err(Unknown)`, không ném, và KHÔNG đóng [dataSource] (người gọi sở hữu).
  /// Thành công: store sở hữu [dataSource]; [dispose] đóng nó đúng một lần.
  static Future<Result<PersistentFamilyStore>> open(
    FamilyLocalDataSource dataSource,
  ) async {
    try {
      final state = await dataSource.loadAll();
      final problem = integrityProblem(state.snapshot);
      if (problem != null) return Err(Unknown(problem));
      return Ok(PersistentFamilyStore._(dataSource, state));
    } catch (e) {
      return Err(Unknown(e));
    }
  }

  /// Seed [initial] khi [dataSource] trống hẳn (lần chạy đầu), trong MỘT giao dịch.
  ///
  /// [initial] vi phạm toàn vẹn → `Err`, không chạm DB. Đã có dữ liệu → `Ok`, không ghi.
  /// `loadAll` ném lỗi khác `FamilyDataEmpty` (DB hỏng/đã đóng) → `Err`, không ghi đè.
  /// Không ném và KHÔNG đóng [dataSource] (người gọi sở hữu).
  static Future<Result<void>> seedIfEmpty(
    FamilyLocalDataSource dataSource,
    FamilyState initial,
  ) async {
    try {
      final problem = integrityProblem(initial.snapshot);
      if (problem != null) return Err(Unknown(problem));
      try {
        await dataSource.loadAll();
        return const Ok(null);
      } on FamilyDataEmpty {
        // Trống hẳn: seed bên dưới.
      }
      await dataSource.apply(FamilyChangeSet.replaceAll(initial));
      return const Ok(null);
    } catch (e) {
      return Err(Unknown(e));
    }
  }

  final FamilyLocalDataSource _dataSource;
  FamilySnapshot _snapshot;
  List<StoredReminder> _reminders;
  bool _disposed = false;
  bool _inCallback = false;
  Future<void>? _disposeFuture;
  Future<void> _tail = Future<void>.value();
  final Set<String> _pendingDeletions = {};
  final _snapshotChanges = StreamController<FamilySnapshot>.broadcast();
  final _reminderChanges = StreamController<List<StoredReminder>>.broadcast();

  @override
  FamilySnapshot get snapshot => _snapshot;

  @override
  List<StoredReminder> get reminders => _reminders;

  @override
  Set<String> get pendingMediaDeletions =>
      Set.unmodifiable({..._pendingDeletions});

  /// Chạy [job] sau mọi việc đã xếp hàng trước đó (khóa ghi tuần tự).
  Future<T> _serial<T>(Future<T> Function() job) {
    final done = Completer<T>();
    final previous = _tail;
    _tail = done.future.then<void>((_) {}, onError: (_) {});
    previous.then((_) async {
      try {
        done.complete(await job());
      } catch (e, st) {
        done.completeError(e, st);
      }
    });
    return done.future;
  }

  @override
  Future<Result<void>> commit(FamilyChange change) {
    if (_disposed) return Future.value(const Err(Unknown(_disposedMessage)));
    if (_inCallback) {
      return Future.value(const Err(Unknown(_nestedWriteMessage)));
    }
    return _serial(() => _commitLocked(change));
  }

  /// Một commit, đã giữ khóa ghi. Không ném.
  Future<Result<void>> _commitLocked(FamilyChange change) async {
    if (_disposed) return const Err(Unknown(_disposedMessage));
    try {
      final before = FamilyState(_snapshot, _reminders);
      final FamilyState? next;
      List<StoredReminder>? copy;
      _inCallback = true;
      try {
        next = change(before);
        if (next != null && !identical(next.reminders, _reminders)) {
          copy = <StoredReminder>[];
          for (final r in next.reminders) {
            copy.add(r);
          }
        }
      } finally {
        _inCallback = false;
      }
      if (_disposed) return const Err(Unknown(_disposedMessage));
      if (next == null) return const Ok(null);

      final nextSnapshot = next.snapshot;
      final snapshotChanged = !identical(nextSnapshot, _snapshot);
      if (snapshotChanged) {
        final problem = integrityProblem(nextSnapshot);
        if (problem != null) return Err(Unknown(problem));
        if (_pendingDeletions.isNotEmpty) {
          for (final path in mediaPathsOf(nextSnapshot)) {
            if (_pendingDeletions.contains(path)) {
              return Err(Unknown('Tệp media đang được xóa: $path'));
            }
          }
        }
        // Xóa người xóa luôn nhắc của người đó (FK CASCADE của DB, Q2), kể cả khi
        // người bị xóa bởi replaceAll chứ không phải bởi repository.
        copy = _withoutRemovedPersonReminders(copy ?? _reminders, nextSnapshot) ?? copy;
      }
      if (copy != null) {
        final ids = <String>{};
        for (final r in copy) {
          if (!ids.add(r.id)) return Err(Unknown('Trùng id nhắc: ${r.id}'));
        }
      }

      final remindersChanged = copy != null;
      if (snapshotChanged || remindersChanged) {
        final nextState = FamilyState(nextSnapshot, copy ?? _reminders);
        final changes = diffFamilyState(before, nextState);
        if (!changes.isEmpty) await _dataSource.apply(changes);
      }

      // DB đã commit: gán cache cả hai bên rồi mới phát.
      if (snapshotChanged) _snapshot = nextSnapshot;
      if (copy != null) _reminders = List.unmodifiable(copy);
      if (snapshotChanged) _snapshotChanges.add(_snapshot);
      if (copy != null) _reminderChanges.add(_reminders);
      return const Ok(null);
    } catch (e) {
      return Err(Unknown(e));
    }
  }

  /// [reminders] bỏ các nhắc có `personId` của người có trong snapshot hiện tại
  /// nhưng không còn trong [next]; `null` nếu không có gì để bỏ.
  List<StoredReminder>? _withoutRemovedPersonReminders(
    List<StoredReminder> reminders,
    FamilySnapshot next,
  ) {
    if (!reminders.any((r) => r.personId != null)) return null;
    final kept = {for (final p in next.persons) p.id};
    final removed = <String>{
      for (final p in _snapshot.persons)
        if (!kept.contains(p.id)) p.id,
    };
    if (removed.isEmpty) return null;
    if (!reminders.any((r) => removed.contains(r.personId))) return null;
    return [
      for (final r in reminders)
        if (!removed.contains(r.personId)) r,
    ];
  }

  @override
  Future<Result<void>> commitThenCleanUpMedia(
    FamilyChange change,
    MediaStorage media,
  ) async {
    if (_disposed) return const Err(Unknown(_disposedMessage));
    if (_inCallback) return const Err(Unknown(_nestedWriteMessage));
    // Commit và đặt chỗ xóa trong CÙNG một lượt giữ khóa ghi; tệp xóa sau khi nhả khóa.
    final step = await _serial<_Reservation>(() async {
      final before = _snapshot;
      final result = await _commitLocked(change);
      if (result is Err<void>) return _Reservation(result, const []);
      try {
        return _Reservation(const Ok(null), _reserve(mediaPathsOf(before)));
      } catch (e) {
        return _Reservation(Err(Unknown(e)), const []);
      }
    });
    if (step.failure != null) return step.failure!;
    return _deleteReserved(media, step.paths);
  }

  @override
  Future<Result<void>> cleanUpUnreferencedMedia(
    MediaStorage media,
    Iterable<String> candidates,
  ) async {
    final step = await _serial<_Reservation>(() async {
      try {
        if (_disposed) return const _Reservation(Err(Unknown(_disposedMessage)), []);
        final wanted = <String>{};
        for (final c in candidates) {
          wanted.add(c);
        }
        if (_disposed) return const _Reservation(Err(Unknown(_disposedMessage)), []);
        return _Reservation(const Ok(null), _reserve(wanted));
      } catch (e) {
        return _Reservation(Err(Unknown(e)), const []);
      }
    });
    if (step.failure != null) return step.failure!;
    return _deleteReserved(media, step.paths);
  }

  /// Đặt chỗ (đồng bộ) các path trong [candidates] mà snapshot hiện tại không
  /// còn tham chiếu và chưa do cleanup khác giữ; trả danh sách path cần xóa.
  List<String> _reserve(Iterable<String> candidates) {
    final inUse = mediaPathsOf(_snapshot).toSet();
    final toDelete = <String>[];
    for (final path in candidates.toSet()) {
      if (!inUse.contains(path) && !_pendingDeletions.contains(path)) {
        toDelete.add(path);
      }
    }
    _pendingDeletions.addAll(toDelete);
    return toDelete;
  }

  /// Xóa tệp đã đặt chỗ (không giữ khóa ghi); mỗi path nhả chỗ ngay khi xóa xong.
  Future<Result<void>> _deleteReserved(
    MediaStorage media,
    List<String> toDelete,
  ) async {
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

  @override
  Stream<T> watchSnapshot<T>(T Function(FamilySnapshot s) read) =>
      _watch(_snapshotChanges.stream, () => _snapshot, read);

  @override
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

  /// Từ chối ghi mới ngay; chờ commit đang chạy xong (đã phát), commit xếp hàng
  /// chưa bắt đầu trả `Err`; rồi đóng stream và đóng data source đúng một lần.
  /// Gọi lại là no-op. Đọc sau đó vẫn trả dữ liệu cuối.
  @override
  Future<void> dispose() => _disposeFuture ??= _dispose();

  Future<void> _dispose() {
    _disposed = true;
    return _serial<void>(() async {
      try {
        await _snapshotChanges.close();
        await _reminderChanges.close();
      } finally {
        try {
          await _dataSource.close();
        } catch (_) {
          // Đóng lỗi không còn gì để khôi phục; dispose không ném.
        }
      }
    });
  }
}

/// Kết quả bước giữ khóa: thành công/thất bại và các path đã đặt chỗ cần xóa.
final class _Reservation {
  const _Reservation(this._result, this.paths);

  final Result<void> _result;
  final List<String> paths;

  /// `Err` nếu bước giữ khóa thất bại; `null` nếu thành công.
  Result<void>? get failure => _result is Err<void> ? _result : null;
}

const _disposedMessage = 'PersistentFamilyStore đã đóng';
const _nestedWriteMessage =
    'PersistentFamilyStore: không ghi lồng trong callback';
