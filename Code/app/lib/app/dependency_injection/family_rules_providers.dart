import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/data/repositories/store_family_rules_repository.dart';
import 'package:nepnha/domain/repositories/family_rules_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'family_rules_providers.g.dart';

/// Kho nếp nhà dùng chung.
@Riverpod(keepAlive: true)
FamilyRulesRepository familyRulesRepository(Ref ref) =>
    StoreFamilyRulesRepository(ref.watch(familyStoreProvider));
