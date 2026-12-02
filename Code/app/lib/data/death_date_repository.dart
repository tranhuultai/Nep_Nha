import 'package:nepnha/domain/repositories/death_date_repository.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'family_repository.dart';

export 'package:nepnha/domain/repositories/death_date_repository.dart'
    show DeathDateRepository;

part 'death_date_repository.g.dart';

/// [DeathDateRepository] trên [InMemoryFamilyStore].
final class InMemoryDeathDateRepository implements DeathDateRepository {
  InMemoryDeathDateRepository(this._store);

  final InMemoryFamilyStore _store;

  static DeathDate? _find(FamilySnapshot s, String personId) {
    for (final d in s.deathDates) {
      if (d.personId == personId) return d;
    }
    return null;
  }

  @override
  Future<Result<DeathDate?>> byPerson(String personId) async =>
      Ok(_find(_store.snapshot, personId));

  @override
  Stream<DeathDate?> watchByPerson(String personId) =>
      _store.watchSnapshot((s) => _find(s, personId));

  @override
  Stream<List<DeathDate>> watchAll() =>
      _store.watchSnapshot((s) => s.deathDates);

  @override
  Future<Result<void>> save(DeathDate d) async => _store.update(
    (s) => s.copyWith(deathDates: upsertBy(s.deathDates, d, (e) => e.personId)),
  );

  @override
  Future<Result<void>> delete(String personId) async => _store.update(
    (s) => _find(s, personId) == null
        ? null
        : s.copyWith(
            deathDates: s.deathDates
                .where((d) => d.personId != personId)
                .toList(),
          ),
  );

  @override
  Stream<List<DateSource>> watchSources(String personId) =>
      _store.watchSnapshot(
        (s) => s.dateSources.where((d) => d.personId == personId).toList(),
      );

  @override
  Future<Result<void>> saveSource(DateSource source) async => _store.update(
    (s) =>
        s.copyWith(dateSources: upsertBy(s.dateSources, source, (e) => e.id)),
  );

  @override
  Future<Result<void>> deleteSource(String id) async => _store.update(
    (s) => s.dateSources.any((d) => d.id == id)
        ? s.copyWith(
            dateSources: s.dateSources.where((d) => d.id != id).toList(),
          )
        : null,
  );
}

/// Kho ngày mất dùng chung.
@Riverpod(keepAlive: true)
DeathDateRepository deathDateRepository(Ref ref) =>
    InMemoryDeathDateRepository(ref.watch(inMemoryFamilyStoreProvider));
