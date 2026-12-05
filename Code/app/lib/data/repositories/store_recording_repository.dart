import 'package:nepnha/data/models/family_state.dart';
import 'package:nepnha/data/repositories/list_ops.dart';
import 'package:nepnha/data/stores/family_store.dart';
import 'package:nepnha/domain/repositories/media_storage.dart';
import 'package:nepnha/domain/repositories/recording_repository.dart';
import 'package:nepnha_core/nepnha_core.dart';

/// Tên cũ của [StoreRecordingRepository] (tương thích ngược CP1; không phải lớp thứ hai).
typedef InMemoryRecordingRepository = StoreRecordingRepository;

/// [RecordingRepository] trên [FamilyStore].
final class StoreRecordingRepository implements RecordingRepository {
  StoreRecordingRepository(this._store, this._media);

  final FamilyStore _store;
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
  Future<Result<void>> save(Recording r) => _store.commit(
    (c) => FamilyState(
      c.snapshot.copyWith(
        recordings: upsertBy(c.snapshot.recordings, r, (e) => e.id),
      ),
      c.reminders,
    ),
  );

  @override
  Future<Result<void>> delete(String id) async {
    // `async`: phần kiểm đồng bộ ném cũng thành Err (ADR-006, FIND-M2-03); phần
    // đồng bộ trước `await` vẫn chạy ngay lúc gọi nên thời điểm áp dụng không đổi.
    try {
      if (_find(_store.snapshot, id) == null) return const Ok(null);
      // Bản ghi xóa trước, tệp sau (chỉ khi không còn ai tham chiếu); đặt chỗ xóa
      // tệp ngay sau commit, không await giữa hai bước.
      return await _store.commitThenCleanUpMedia(
        (c) => _find(c.snapshot, id) == null
            ? null
            : FamilyState(
                c.snapshot.copyWith(
                  recordings: c.snapshot.recordings
                      .where((r) => r.id != id)
                      .toList(),
                ),
                c.reminders,
              ),
        _media,
      );
    } catch (e) {
      return Err(Unknown(e));
    }
  }
}
