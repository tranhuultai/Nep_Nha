import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/app/dependency_injection/media_storage_providers.dart';
import 'package:nepnha/data/repositories/store_person_repository.dart';
import 'package:nepnha/domain/repositories/person_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'person_providers.g.dart';

/// Kho người dùng chung.
@Riverpod(keepAlive: true)
PersonRepository personRepository(Ref ref) => StorePersonRepository(
  ref.watch(familyStoreProvider),
  ref.watch(mediaStorageProvider),
);
