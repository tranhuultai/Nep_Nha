// COMPATIBILITY SHIM (chuyển tiếp; gỡ ở M7). Chỉ `export ... show`: symbol đã
// dời sang Domain/Data canonical, provider đã dời sang
// app/dependency_injection (M4). Không khai báo gì ở đây. Không file nào trong
// lib/ được import file này.
export 'package:nepnha/app/dependency_injection/family_data_providers.dart'
    show
        FamilyReaderProvider,
        FamilyRepositoryProvider,
        InMemoryFamilyStoreProvider,
        familyReaderProvider,
        familyRepositoryProvider,
        inMemoryFamilyStoreProvider;
export 'package:nepnha/data/repositories/list_ops.dart' show upsertBy;
export 'package:nepnha/data/repositories/store_family_repository.dart'
    show InMemoryFamilyRepository;
export 'package:nepnha/data/stores/family_integrity.dart' show integrityProblem;
export 'package:nepnha/data/stores/in_memory_family_store.dart'
    show InMemoryFamilyStore;
export 'package:nepnha/domain/repositories/family_repository.dart'
    show FamilyRepository;
