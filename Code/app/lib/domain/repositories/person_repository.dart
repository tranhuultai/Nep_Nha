import 'package:nepnha_core/nepnha_core.dart';

/// Kho người và hôn nhân trong gia phả.
abstract interface class PersonRepository {
  /// Người theo id; không có → `Ok(null)`.
  Future<Result<Person?>> byId(String id);

  /// Mọi người theo thứ tự lưu.
  Future<Result<List<Person>>> all();

  /// Phát danh sách hiện tại ngay khi nghe, rồi mỗi lần đổi.
  Stream<List<Person>> watchAll();

  /// Phát người theo id (hoặc `null`) ngay khi nghe, rồi mỗi lần đổi.
  Stream<Person?> watchById(String id);

  /// Thêm hoặc cập nhật tại chỗ; cha/mẹ không tồn tại → `Err`.
  Future<Result<void>> save(Person p);

  /// Xóa người: con mất liên kết cha/mẹ, xóa hôn nhân, ngày mất, nguồn,
  /// ghi âm liên quan và tệp media chỉ thuộc các bản ghi đó (tệp còn bản ghi
  /// khác dùng thì giữ). Id không có → `Ok`; tệp đã mất vẫn `Ok`.
  ///
  /// `Err` sau khi bản ghi đã xóa = dọn media chưa xong
  /// (`Unknown(MediaCleanupIncomplete)`); tệp lỗi thành mồ côi, không rollback.
  Future<Result<void>> delete(String id);

  /// Phát danh sách hôn nhân ngay khi nghe, rồi mỗi lần đổi.
  Stream<List<Marriage>> watchMarriages();

  /// Thêm hoặc cập nhật hôn nhân; người không tồn tại → `Err`.
  Future<Result<void>> saveMarriage(Marriage m);

  /// Xóa hôn nhân theo id; không có vẫn `Ok`.
  Future<Result<void>> deleteMarriage(String id);
}
