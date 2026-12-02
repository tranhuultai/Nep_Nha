import 'dart:async';

import 'package:nepnha/data/models/family_state.dart';
import 'package:nepnha/data/stores/family_integrity.dart';
import 'package:nepnha/data/stores/family_store.dart';
import 'package:nepnha/domain/entities/media_cleanup_incomplete.dart';
import 'package:nepnha/domain/entities/stored_reminder.dart';
import 'package:nepnha/domain/repositories/media_storage.dart';
import 'package:nepnha/domain/services/media_path_rules.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

/// Kho dữ liệu gia đình trong bộ nhớ, dùng chung cho mọi repository in-memory.
///
/// Giữ [FamilySnapshot] và danh sách [StoredReminder]. Mọi thay đổi nguyên tử:
/// tính bản mới đầy đủ, kiểm toàn vẹn, rồi mới gán và phát cho người nghe.
final class InMemoryFamilyStore implements FamilyStore {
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
  @override
  FamilySnapshot get snapshot => _snapshot;

  /// Danh sách nhắc hiện tại (chỉ đọc).
  @override
  List<StoredReminder> get reminders => _reminders;

  /// Các path media đang được [cleanUpUnreferencedMedia] xóa (bản sao chỉ đọc).
  @override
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
        for (final path in mediaPathsOf(next)) {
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

  /// Áp [change] lên trạng thái đã commit MỚI NHẤT, ĐỒNG BỘ ngay lúc gọi (giữ
  /// thời điểm áp dụng của CP1), rồi trả `Future` đã hoàn tất.
  ///
  /// Snapshot và danh sách nhắc đổi nguyên tử: bên nào không hợp lệ (toàn vẹn,
  /// tham chiếu path đang đặt chỗ xóa, id nhắc trùng) → `Err`, không áp bên nào
  /// và không phát gì. [change] trả `null` = không đổi. Chỉ luồng thật sự đổi
  /// mới phát: snapshot khi không `identical` với hiện tại, nhắc khi danh sách
  /// không `identical` với hiện tại (được sao chép đúng một lần). Sau
  /// [dispose] (kể cả dispose trong [change] hoặc lúc sao chép) → `Err`; ghi
  /// lồng → `Err`, không chạy; ngoại lệ → `Err(Unknown(cause))`.
  @override
  Future<Result<void>> commit(FamilyChange change) =>
      Future.value(_commitNow(change));

  Result<void> _commitNow(FamilyChange change) {
    if (_disposed) return const Err(Unknown(_disposedMessage));
    if (_inCallback) return const Err(Unknown(_nestedWriteMessage));
    try {
      final FamilyState? next;
      List<StoredReminder>? copy;
      _inCallback = true;
      try {
        next = change(FamilyState(_snapshot, _reminders));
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
      }
      if (copy != null) {
        final ids = <String>{};
        for (final r in copy) {
          if (!ids.add(r.id)) return Err(Unknown('Trùng id nhắc: ${r.id}'));
        }
      }

      // Cả hai bên đã hợp lệ: gán cache cả hai rồi mới phát.
      if (snapshotChanged) _snapshot = nextSnapshot;
      if (copy != null) _reminders = List.unmodifiable(copy);
      if (snapshotChanged) _snapshotChanges.add(_snapshot);
      if (copy != null) _reminderChanges.add(_reminders);
      return const Ok(null);
    } catch (e) {
      return Err(Unknown(e));
    }
  }

  /// [commit] rồi xóa các tệp mà trạng thái trước tham chiếu nhưng trạng thái
  /// sau không còn (`mediaPathsOf(trước) − mediaPathsOf(sau)`).
  ///
  /// Commit và đặt chỗ xóa cùng một lượt đồng bộ (không `await` giữa chúng), nên
  /// không có khe để ghi khác chen vào. [commit] lỗi → trả `Err`, không xóa gì.
  /// Lỗi xóa tệp → `Err(Unknown(MediaCleanupIncomplete(...)))`, bản ghi đã
  /// commit KHÔNG rollback. Dùng chung lõi dọn của [cleanUpUnreferencedMedia].
  @override
  Future<Result<void>> commitThenCleanUpMedia(
    FamilyChange change,
    MediaStorage media,
  ) async {
    final before = _snapshot;
    final result = _commitNow(change);
    if (result is Err<void>) return result;
    final List<String> candidates;
    try {
      candidates = mediaPathsOf(before).toList();
    } catch (e) {
      return Err(Unknown(e));
    }
    return cleanUpUnreferencedMedia(media, candidates);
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
  @override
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
      final inUse = mediaPathsOf(_snapshot).toSet();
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
  @override
  Stream<T> watchSnapshot<T>(T Function(FamilySnapshot s) read) =>
      _watch(_snapshotChanges.stream, () => _snapshot, read);

  /// Stream phát danh sách nhắc ngay khi nghe, rồi mỗi lần đổi.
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

  /// Đóng các stream (gọi khi provider bị hủy); người nghe nhận done.
  /// Sau đó mọi ghi trả `Err`, đọc vẫn trả dữ liệu cuối. Gọi lại là no-op.
  @override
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
