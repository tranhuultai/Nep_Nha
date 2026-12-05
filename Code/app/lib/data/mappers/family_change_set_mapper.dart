import 'package:nepnha/data/models/family_change_set.dart';
import 'package:nepnha/data/models/family_state.dart';

/// Diff [before] → [after] theo khóa chính từng bảng.
///
/// Chế độ tăng dần chỉ khi với MỌI bảng: sau = (trước trừ xóa, hàng sửa thay tại
/// chỗ) + hàng chèn nối cuối, để thứ tự rowid của DB khớp list sau. Ngược lại
/// (đảo thứ tự, chèn giữa, đổi household.id, khóa trùng) →
/// `FamilyChangeSet.replaceAll(after)`. Không khác → `FamilyChangeSet` rỗng.
FamilyChangeSet diffFamilyState(FamilyState before, FamilyState after) {
  final b = before.snapshot;
  final a = after.snapshot;
  if (b.household.id != a.household.id ||
      b.familyRules.householdId != a.familyRules.householdId) {
    return FamilyChangeSet.replaceAll(after);
  }

  final persons = _diffRows(b.persons, a.persons, (e) => e.id);
  final marriages = _diffRows(b.marriages, a.marriages, (e) => e.id);
  final deathDates = _diffRows(b.deathDates, a.deathDates, (e) => e.personId);
  final dateSources = _diffRows(b.dateSources, a.dateSources, (e) => e.id);
  final recordings = _diffRows(b.recordings, a.recordings, (e) => e.id);
  final customRules = _diffRows(b.customRules, a.customRules, (e) => e.id);
  final reminders = _diffRows(before.reminders, after.reminders, (e) => e.id);
  if (persons == null ||
      marriages == null ||
      deathDates == null ||
      dateSources == null ||
      recordings == null ||
      customRules == null ||
      reminders == null) {
    return FamilyChangeSet.replaceAll(after);
  }

  return FamilyChangeSet(
    household: b.household == a.household ? null : a.household,
    familyRules: b.familyRules == a.familyRules ? null : a.familyRules,
    customRules: customRules,
    persons: persons,
    marriages: marriages,
    deathDates: deathDates,
    dateSources: dateSources,
    recordings: recordings,
    reminders: reminders,
  );
}

/// Diff một bảng; `null` nếu thứ tự hàng không thể giữ bằng diff tăng dần.
RowChanges<T>? _diffRows<T>(
  List<T> before,
  List<T> after,
  String Function(T) key,
) {
  final beforeKeys = <String>{};
  for (final row in before) {
    if (!beforeKeys.add(key(row))) return null;
  }
  final afterKeys = <String>{};
  for (final row in after) {
    if (!afterKeys.add(key(row))) return null;
  }

  final deleted = <String>[];
  final survivors = <T>[];
  for (final row in before) {
    if (afterKeys.contains(key(row))) {
      survivors.add(row);
    } else {
      deleted.add(key(row));
    }
  }

  final k = survivors.length;
  if (after.length < k) return null;
  final updated = <T>[];
  for (var i = 0; i < k; i++) {
    if (key(after[i]) != key(survivors[i])) return null;
    if (after[i] != survivors[i]) updated.add(after[i]);
  }
  final inserted = <T>[];
  for (var i = k; i < after.length; i++) {
    if (beforeKeys.contains(key(after[i]))) return null;
    inserted.add(after[i]);
  }
  return RowChanges<T>(
    deleted: deleted,
    updated: updated,
    inserted: inserted,
  );
}
