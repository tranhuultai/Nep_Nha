// COMPATIBILITY SHIM (chuyển tiếp; gỡ ở M7). Symbol đã dời sang Domain/Data
// canonical, file này chỉ `export ... show` lại và giữ provider `@riverpod`
// (chuyển sang DI ở M4). Không file nào trong lib/ được import file này.
import 'package:nepnha/data/repositories/store_family_rules_repository.dart';
import 'package:nepnha/domain/repositories/family_rules_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'family_repository.dart';

export 'package:nepnha/data/repositories/store_family_rules_repository.dart'
    show InMemoryFamilyRulesRepository;
export 'package:nepnha/domain/repositories/family_rules_repository.dart'
    show FamilyRulesRepository;

part 'family_rules_repository.g.dart';

/// Kho nếp nhà dùng chung.
@Riverpod(keepAlive: true)
FamilyRulesRepository familyRulesRepository(Ref ref) =>
    StoreFamilyRulesRepository(ref.watch(inMemoryFamilyStoreProvider));
