import 'package:nepnha/domain/entities/media_cleanup_incomplete.dart';
import 'package:nepnha/domain/repositories/media_storage.dart';
import 'package:nepnha/domain/services/media_path_rules.dart';
import 'package:nepnha_core/nepnha_core.dart';

/// Xóa các tệp trong [candidates] mà snapshot [after] không còn tham chiếu
/// (đường dẫn media tính bằng `mediaPathsOf`); mỗi path gọi xóa tối đa một lần.
///
/// Thử xóa hết, không dừng ở lỗi đầu; `Err` hoặc ngoại lệ của [media] được gom
/// thành `Err(Unknown(MediaCleanupIncomplete(...)))`. Lỗi khi chuẩn bị (duyệt
/// [candidates]…) → `Err(Unknown(cause))`, không xóa gì.
///
/// Helper mức thấp theo snapshot cố định, không phối hợp với ghi đồng thời —
/// repository dùng `FamilyStore.commitThenCleanUpMedia`.
Future<Result<void>> deleteUnreferencedMedia(
  MediaStorage media,
  Iterable<String> candidates,
  FamilySnapshot after,
) async {
  final Set<String> toDelete;
  try {
    final inUse = mediaPathsOf(after).toSet();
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
