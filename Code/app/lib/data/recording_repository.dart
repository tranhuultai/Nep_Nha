// COMPATIBILITY SHIM (chuyển tiếp; gỡ ở M7). Chỉ `export ... show`: symbol đã
// dời sang Domain/Data canonical, provider đã dời sang
// app/dependency_injection (M4). Không khai báo gì ở đây. Không file nào trong
// lib/ được import file này.
export 'package:nepnha/app/dependency_injection/recording_providers.dart'
    show RecordingRepositoryProvider, recordingRepositoryProvider;
export 'package:nepnha/data/repositories/store_recording_repository.dart'
    show InMemoryRecordingRepository;
export 'package:nepnha/domain/repositories/recording_repository.dart'
    show RecordingRepository;
