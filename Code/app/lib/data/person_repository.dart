import 'package:nepnha/domain/repositories/person_repository.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'family_repository.dart';
import 'media_storage.dart';

export 'package:nepnha/domain/repositories/person_repository.dart'
    show PersonRepository;

part 'person_repository.g.dart';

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
