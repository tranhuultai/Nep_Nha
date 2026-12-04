import 'package:nepnha/data/models/family_change_set.dart';
import 'package:nepnha/data/models/family_state.dart';

/// Nguồn dữ liệu cục bộ của gia đình (cài đặt ở Infrastructure, ví dụ Drift).
///
/// Hợp đồng lỗi: các phương thức NÉM khi thất bại; `PersistentFamilyStore` đổi
/// thành `Err(Unknown(cause))` ở ranh giới lớp.
abstract interface class FamilyLocalDataSource {
  /// Đọc toàn bộ dữ liệu: mỗi bảng theo thứ tự chèn (rowid). Chưa có household
  /// hoặc dữ liệu lưu hỏng → ném (không trả snapshot giả).
  Future<FamilyState> loadAll();

  /// Áp [changes] trong MỘT giao dịch. Lỗi bất kỳ (ràng buộc, khóa ngoại kiểm lúc
  /// commit, SQLite) → rollback toàn bộ và ném lại. [changes] rỗng → không đổi gì.
  Future<void> apply(FamilyChangeSet changes);

  /// Đóng kết nối. Gọi lại là no-op; sau đó [loadAll] và [apply] ném.
  Future<void> close();
}
