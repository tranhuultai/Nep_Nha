import 'package:nepnha/data/models/family_state.dart';
import 'package:nepnha/data/repositories/list_ops.dart';
import 'package:nepnha/data/stores/family_store.dart';
import 'package:nepnha/domain/repositories/family_rules_repository.dart';
import 'package:nepnha_core/nepnha_core.dart';

/// Tên cũ của [StoreFamilyRulesRepository] (tương thích ngược CP1; không phải lớp thứ hai).
typedef InMemoryFamilyRulesRepository = StoreFamilyRulesRepository;

/// [FamilyRulesRepository] trên [FamilyStore].
final class StoreFamilyRulesRepository implements FamilyRulesRepository {
  StoreFamilyRulesRepository(this._store);

  final FamilyStore _store;

  @override
  Future<Result<Household>> household() async => Ok(_store.snapshot.household);

  @override
  Stream<Household> watchHousehold() =>
      _store.watchSnapshot((s) => s.household);

  @override
  Future<Result<void>> saveHousehold(Household h) => _store.commit(
    (c) => FamilyState(c.snapshot.copyWith(household: h), c.reminders),
  );

  @override
  Future<Result<FamilyRules>> rules() async => Ok(_store.snapshot.familyRules);

  @override
  Stream<FamilyRules> watchRules() =>
      _store.watchSnapshot((s) => s.familyRules);

  @override
  Future<Result<void>> saveRules(FamilyRules r) => _store.commit(
    (c) => FamilyState(c.snapshot.copyWith(familyRules: r), c.reminders),
  );

  @override
  Stream<List<CustomRule>> watchCustomRules() =>
      _store.watchSnapshot((s) => s.customRules);

  @override
  Future<Result<void>> saveCustomRule(CustomRule c) => _store.commit(
    (s) => FamilyState(
      s.snapshot.copyWith(
        customRules: upsertBy(s.snapshot.customRules, c, (e) => e.id),
      ),
      s.reminders,
    ),
  );

  @override
  Future<Result<void>> deleteCustomRule(String id) => _store.commit(
    (c) => c.snapshot.customRules.any((r) => r.id == id)
        ? FamilyState(
            c.snapshot.copyWith(
              customRules: c.snapshot.customRules
                  .where((r) => r.id != id)
                  .toList(),
            ),
            c.reminders,
          )
        : null,
  );
}
