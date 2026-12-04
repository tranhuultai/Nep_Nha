// COMPATIBILITY SHIM (chuyển tiếp; gỡ ở M7). Chỉ `export ... show`: symbol đã
// dời sang Domain/Data canonical, provider đã dời sang
// app/dependency_injection (M4). Không khai báo gì ở đây. Không file nào trong
// lib/ được import file này.
export 'package:nepnha/app/dependency_injection/family_rules_providers.dart'
    show FamilyRulesRepositoryProvider, familyRulesRepositoryProvider;
export 'package:nepnha/data/repositories/store_family_rules_repository.dart'
    show InMemoryFamilyRulesRepository;
export 'package:nepnha/domain/repositories/family_rules_repository.dart'
    show FamilyRulesRepository;
