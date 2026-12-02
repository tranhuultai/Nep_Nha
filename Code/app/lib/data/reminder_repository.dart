import 'package:nepnha/domain/entities/stored_reminder.dart';
import 'package:nepnha/domain/repositories/reminder_repository.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'family_repository.dart';

export 'package:nepnha/domain/entities/stored_reminder.dart'
    show ReminderKind, StoredReminder;
export 'package:nepnha/domain/repositories/reminder_repository.dart'
    show ReminderRepository;

part 'reminder_repository.g.dart';

/// [ReminderRepository] trên [InMemoryFamilyStore].
final class InMemoryReminderRepository implements ReminderRepository {
  InMemoryReminderRepository(this._store);

  final InMemoryFamilyStore _store;

  @override
  Future<Result<List<StoredReminder>>> all() async => Ok(_store.reminders);

  @override
  Stream<List<StoredReminder>> watchAll() => _store.watchReminders();

  @override
  Future<Result<void>> save(StoredReminder r) async =>
      _store.updateReminders((rs) => upsertBy(rs, r, (e) => e.id));

  @override
  Future<Result<void>> delete(String id) async {
    if (!_store.reminders.any((r) => r.id == id)) return const Ok(null);
    return _store.updateReminders((rs) => rs.where((r) => r.id != id).toList());
  }

  @override
  Future<Result<void>> replaceAll(List<StoredReminder> rs) async =>
      _store.updateReminders((_) => rs);
}

/// Kho nhắc dùng chung.
@Riverpod(keepAlive: true)
ReminderRepository reminderRepository(Ref ref) =>
    InMemoryReminderRepository(ref.watch(inMemoryFamilyStoreProvider));
