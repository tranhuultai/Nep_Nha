// COMPATIBILITY SHIM (chuyển tiếp; gỡ ở M7) cho phần đã dời. `InMemoryMediaStorage`
// đã dời sang infrastructure/storage ở M3; provider `mediaStorage` ở lại đây tới M4.
// Không file nào trong lib/ được import file này.
import 'package:nepnha/domain/repositories/media_storage.dart';
import 'package:nepnha/infrastructure/storage/in_memory_media_storage.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

export 'package:nepnha/data/stores/media_cleanup.dart'
    show deleteUnreferencedMedia;
export 'package:nepnha/domain/entities/media_cleanup_incomplete.dart'
    show MediaCleanupIncomplete;
export 'package:nepnha/domain/repositories/media_storage.dart'
    show MediaStorage;
export 'package:nepnha/domain/services/media_path_rules.dart'
    show isValidMediaPath;
export 'package:nepnha/infrastructure/storage/in_memory_media_storage.dart'
    show InMemoryMediaStorage;

part 'media_storage.g.dart';

/// Kho media dùng chung trong app (checkpoint 1: bản trong bộ nhớ).
@Riverpod(keepAlive: true)
MediaStorage mediaStorage(Ref ref) => InMemoryMediaStorage();
