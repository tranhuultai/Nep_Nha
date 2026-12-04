import 'package:nepnha/domain/services/media_path_rules.dart';
import 'package:nepnha_core/nepnha_core.dart';

/// Mô tả vi phạm toàn vẹn đầu tiên của [s], hoặc `null` nếu hợp lệ.
///
/// Kiểm id trùng trong từng bảng, mọi tham chiếu tới person/household
/// (household của snapshot là household duy nhất) và đường dẫn media
/// (`Person.photoPath` khác null, `Recording.filePath`) theo [isValidMediaPath].
String? integrityProblem(FamilySnapshot s) {
  String? duplicate(String table, Iterable<String> ids) {
    final seen = <String>{};
    for (final id in ids) {
      if (!seen.add(id)) return 'Trùng id trong $table: $id';
    }
    return null;
  }

  final dup =
      duplicate('person', s.persons.map((p) => p.id)) ??
      duplicate('marriage', s.marriages.map((m) => m.id)) ??
      duplicate('death_date', s.deathDates.map((d) => d.personId)) ??
      duplicate('date_source', s.dateSources.map((d) => d.id)) ??
      duplicate('recording', s.recordings.map((r) => r.id)) ??
      duplicate('custom_rule', s.customRules.map((c) => c.id));
  if (dup != null) return dup;

  final personIds = {for (final p in s.persons) p.id};
  String? missingPerson(String table, String field, String? id) =>
      id == null || personIds.contains(id)
      ? null
      : '$table.$field trỏ tới người không tồn tại: $id';

  for (final p in s.persons) {
    final e =
        missingPerson('person', 'fatherId', p.fatherId) ??
        missingPerson('person', 'motherId', p.motherId);
    if (e != null) return e;
    final photo = p.photoPath;
    if (photo != null && !isValidMediaPath(photo)) {
      return 'person.photoPath không hợp lệ: $photo';
    }
  }
  for (final m in s.marriages) {
    final e =
        missingPerson('marriage', 'personAId', m.personAId) ??
        missingPerson('marriage', 'personBId', m.personBId);
    if (e != null) return e;
  }
  for (final d in s.deathDates) {
    final e = missingPerson('death_date', 'personId', d.personId);
    if (e != null) return e;
  }
  for (final d in s.dateSources) {
    final e = missingPerson('date_source', 'personId', d.personId);
    if (e != null) return e;
  }
  for (final r in s.recordings) {
    final e =
        missingPerson('recording', 'tellerId', r.tellerId) ??
        missingPerson('recording', 'subjectId', r.subjectId);
    if (e != null) return e;
    if (!isValidMediaPath(r.filePath)) {
      return 'recording.filePath không hợp lệ: ${r.filePath}';
    }
  }
  final householdId = s.household.id;
  if (s.familyRules.householdId != householdId) {
    return 'family_rules.householdId khác household: '
        '${s.familyRules.householdId}';
  }
  for (final c in s.customRules) {
    if (c.householdId != householdId) {
      return 'custom_rule.householdId khác household: ${c.householdId}';
    }
  }
  return null;
}
