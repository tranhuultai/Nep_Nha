import 'package:nepnha_core/nepnha_core.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'family_repository.dart';
import 'media_storage.dart';

part 'person_repository.g.dart';

/// Kho người và hôn nhân trong gia phả.
abstract interface class PersonRepository {
  /// Người theo id; không có → `Ok(null)`.
  Future<Result<Person?>> byId(String id);

  /// Mọi người theo thứ tự lưu.
  Future<Result<List<Person>>> all();

  /// Phát danh sách hiện tại ngay khi nghe, rồi mỗi lần đổi.
  Stream<List<Person>> watchAll();

  /// Phát người theo id (hoặc `null`) ngay khi nghe, rồi mỗi lần đổi.
  Stream<Person?> watchById(String id);

  /// Thêm hoặc cập nhật tại chỗ; cha/mẹ không tồn tại → `Err`.
  Future<Result<void>> save(Person p);

  /// Xóa người: con mất liên kết cha/mẹ, xóa hôn nhân, ngày mất, nguồn,
  /// ghi âm liên quan và tệp media chỉ thuộc các bản ghi đó (tệp còn bản ghi
  /// khác dùng thì giữ). Id không có → `Ok`; tệp đã mất vẫn `Ok`.
  ///
  /// `Err` sau khi bản ghi đã xóa = dọn media chưa xong
  /// (`Unknown(MediaCleanupIncomplete)`); tệp lỗi thành mồ côi, không rollback.
  Future<Result<void>> delete(String id);

  /// Phát danh sách hôn nhân ngay khi nghe, rồi mỗi lần đổi.
  Stream<List<Marriage>> watchMarriages();

  /// Thêm hoặc cập nhật hôn nhân; người không tồn tại → `Err`.
  Future<Result<void>> saveMarriage(Marriage m);

  /// Xóa hôn nhân theo id; không có vẫn `Ok`.
  Future<Result<void>> deleteMarriage(String id);
}

/// [PersonRepository] trên [InMemoryFamilyStore].
final class InMemoryPersonRepository implements PersonRepository {
  InMemoryPersonRepository(this._store, this._media);

  final InMemoryFamilyStore _store;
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
  Future<Result<void>> save(Person p) async => _store.update(
    (s) => s.copyWith(persons: upsertBy(s.persons, p, (e) => e.id)),
  );

  @override
  Future<Result<void>> delete(String id) async {
    try {
      final before = _store.snapshot;
      final person = before.personById(id);
      if (person == null) return const Ok(null);
      final removedRecordings = before.recordings
          .where((r) => r.tellerId == id || r.subjectId == id)
          .toList();

      final result = _store.update(
        (s) => s.copyWith(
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
      );
      if (result is Err<void>) return result;

      // Dữ liệu đã nhất quán; chỉ xóa tệp không còn ai tham chiếu.
      // Không await giữa commit và đặt chỗ xóa.
      return await _store.cleanUpUnreferencedMedia(_media, [
        ?person.photoPath,
        for (final r in removedRecordings) r.filePath,
      ]);
    } catch (e) {
      return Err(Unknown(e));
    }
  }

  @override
  Stream<List<Marriage>> watchMarriages() =>
      _store.watchSnapshot((s) => s.marriages);

  @override
  Future<Result<void>> saveMarriage(Marriage m) async => _store.update(
    (s) => s.copyWith(marriages: upsertBy(s.marriages, m, (e) => e.id)),
  );

  @override
  Future<Result<void>> deleteMarriage(String id) async => _store.update(
    (s) => s.marriages.any((m) => m.id == id)
        ? s.copyWith(marriages: s.marriages.where((m) => m.id != id).toList())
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

/// Kho người dùng chung.
@Riverpod(keepAlive: true)
PersonRepository personRepository(Ref ref) => InMemoryPersonRepository(
  ref.watch(inMemoryFamilyStoreProvider),
  ref.watch(mediaStorageProvider),
);
