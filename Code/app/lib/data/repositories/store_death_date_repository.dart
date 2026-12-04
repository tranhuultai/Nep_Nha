import 'package:nepnha/data/models/family_state.dart';
import 'package:nepnha/data/repositories/list_ops.dart';
import 'package:nepnha/data/stores/family_store.dart';
import 'package:nepnha/domain/repositories/death_date_repository.dart';
import 'package:nepnha_core/nepnha_core.dart';

/// Tên cũ của [StoreDeathDateRepository] (tương thích ngược CP1; không phải lớp thứ hai).
typedef InMemoryDeathDateRepository = StoreDeathDateRepository;

/// [DeathDateRepository] trên [FamilyStore].
final class StoreDeathDateRepository implements DeathDateRepository {
  StoreDeathDateRepository(this._store);

  final FamilyStore _store;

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
  Future<Result<void>> save(DeathDate d) => _store.commit(
    (c) => FamilyState(
      c.snapshot.copyWith(
        deathDates: upsertBy(c.snapshot.deathDates, d, (e) => e.personId),
      ),
      c.reminders,
    ),
  );

  @override
  Future<Result<void>> delete(String personId) => _store.commit(
    (c) => _find(c.snapshot, personId) == null
        ? null
        : FamilyState(
            c.snapshot.copyWith(
              deathDates: c.snapshot.deathDates
                  .where((d) => d.personId != personId)
                  .toList(),
            ),
            c.reminders,
          ),
  );

  @override
  Stream<List<DateSource>> watchSources(String personId) =>
      _store.watchSnapshot(
        (s) => s.dateSources.where((d) => d.personId == personId).toList(),
      );

  @override
  Future<Result<void>> saveSource(DateSource source) => _store.commit(
    (c) => FamilyState(
      c.snapshot.copyWith(
        dateSources: upsertBy(c.snapshot.dateSources, source, (e) => e.id),
      ),
      c.reminders,
    ),
  );

  @override
  Future<Result<void>> deleteSource(String id) => _store.commit(
    (c) => c.snapshot.dateSources.any((d) => d.id == id)
        ? FamilyState(
            c.snapshot.copyWith(
              dateSources: c.snapshot.dateSources
                  .where((d) => d.id != id)
                  .toList(),
            ),
            c.reminders,
          )
        : null,
  );
}
