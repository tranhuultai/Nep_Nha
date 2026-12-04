import 'dart:async';

import 'package:nepnha/data/models/family_state.dart';
import 'package:nepnha/domain/entities/stored_reminder.dart';
import 'package:nepnha/domain/repositories/media_storage.dart';
import 'package:nepnha_core/nepnha_core.dart';

/// Cổng nội bộ của Data: kho trạng thái gia đình mà các `Store*Repository` dùng.
///
/// Cài đặt (bộ nhớ, và Drift ở CP2) phải giữ cùng cơ chế CP1: commit → gán
/// cache → phát; `Err` không phát; ghi lồng → `Err`; sau [dispose] ghi → `Err`.
abstract interface class FamilyStore {
  /// Snapshot đã commit (cache) — giữ `FamilyReader.snapshot()` đồng bộ.
  FamilySnapshot get snapshot;

  /// Danh sách nhắc đã commit (chỉ đọc).
  List<StoredReminder> get reminders;

  /// Các path media đang được dọn (bản sao chỉ đọc).
  Set<String> get pendingMediaDeletions;

  /// Stream phát `read()` ngay khi nghe, rồi mỗi lần snapshot đổi.
  Stream<T> watchSnapshot<T>(T Function(FamilySnapshot s) read);

  /// Stream phát danh sách nhắc ngay khi nghe, rồi mỗi lần đổi.
  Stream<List<StoredReminder>> watchReminders();

  /// Ghi tuần tự; [change] được đánh giá trên trạng thái đã commit MỚI NHẤT.
  /// Snapshot và nhắc đổi trong cùng một commit; bên nào không hợp lệ → `Err`,
  /// không áp bên nào, không phát gì.
  Future<Result<void>> commit(FamilyChange change);

  /// [commit] rồi đặt chỗ và xóa `mediaPathsOf(trước) − mediaPathsOf(sau)`;
  /// không có khe giữa commit và đặt chỗ. Lỗi dọn tệp →
  /// `Err(Unknown(MediaCleanupIncomplete))`, bản ghi không rollback.
  Future<Result<void>> commitThenCleanUpMedia(
    FamilyChange change,
    MediaStorage media,
  );

  /// Xóa các tệp trong [candidates] mà snapshot hiện tại không còn tham chiếu.
  Future<Result<void>> cleanUpUnreferencedMedia(
    MediaStorage media,
    Iterable<String> candidates,
  );

  /// Đóng stream; sau đó ghi → `Err`, đọc vẫn trả dữ liệu cuối. Gọi lại no-op.
  Future<void> dispose();
}
