import 'package:nepnha/domain/repositories/family_rules_repository.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'family_repository.dart';

export 'package:nepnha/domain/repositories/family_rules_repository.dart'
    show FamilyRulesRepository;

part 'family_rules_repository.g.dart';

/// [FamilyRulesRepository] trên [InMemoryFamilyStore].
final class InMemoryFamilyRulesRepository implements FamilyRulesRepository {
  InMemoryFamilyRulesRepository(this._store);

  final InMemoryFamilyStore _store;

  @override
  Future<Result<Household>> household() async => Ok(_store.snapshot.household);

  @override
  Stream<Household> watchHousehold() =>
      _store.watchSnapshot((s) => s.household);

  @override
  Future<Result<void>> saveHousehold(Household h) async =>
      _store.update((s) => s.copyWith(household: h));

  @override
  Future<Result<FamilyRules>> rules() async => Ok(_store.snapshot.familyRules);

  @override
  Stream<FamilyRules> watchRules() =>
      _store.watchSnapshot((s) => s.familyRules);

  @override
  Future<Result<void>> saveRules(FamilyRules r) async =>
      _store.update((s) => s.copyWith(familyRules: r));

  @override
  Stream<List<CustomRule>> watchCustomRules() =>
      _store.watchSnapshot((s) => s.customRules);

  @override
  Future<Result<void>> saveCustomRule(CustomRule c) async => _store.update(
    (s) => s.copyWith(customRules: upsertBy(s.customRules, c, (e) => e.id)),
  );

  @override
  Future<Result<void>> deleteCustomRule(String id) async => _store.update(
    (s) => s.customRules.any((c) => c.id == id)
        ? s.copyWith(
            customRules: s.customRules.where((c) => c.id != id).toList(),
          )
        : null,
  );
}

/// Kho nếp nhà dùng chung.
@Riverpod(keepAlive: true)
FamilyRulesRepository familyRulesRepository(Ref ref) =>
    InMemoryFamilyRulesRepository(ref.watch(inMemoryFamilyStoreProvider));
