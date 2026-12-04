import 'package:nepnha/data/models/family_state.dart';
import 'package:nepnha/domain/entities/stored_reminder.dart';
import 'package:nepnha_core/nepnha_core.dart';

/// Thay đổi của một bảng, theo khóa chính (`id`; riêng `death_date` là `personId`).
///
/// Chế độ tăng dần: bảng sau = (bảng trước trừ [deleted], hàng [updated] thay
/// tại chỗ) rồi nối [inserted] ở cuối, nên thứ tự rowid của DB khớp list sau.
final class RowChanges<T> {
  const RowChanges({
    this.deleted = const <String>[],
    this.updated = const [],
    this.inserted = const [],
  });

  /// Khóa chính của các hàng bị xóa.
  final List<String> deleted;

  /// Hàng cùng khóa, nội dung đổi (theo thứ tự list sau).
  final List<T> updated;

  /// Hàng mới (theo thứ tự list sau, luôn ở cuối).
  final List<T> inserted;

  /// Cả ba danh sách đều rỗng.
  bool get isEmpty => deleted.isEmpty && updated.isEmpty && inserted.isEmpty;
}

/// Tập thay đổi giữa hai [FamilyState] để một nguồn dữ liệu cục bộ áp trong một
/// giao dịch.
///
/// Hoặc là diff tăng dần theo khóa (các trường thường), hoặc là [replacement]
/// (thay toàn bộ, khi thứ tự hàng không thể giữ bằng diff tăng dần).
final class FamilyChangeSet {
  const FamilyChangeSet({
    this.household,
    this.familyRules,
    this.customRules = const RowChanges<CustomRule>(),
    this.persons = const RowChanges<Person>(),
    this.marriages = const RowChanges<Marriage>(),
    this.deathDates = const RowChanges<DeathDate>(),
    this.dateSources = const RowChanges<DateSource>(),
    this.recordings = const RowChanges<Recording>(),
    this.reminders = const RowChanges<StoredReminder>(),
  }) : replacement = null;

  /// Chế độ thay toàn bộ: xóa mọi hàng rồi chèn lại [state] theo đúng thứ tự list.
  const FamilyChangeSet.replaceAll(FamilyState state)
    : replacement = state,
      household = null,
      familyRules = null,
      customRules = const RowChanges<CustomRule>(),
      persons = const RowChanges<Person>(),
      marriages = const RowChanges<Marriage>(),
      deathDates = const RowChanges<DeathDate>(),
      dateSources = const RowChanges<DateSource>(),
      recordings = const RowChanges<Recording>(),
      reminders = const RowChanges<StoredReminder>();

  /// Khác `null` = cập nhật hàng household (cùng id).
  final Household? household;

  /// Khác `null` = cập nhật hàng family_rules.
  final FamilyRules? familyRules;

  final RowChanges<CustomRule> customRules;
  final RowChanges<Person> persons;
  final RowChanges<Marriage> marriages;
  final RowChanges<DeathDate> deathDates;
  final RowChanges<DateSource> dateSources;
  final RowChanges<Recording> recordings;
  final RowChanges<StoredReminder> reminders;

  /// Trạng thái thay thế toàn bộ; `null` ở chế độ tăng dần.
  final FamilyState? replacement;

  /// Không có thay đổi nào.
  bool get isEmpty =>
      replacement == null &&
      household == null &&
      familyRules == null &&
      customRules.isEmpty &&
      persons.isEmpty &&
      marriages.isEmpty &&
      deathDates.isEmpty &&
      dateSources.isEmpty &&
      recordings.isEmpty &&
      reminders.isEmpty;
}
