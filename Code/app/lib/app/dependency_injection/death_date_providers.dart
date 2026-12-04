import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/data/repositories/store_death_date_repository.dart';
import 'package:nepnha/domain/repositories/death_date_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'death_date_providers.g.dart';

/// Kho ngày mất dùng chung.
@Riverpod(keepAlive: true)
DeathDateRepository deathDateRepository(Ref ref) =>
    StoreDeathDateRepository(ref.watch(familyStoreProvider));
