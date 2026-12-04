import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/app/dependency_injection/media_storage_providers.dart';
import 'package:nepnha/data/repositories/store_recording_repository.dart';
import 'package:nepnha/domain/repositories/recording_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'recording_providers.g.dart';

/// Kho ghi âm dùng chung.
@Riverpod(keepAlive: true)
RecordingRepository recordingRepository(Ref ref) => StoreRecordingRepository(
  ref.watch(familyStoreProvider),
  ref.watch(mediaStorageProvider),
);
