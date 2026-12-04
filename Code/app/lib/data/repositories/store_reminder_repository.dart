import 'package:nepnha/data/models/family_state.dart';
import 'package:nepnha/data/repositories/list_ops.dart';
import 'package:nepnha/data/stores/family_store.dart';
import 'package:nepnha/domain/entities/stored_reminder.dart';
import 'package:nepnha/domain/repositories/reminder_repository.dart';
import 'package:nepnha_core/nepnha_core.dart';

/// Tên cũ của [StoreReminderRepository] (tương thích ngược CP1; không phải lớp thứ hai).
typedef InMemoryReminderRepository = StoreReminderRepository;

/// [ReminderRepository] trên [FamilyStore].
final class StoreReminderRepository implements ReminderRepository {
  StoreReminderRepository(this._store);

  final FamilyStore _store;

  @override
  Future<Result<List<StoredReminder>>> all() async => Ok(_store.reminders);

  @override
  Stream<List<StoredReminder>> watchAll() => _store.watchReminders();

  @override
  Future<Result<void>> save(StoredReminder r) => _store.commit(
    (c) => FamilyState(c.snapshot, upsertBy(c.reminders, r, (e) => e.id)),
  );

  @override
  Future<Result<void>> delete(String id) async {
    if (!_store.reminders.any((r) => r.id == id)) return const Ok(null);
    return _store.commit(
      (c) => FamilyState(
        c.snapshot,
        c.reminders.where((r) => r.id != id).toList(),
      ),
    );
  }

  @override
  Future<Result<void>> replaceAll(List<StoredReminder> rs) =>
      // `List.of` luôn tạo instance mới nên danh sách truyền lại CHÍNH danh sách
      // hiện hành vẫn được sao chép, kiểm id và phát một lần như CP1.
      _store.commit((c) => FamilyState(c.snapshot, List.of(rs)));
}
