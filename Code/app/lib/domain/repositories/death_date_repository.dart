import 'package:nepnha_core/nepnha_core.dart';

/// Kho ngày mất (khóa theo personId) và nguồn ngày mất.
abstract interface class DeathDateRepository {
  /// Ngày mất của người; chưa có → `Ok(null)`.
  Future<Result<DeathDate?>> byPerson(String personId);

  /// Phát ngày mất của người (hoặc `null`) ngay khi nghe, rồi mỗi lần đổi.
  Stream<DeathDate?> watchByPerson(String personId);

  /// Phát mọi ngày mất ngay khi nghe, rồi mỗi lần đổi.
  Stream<List<DeathDate>> watchAll();

  /// Thêm hoặc thay theo personId; người không tồn tại → `Err`.
  Future<Result<void>> save(DeathDate d);

  /// Xóa ngày mất của người; không có vẫn `Ok`.
  Future<Result<void>> delete(String personId);

  /// Phát nguồn ngày mất của người (giữ thứ tự) ngay khi nghe, rồi mỗi lần đổi.
  Stream<List<DateSource>> watchSources(String personId);

  /// Thêm hoặc cập nhật nguồn theo id; người không tồn tại → `Err`.
  Future<Result<void>> saveSource(DateSource s);

  /// Xóa nguồn theo id; không có vẫn `Ok`.
  Future<Result<void>> deleteSource(String id);
}
