import 'package:nepnha_core/nepnha_core.dart';

/// Kho ghi âm lời kể.
abstract interface class RecordingRepository {
  /// Ghi âm theo id; không có → `Ok(null)`.
  Future<Result<Recording?>> byId(String id);

  /// Phát mọi ghi âm ngay khi nghe, rồi mỗi lần đổi.
  Stream<List<Recording>> watchAll();

  /// Phát ghi âm về người [subjectId] ngay khi nghe, rồi mỗi lần đổi.
  Stream<List<Recording>> watchBySubject(String subjectId);

  /// Thêm hoặc cập nhật tại chỗ; người kể/được kể không tồn tại → `Err`.
  Future<Result<void>> save(Recording r);

  /// Xóa bản ghi và tệp ghi âm (nếu không còn bản ghi khác dùng); tệp đã mất
  /// vẫn `Ok`.
  ///
  /// `Err` sau khi bản ghi đã xóa = dọn media chưa xong
  /// (`Unknown(MediaCleanupIncomplete)`); tệp lỗi thành mồ côi, không rollback.
  Future<Result<void>> delete(String id);
}
