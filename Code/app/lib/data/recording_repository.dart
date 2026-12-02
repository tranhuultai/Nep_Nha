// COMPATIBILITY SHIM (chuyển tiếp; gỡ ở M7). Symbol đã dời sang Domain/Data
// canonical, file này chỉ `export ... show` lại và giữ provider `@riverpod`
// (chuyển sang DI ở M4). Không file nào trong lib/ được import file này.
import 'package:nepnha/data/repositories/store_recording_repository.dart';
import 'package:nepnha/domain/repositories/recording_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'family_repository.dart';
import 'media_storage.dart';

export 'package:nepnha/data/repositories/store_recording_repository.dart'
    show InMemoryRecordingRepository;
export 'package:nepnha/domain/repositories/recording_repository.dart'
    show RecordingRepository;

part 'recording_repository.g.dart';

/// Kho ghi âm dùng chung.
@Riverpod(keepAlive: true)
RecordingRepository recordingRepository(Ref ref) => StoreRecordingRepository(
  ref.watch(inMemoryFamilyStoreProvider),
  ref.watch(mediaStorageProvider),
);
