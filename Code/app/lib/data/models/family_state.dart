import 'package:nepnha/domain/entities/stored_reminder.dart';
import 'package:nepnha_core/nepnha_core.dart';

/// Trạng thái dữ liệu gia đình tại một thời điểm đã commit: snapshot và danh
/// sách nhắc đi cùng nhau để đổi trong MỘT lần commit (nguyên tử).
final class FamilyState {
  const FamilyState(this.snapshot, this.reminders);

  /// Snapshot gia đình.
  final FamilySnapshot snapshot;

  /// Danh sách nhắc đã lưu.
  final List<StoredReminder> reminders;
}

/// Phép biến đổi trạng thái cho `FamilyStore.commit`: nhận trạng thái đã commit
/// mới nhất, trả trạng thái mới; `null` = không đổi.
typedef FamilyChange = FamilyState? Function(FamilyState current);
