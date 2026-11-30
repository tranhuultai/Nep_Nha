import 'package:nepnha_core/nepnha_core.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'family_repository.dart';

part 'reminder_repository.g.dart';

/// Loại nhắc: giỗ một người hoặc ngày lễ.
enum ReminderKind { gio, holiday }

/// Một nhắc đã lưu (bảng `reminder`, architecture §5). Model phía app vì lõi
/// chỉ có `PlannedReminder` không có id/kind/scheduled.
final class StoredReminder {
  StoredReminder({
    required this.id,
    required this.kind,
    this.personId,
    required this.solarDate,
    required this.offsetDays,
    required this.scheduled,
  });

  /// UUID v4 (ADR-007).
  final String id;
  final ReminderKind kind;

  /// Người được nhắc giỗ; `null` với nhắc ngày lễ.
  final String? personId;
  final SolarDate solarDate;

  /// Số ngày lệch so với ngày chính (ví dụ -1 = hôm trước).
  final int offsetDays;

  /// Đã đặt thông báo hệ thống chưa.
  final bool scheduled;

  /// Bản sao với các trường được truyền; không xóa được [personId] về `null`.
  StoredReminder copyWith({
    String? id,
    ReminderKind? kind,
    String? personId,
    SolarDate? solarDate,
    int? offsetDays,
    bool? scheduled,
  }) => StoredReminder(
    id: id ?? this.id,
    kind: kind ?? this.kind,
    personId: personId ?? this.personId,
    solarDate: solarDate ?? this.solarDate,
    offsetDays: offsetDays ?? this.offsetDays,
    scheduled: scheduled ?? this.scheduled,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StoredReminder &&
          other.id == id &&
          other.kind == kind &&
          other.personId == personId &&
          other.solarDate == solarDate &&
          other.offsetDays == offsetDays &&
          other.scheduled == scheduled;

  @override
  int get hashCode =>
      Object.hash(id, kind, personId, solarDate, offsetDays, scheduled);

  @override
  String toString() =>
      'StoredReminder($id, $kind, $personId, $solarDate, '
      '$offsetDays, $scheduled)';
}

/// Kho nhắc đã lưu.
abstract interface class ReminderRepository {
  /// Mọi nhắc theo thứ tự lưu.
  Future<Result<List<StoredReminder>>> all();

  /// Phát danh sách hiện tại ngay khi nghe, rồi mỗi lần đổi.
  Stream<List<StoredReminder>> watchAll();

  /// Thêm hoặc cập nhật tại chỗ theo id.
  Future<Result<void>> save(StoredReminder r);

  /// Xóa theo id; không có vẫn `Ok`.
  Future<Result<void>> delete(String id);

  /// Thay toàn bộ; id trùng → `Err`, dữ liệu cũ giữ nguyên.
  Future<Result<void>> replaceAll(List<StoredReminder> rs);
}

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
    return _store.updateReminders(
      (rs) => rs.where((r) => r.id != id).toList(),
    );
  }

  @override
  Future<Result<void>> replaceAll(List<StoredReminder> rs) async =>
      _store.updateReminders((_) => rs);
}

/// Kho nhắc dùng chung.
@Riverpod(keepAlive: true)
ReminderRepository reminderRepository(Ref ref) =>
    InMemoryReminderRepository(ref.watch(inMemoryFamilyStoreProvider));
