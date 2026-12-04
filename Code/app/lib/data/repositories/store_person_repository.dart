import 'package:nepnha/data/models/family_state.dart';
import 'package:nepnha/data/repositories/list_ops.dart';
import 'package:nepnha/data/stores/family_store.dart';
import 'package:nepnha/domain/repositories/media_storage.dart';
import 'package:nepnha/domain/repositories/person_repository.dart';
import 'package:nepnha_core/nepnha_core.dart';

/// Tên cũ của [StorePersonRepository] (tương thích ngược CP1; không phải lớp thứ hai).
typedef InMemoryPersonRepository = StorePersonRepository;

/// [PersonRepository] trên [FamilyStore].
final class StorePersonRepository implements PersonRepository {
  StorePersonRepository(this._store, this._media);

  final FamilyStore _store;
  final MediaStorage _media;

  @override
  Future<Result<Person?>> byId(String id) async =>
      Ok(_store.snapshot.personById(id));

  @override
  Future<Result<List<Person>>> all() async => Ok(_store.snapshot.persons);

  @override
  Stream<List<Person>> watchAll() => _store.watchSnapshot((s) => s.persons);

  @override
  Stream<Person?> watchById(String id) =>
      _store.watchSnapshot((s) => s.personById(id));

  @override
  Future<Result<void>> save(Person p) => _store.commit(
    (c) => FamilyState(
      c.snapshot.copyWith(
        persons: upsertBy(c.snapshot.persons, p, (e) => e.id),
      ),
      c.reminders,
    ),
  );

  @override
  Future<Result<void>> delete(String id) async {
    // `async`: phần kiểm đồng bộ ném cũng thành Err (ADR-006, FIND-M2-03); phần
    // đồng bộ trước `await` vẫn chạy ngay lúc gọi nên thời điểm áp dụng không đổi.
    try {
      if (_store.snapshot.personById(id) == null) return const Ok(null);
      // Bản ghi xóa trước, tệp sau; đặt chỗ xóa tệp ngay sau commit (không await
      // giữa commit và đặt chỗ). Xóa người xóa luôn nhắc của người đó trong CÙNG
      // commit (Q2, khớp FK CASCADE của DB).
      return await _store.commitThenCleanUpMedia((c) {
        final s = c.snapshot;
        if (s.personById(id) == null) return null;
        return FamilyState(
          s.copyWith(
            persons: [
              for (final p in s.persons)
                if (p.id != id) _unlinkParent(p, id),
            ],
            marriages: s.marriages
                .where((m) => m.personAId != id && m.personBId != id)
                .toList(),
            deathDates: s.deathDates.where((d) => d.personId != id).toList(),
            dateSources: s.dateSources.where((d) => d.personId != id).toList(),
            recordings: s.recordings
                .where((r) => r.tellerId != id && r.subjectId != id)
                .toList(),
          ),
          c.reminders.any((r) => r.personId == id)
              ? c.reminders.where((r) => r.personId != id).toList()
              : c.reminders,
        );
      }, _media);
    } catch (e) {
      return Err(Unknown(e));
    }
  }

  @override
  Stream<List<Marriage>> watchMarriages() =>
      _store.watchSnapshot((s) => s.marriages);

  @override
  Future<Result<void>> saveMarriage(Marriage m) => _store.commit(
    (c) => FamilyState(
      c.snapshot.copyWith(
        marriages: upsertBy(c.snapshot.marriages, m, (e) => e.id),
      ),
      c.reminders,
    ),
  );

  @override
  Future<Result<void>> deleteMarriage(String id) => _store.commit(
    (c) => c.snapshot.marriages.any((m) => m.id == id)
        ? FamilyState(
            c.snapshot.copyWith(
              marriages: c.snapshot.marriages.where((m) => m.id != id).toList(),
            ),
            c.reminders,
          )
        : null,
  );
}

/// Dựng lại [p] với cha/mẹ là [removedId] thành `null` (copyWith không xóa được null).
Person _unlinkParent(Person p, String removedId) {
  if (p.fatherId != removedId && p.motherId != removedId) return p;
  return Person(
    id: p.id,
    fullName: p.fullName,
    isUnknownName: p.isUnknownName,
    gender: p.gender,
    fatherId: p.fatherId == removedId ? null : p.fatherId,
    motherId: p.motherId == removedId ? null : p.motherId,
    birthOrder: p.birthOrder,
    birthYear: p.birthYear,
    hometown: p.hometown,
    burialPlace: p.burialPlace,
    biography: p.biography,
    photoPath: p.photoPath,
    isLiving: p.isLiving,
    isSelf: p.isSelf,
    needsInfo: p.needsInfo,
  );
}
