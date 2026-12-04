// COMPATIBILITY SHIM (chuyển tiếp; gỡ ở M7). Chỉ `export ... show`: symbol đã
// dời sang Domain/Data/Infrastructure canonical, provider đã dời sang
// app/dependency_injection (M4). Không khai báo gì ở đây. Không file nào trong
// lib/ được import file này.
export 'package:nepnha/app/dependency_injection/media_storage_providers.dart'
    show MediaStorageProvider, mediaStorageProvider;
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
