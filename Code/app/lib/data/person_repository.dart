// COMPATIBILITY SHIM (chuyển tiếp; gỡ ở M7). Symbol đã dời sang Domain/Data
// canonical, file này chỉ `export ... show` lại và giữ provider `@riverpod`
// (chuyển sang DI ở M4). Không file nào trong lib/ được import file này.
import 'package:nepnha/data/repositories/store_person_repository.dart';
import 'package:nepnha/domain/repositories/person_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'family_repository.dart';
import 'media_storage.dart';

export 'package:nepnha/data/repositories/store_person_repository.dart'
    show InMemoryPersonRepository;
export 'package:nepnha/domain/repositories/person_repository.dart'
    show PersonRepository;

part 'person_repository.g.dart';

/// Kho người dùng chung.
@Riverpod(keepAlive: true)
PersonRepository personRepository(Ref ref) => StorePersonRepository(
  ref.watch(inMemoryFamilyStoreProvider),
  ref.watch(mediaStorageProvider),
);
