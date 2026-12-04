import 'package:nepnha/domain/entities/stored_reminder.dart';
import 'package:nepnha_core/nepnha_core.dart';

/// Kho nhắc đã lưu.
abstract interface class ReminderRepository {
  /// Mọi nhắc theo thứ tự lưu.
  Future<Result<List<StoredReminder>>> all();

  /// Phát danh sách hiện tại ngay khi nghe, rồi mỗi lần đổi.
  Stream<List<StoredReminder>> watchAll();

  /// Thêm hoặc cập nhật tại chỗ theo id.
  Future<Result<void>> save(StoredReminder r);

  /// Xóa theo id; không có vẫn `Ok`.
  Future<Result<void>> delete(String id);

  /// Thay toàn bộ; id trùng → `Err`, dữ liệu cũ giữ nguyên.
  Future<Result<void>> replaceAll(List<StoredReminder> rs);
}
