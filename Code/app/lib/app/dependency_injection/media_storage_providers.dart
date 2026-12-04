import 'package:nepnha/domain/repositories/media_storage.dart';
import 'package:nepnha/infrastructure/storage/in_memory_media_storage.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'media_storage_providers.g.dart';

/// Kho media dùng chung trong app (checkpoint 1: bản trong bộ nhớ).
@Riverpod(keepAlive: true)
MediaStorage mediaStorage(Ref ref) => InMemoryMediaStorage();
