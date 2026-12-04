import 'package:drift/drift.dart';
import 'package:nepnha/data/datasources/local/family_local_data_source.dart';
import 'package:nepnha/data/models/family_change_set.dart';
import 'package:nepnha/data/models/family_state.dart';
import 'package:nepnha/infrastructure/database/family_database.dart';
import 'package:nepnha/infrastructure/database/row_mappers.dart';
import 'package:nepnha/infrastructure/database/tables/family_tables.dart';
import 'package:nepnha_core/nepnha_core.dart';

part 'family_dao.g.dart';

/// [FamilyLocalDataSource] trên drift (`family.db`).
///
/// Ghi chỉ bằng UPDATE/INSERT/DELETE theo khóa, KHÔNG dùng thay thế kiểu
/// xóa-rồi-chèn cho từng hàng (đổi rowid, kích hoạt CASCADE/SET NULL). Mỗi
/// [apply] là một giao dịch với `PRAGMA defer_foreign_keys = ON` nên khóa ngoại
/// chỉ kiểm lúc commit; lỗi bất kỳ → rollback và ném lại.
@DriftAccessor(
  tables: [
    Households,
    Persons,
    Marriages,
    DeathDates,
    DateSources,
    Recordings,
    FamilyRulesTable,
    CustomRules,
    Reminders,
  ],
)
class FamilyDao extends DatabaseAccessor<FamilyDatabase>
    with _$FamilyDaoMixin
    implements FamilyLocalDataSource {
  FamilyDao(super.db);

  bool _closed = false;

  /// Thứ tự chèn (rowid) — Equatable của snapshot so list theo thứ tự.
  static final _byRowid = OrderingTerm.asc(const CustomExpression<int>('rowid'));

  @override
  Future<FamilyState> loadAll() => transaction(() async {
    final householdRows = await (select(households)..orderBy([(_) => _byRowid])).get();
    if (householdRows.isEmpty) {
      // Drift onCreate luôn tạo một hàng meta; chỉ coi DB là trống khi mọi bảng
      // dữ liệu gia đình đều rỗng. Person/reminder có thể tồn tại mà không có
      // household (ví dụ file bị ghi dở hoặc được phục hồi không đầy đủ).
      final remainingRows = await customSelect('''
        SELECT
          EXISTS(SELECT 1 FROM family_rules) OR
          EXISTS(SELECT 1 FROM person) OR
          EXISTS(SELECT 1 FROM marriage) OR
          EXISTS(SELECT 1 FROM death_date) OR
          EXISTS(SELECT 1 FROM date_source) OR
          EXISTS(SELECT 1 FROM recording) OR
          EXISTS(SELECT 1 FROM custom_rule) OR
          EXISTS(SELECT 1 FROM reminder) AS has_rows
      ''').getSingle();
      if (remainingRows.read<int>('has_rows') != 0) {
        throw StateError(
          'family.db không có household nhưng vẫn còn dữ liệu gia đình; từ chối seed để tránh ghi đè',
        );
      }
      throw const FamilyDataEmpty('family.db trống: không có household hoặc dữ liệu gia đình');
    }
    if (householdRows.length != 1) {
      throw StateError('family.db có ${householdRows.length} household (chỉ được 1)');
    }
    final household = householdRows.single;
    final rules = await (select(familyRulesTable)..orderBy([(_) => _byRowid])).get();
    if (rules.length != 1) {
      throw StateError('family.db có ${rules.length} hàng family_rules (phải đúng 1)');
    }
    final snapshot = FamilySnapshot(
      household: householdFromRow(household),
      persons: [
        for (final r in await (select(persons)..orderBy([(_) => _byRowid])).get()) personFromRow(r),
      ],
      marriages: [
        for (final r in await (select(marriages)..orderBy([(_) => _byRowid])).get()) marriageFromRow(r),
      ],
      deathDates: [
        for (final r in await (select(deathDates)..orderBy([(_) => _byRowid])).get()) deathDateFromRow(r),
      ],
      dateSources: [
        for (final r in await (select(dateSources)..orderBy([(_) => _byRowid])).get()) dateSourceFromRow(r),
      ],
      recordings: [
        for (final r in await (select(recordings)..orderBy([(_) => _byRowid])).get()) recordingFromRow(r),
      ],
      familyRules: familyRulesFromRow(rules.single),
      customRules: [
        for (final r in await (select(customRules)..orderBy([(_) => _byRowid])).get()) customRuleFromRow(r),
      ],
    );
    final reminderRows = await (select(reminders)..orderBy([(_) => _byRowid])).get();
    return FamilyState(snapshot, [for (final r in reminderRows) reminderFromRow(r)]);
  });

  @override
  Future<void> apply(FamilyChangeSet changes) async {
    if (_closed) throw StateError('FamilyDao đã đóng');
    if (changes.isEmpty) return;
    await transaction(() async {
      await customStatement('PRAGMA defer_foreign_keys = ON');
      final replacement = changes.replacement;
      if (replacement != null) {
        await _replaceAll(replacement);
      } else {
        await _applyIncremental(changes);
      }
    });
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await attachedDatabase.close();
  }

  Future<void> _applyIncremental(FamilyChangeSet c) async {
    final household = c.household;
    if (household != null) {
      await _updateOne(
        update(households)..where((t) => t.id.equals(household.id)),
        householdToCompanion(household).copyWith(id: const Value.absent()),
        'household ${household.id}',
      );
    }
    final rules = c.familyRules;
    if (rules != null) {
      await _updateOne(
        update(familyRulesTable)..where((t) => t.householdId.equals(rules.householdId)),
        familyRulesToCompanion(rules).copyWith(householdId: const Value.absent()),
        'family_rules ${rules.householdId}',
      );
    }

    // Xóa: con trước cha không cần thiết nhờ khóa ngoại hoãn; CASCADE có thể đã xóa hàng này.
    await _deleteKeys(reminders, (t) => t.id, c.reminders.deleted);
    await _deleteKeys(recordings, (t) => t.id, c.recordings.deleted);
    await _deleteKeys(dateSources, (t) => t.id, c.dateSources.deleted);
    await _deleteKeys(deathDates, (t) => t.personId, c.deathDates.deleted);
    await _deleteKeys(marriages, (t) => t.id, c.marriages.deleted);
    await _deleteKeys(customRules, (t) => t.id, c.customRules.deleted);
    await _deleteKeys(persons, (t) => t.id, c.persons.deleted);

    for (final r in c.customRules.updated) {
      await _updateOne(
        update(customRules)..where((t) => t.id.equals(r.id)),
        customRuleToCompanion(r).copyWith(id: const Value.absent()),
        'custom_rule ${r.id}',
      );
    }
    for (final r in c.persons.updated) {
      await _updateOne(
        update(persons)..where((t) => t.id.equals(r.id)),
        personToCompanion(r).copyWith(id: const Value.absent()),
        'person ${r.id}',
      );
    }
    for (final r in c.marriages.updated) {
      await _updateOne(
        update(marriages)..where((t) => t.id.equals(r.id)),
        marriageToCompanion(r).copyWith(id: const Value.absent()),
        'marriage ${r.id}',
      );
    }
    for (final r in c.deathDates.updated) {
      await _updateOne(
        update(deathDates)..where((t) => t.personId.equals(r.personId)),
        deathDateToCompanion(r).copyWith(personId: const Value.absent()),
        'death_date ${r.personId}',
      );
    }
    for (final r in c.dateSources.updated) {
      await _updateOne(
        update(dateSources)..where((t) => t.id.equals(r.id)),
        dateSourceToCompanion(r).copyWith(id: const Value.absent()),
        'date_source ${r.id}',
      );
    }
    for (final r in c.recordings.updated) {
      await _updateOne(
        update(recordings)..where((t) => t.id.equals(r.id)),
        recordingToCompanion(r).copyWith(id: const Value.absent()),
        'recording ${r.id}',
      );
    }
    for (final r in c.reminders.updated) {
      await _updateOne(
        update(reminders)..where((t) => t.id.equals(r.id)),
        reminderToCompanion(r).copyWith(id: const Value.absent()),
        'reminder ${r.id}',
      );
    }

    for (final r in c.customRules.inserted) {
      await into(customRules).insert(customRuleToCompanion(r));
    }
    for (final r in c.persons.inserted) {
      await into(persons).insert(personToCompanion(r));
    }
    for (final r in c.marriages.inserted) {
      await into(marriages).insert(marriageToCompanion(r));
    }
    for (final r in c.deathDates.inserted) {
      await into(deathDates).insert(deathDateToCompanion(r));
    }
    for (final r in c.dateSources.inserted) {
      await into(dateSources).insert(dateSourceToCompanion(r));
    }
    for (final r in c.recordings.inserted) {
      await into(recordings).insert(recordingToCompanion(r));
    }
    for (final r in c.reminders.inserted) {
      await into(reminders).insert(reminderToCompanion(r));
    }
  }

  /// Xóa mọi bảng gia đình (con trước, household sau cùng) rồi chèn lại theo thứ tự list.
  Future<void> _replaceAll(FamilyState state) async {
    final s = state.snapshot;
    // Model không có created_at: giữ của household cùng id nếu đã có, ngược lại là lúc chèn.
    final existing = await (select(households)..where((t) => t.id.equals(s.household.id))).getSingleOrNull();
    final createdAt = existing?.createdAt ?? DateTime.now().toUtc();

    await delete(reminders).go();
    await delete(recordings).go();
    await delete(dateSources).go();
    await delete(deathDates).go();
    await delete(marriages).go();
    await delete(customRules).go();
    await delete(familyRulesTable).go();
    await delete(persons).go();
    await delete(households).go();

    await into(households).insert(householdToCompanion(s.household, createdAt: createdAt));
    await into(familyRulesTable).insert(familyRulesToCompanion(s.familyRules));
    for (final r in s.customRules) {
      await into(customRules).insert(customRuleToCompanion(r));
    }
    for (final r in s.persons) {
      await into(persons).insert(personToCompanion(r));
    }
    for (final r in s.marriages) {
      await into(marriages).insert(marriageToCompanion(r));
    }
    for (final r in s.deathDates) {
      await into(deathDates).insert(deathDateToCompanion(r));
    }
    for (final r in s.dateSources) {
      await into(dateSources).insert(dateSourceToCompanion(r));
    }
    for (final r in s.recordings) {
      await into(recordings).insert(recordingToCompanion(r));
    }
    for (final r in state.reminders) {
      await into(reminders).insert(reminderToCompanion(r));
    }
  }

  /// UPDATE đúng một hàng; không có hàng nào khớp → ném (tránh cache lệch DB).
  Future<void> _updateOne<T extends Table, D>(
    UpdateStatement<T, D> statement,
    Insertable<D> row,
    String what,
  ) async {
    final affected = await statement.write(row);
    if (affected != 1) {
      throw StateError('UPDATE $what ảnh hưởng $affected hàng (cần đúng 1)');
    }
  }

  Future<void> _deleteKeys<T extends Table, D>(
    TableInfo<T, D> table,
    GeneratedColumn<String> Function(T) key,
    List<String> keys,
  ) async {
    for (final k in keys) {
      await (delete(table)..where((t) => key(t).equals(k))).go();
    }
  }
}
