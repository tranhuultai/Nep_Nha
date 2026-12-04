import 'package:nepnha/data/repositories/store_family_repository.dart';
import 'package:nepnha/data/stores/family_store.dart';
import 'package:nepnha/data/stores/in_memory_family_store.dart';
import 'package:nepnha/domain/repositories/family_repository.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'family_data_providers.g.dart';

/// Kho trong bộ nhớ dùng chung của mọi repository (checkpoint 1: nạp dữ liệu mẫu).
@Riverpod(keepAlive: true)
InMemoryFamilyStore inMemoryFamilyStore(Ref ref) {
  final store = InMemoryFamilyStore(initial: sampleFamily());
  ref.onDispose(store.dispose);
  return store;
}

/// Cổng [FamilyStore] dùng chung của mọi repository: cùng đối tượng với
/// [inMemoryFamilyStoreProvider] (vòng đời do provider đó quản lý).
@Riverpod(keepAlive: true)
FamilyStore familyStore(Ref ref) => ref.watch(inMemoryFamilyStoreProvider);

/// Kho dữ liệu gia đình.
@Riverpod(keepAlive: true)
FamilyRepository familyRepository(Ref ref) =>
    StoreFamilyRepository(ref.watch(familyStoreProvider));

/// Port [FamilyReader] cho lõi: cùng đối tượng với [familyRepositoryProvider].
@Riverpod(keepAlive: true)
FamilyReader familyReader(Ref ref) => ref.watch(familyRepositoryProvider);
