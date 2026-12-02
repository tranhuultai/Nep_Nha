import 'package:nepnha/domain/repositories/recording_repository.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'family_repository.dart';
import 'media_storage.dart';

export 'package:nepnha/domain/repositories/recording_repository.dart'
    show RecordingRepository;

part 'recording_repository.g.dart';

/// [RecordingRepository] trên [InMemoryFamilyStore].
final class InMemoryRecordingRepository implements RecordingRepository {
  InMemoryRecordingRepository(this._store, this._media);

  final InMemoryFamilyStore _store;
  final MediaStorage _media;

  static Recording? _find(FamilySnapshot s, String id) {
    for (final r in s.recordings) {
      if (r.id == id) return r;
    }
    return null;
  }

  @override
  Future<Result<Recording?>> byId(String id) async =>
      Ok(_find(_store.snapshot, id));

  @override
  Stream<List<Recording>> watchAll() =>
      _store.watchSnapshot((s) => s.recordings);

  @override
  Stream<List<Recording>> watchBySubject(String subjectId) =>
      _store.watchSnapshot(
        (s) => s.recordings.where((r) => r.subjectId == subjectId).toList(),
      );

  @override
  Future<Result<void>> save(Recording r) async => _store.update(
    (s) => s.copyWith(recordings: upsertBy(s.recordings, r, (e) => e.id)),
  );

  @override
  Future<Result<void>> delete(String id) async {
    try {
      final existing = _find(_store.snapshot, id);
      if (existing == null) return const Ok(null);
      final result = _store.update(
        (s) => s.copyWith(
          recordings: s.recordings.where((r) => r.id != id).toList(),
        ),
      );
      if (result is Err<void>) return result;
      // Bản ghi đã xóa; chỉ xóa tệp khi không còn ai tham chiếu.
      // Không await giữa commit và đặt chỗ xóa.
      return await _store.cleanUpUnreferencedMedia(_media, [existing.filePath]);
    } catch (e) {
      return Err(Unknown(e));
    }
  }
}

/// Kho ghi âm dùng chung.
@Riverpod(keepAlive: true)
RecordingRepository recordingRepository(Ref ref) => InMemoryRecordingRepository(
  ref.watch(inMemoryFamilyStoreProvider),
  ref.watch(mediaStorageProvider),
);
