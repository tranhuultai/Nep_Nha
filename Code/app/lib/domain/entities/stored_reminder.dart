import 'package:nepnha_core/nepnha_core.dart';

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
