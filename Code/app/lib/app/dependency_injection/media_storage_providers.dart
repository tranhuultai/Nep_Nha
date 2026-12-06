import 'package:nepnha/app/dependency_injection/family_data_providers.dart' show isReleaseBuild;
import 'package:nepnha/domain/repositories/media_storage.dart';
import 'package:nepnha/infrastructure/storage/in_memory_media_storage.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'media_storage_providers.g.dart';

/// Kho media dùng chung trong app.
///
/// Release: bắt buộc được override bởi `bootstrap()` (kho trên đĩa); thiếu thì
/// ném [StateError]. Debug/test: bản trong bộ nhớ.
@Riverpod(keepAlive: true)
MediaStorage mediaStorage(Ref ref) {
  if (isReleaseBuild()) {
    throw StateError(
      'mediaStorageProvider chưa được override trong bản release: '
      'main.dart phải truyền overrides của bootstrap() vào ProviderScope.',
    );
  }
  return InMemoryMediaStorage();
}

bool isInMemoryMediaStorage(MediaStorage storage) => storage is InMemoryMediaStorage;
