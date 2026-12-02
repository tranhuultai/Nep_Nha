// COMPATIBILITY SHIM (chuyển tiếp; gỡ ở M7). Symbol đã dời sang Domain/Data
// canonical, file này chỉ `export ... show` lại và giữ provider `@riverpod`
// (chuyển sang DI ở M4). Không file nào trong lib/ được import file này.
import 'package:nepnha/data/repositories/store_family_repository.dart';
import 'package:nepnha/data/stores/in_memory_family_store.dart';
import 'package:nepnha/domain/repositories/family_repository.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

export 'package:nepnha/data/repositories/list_ops.dart' show upsertBy;
export 'package:nepnha/data/repositories/store_family_repository.dart'
    show InMemoryFamilyRepository;
export 'package:nepnha/data/stores/family_integrity.dart' show integrityProblem;
export 'package:nepnha/data/stores/in_memory_family_store.dart'
    show InMemoryFamilyStore;
export 'package:nepnha/domain/repositories/family_repository.dart'
    show FamilyRepository;

part 'family_repository.g.dart';

/// Kho trong bộ nhớ dùng chung của mọi repository (checkpoint 1: nạp dữ liệu mẫu).
@Riverpod(keepAlive: true)
InMemoryFamilyStore inMemoryFamilyStore(Ref ref) {
  final store = InMemoryFamilyStore(initial: sampleFamily());
  ref.onDispose(store.dispose);
  return store;
}

/// Kho dữ liệu gia đình.
@Riverpod(keepAlive: true)
FamilyRepository familyRepository(Ref ref) =>
    StoreFamilyRepository(ref.watch(inMemoryFamilyStoreProvider));

/// Port [FamilyReader] cho lõi: cùng đối tượng với [familyRepositoryProvider].
@Riverpod(keepAlive: true)
FamilyReader familyReader(Ref ref) => ref.watch(familyRepositoryProvider);
