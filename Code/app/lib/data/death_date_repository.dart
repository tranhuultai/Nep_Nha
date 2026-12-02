// COMPATIBILITY SHIM (chuyển tiếp; gỡ ở M7). Symbol đã dời sang Domain/Data
// canonical, file này chỉ `export ... show` lại và giữ provider `@riverpod`
// (chuyển sang DI ở M4). Không file nào trong lib/ được import file này.
import 'package:nepnha/data/repositories/store_death_date_repository.dart';
import 'package:nepnha/domain/repositories/death_date_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'family_repository.dart';

export 'package:nepnha/data/repositories/store_death_date_repository.dart'
    show InMemoryDeathDateRepository;
export 'package:nepnha/domain/repositories/death_date_repository.dart'
    show DeathDateRepository;

part 'death_date_repository.g.dart';

/// Kho ngày mất dùng chung.
@Riverpod(keepAlive: true)
DeathDateRepository deathDateRepository(Ref ref) =>
    StoreDeathDateRepository(ref.watch(inMemoryFamilyStoreProvider));
