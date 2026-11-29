import 'package:equatable/equatable.dart';
import 'package:nepnha_core/nepnha_core.dart';

import 'solar_math.dart';

final class PlannedReminder extends Equatable {
  const PlannedReminder({
    required this.refId,
    required this.eventDate,
    required this.offsetDays,
    required this.notifyDate,
    required this.hour,
  });

  /// personId (giỗ) hoặc id lễ.
  final String refId;
  final SolarDate eventDate;
  final int offsetDays;
  final SolarDate notifyDate;
  final int hour;

  @override
  List<Object?> get props => [refId, eventDate, offsetDays, notifyDate, hour];
}

/// Nhắc trước 7, 3, 1 ngày và đúng ngày, giữ notifyDate trong [from, from + days). Tiên thường không nhắc.
List<PlannedReminder> planReminders(
  List<GioOccurrence> gio,
  List<HolidayOccurrence> holidays, {
  required SolarDate from,
  required FamilyRules rules,
  int days = 60,
}) {
  final end = addDays(from, days);
  final events = [
    for (final g in gio)
      if (g.kind == GioKind.gio) (g.personId, g.solarDate),
    for (final h in holidays) (h.id, h.solarDate),
  ];
  final out = [
    for (final (ref, date) in events)
      for (final off in const [7, 3, 1, 0])
        if (addDays(date, -off).compareTo(from) >= 0 &&
            addDays(date, -off).compareTo(end) < 0)
          PlannedReminder(
            refId: ref,
            eventDate: date,
            offsetDays: off,
            notifyDate: addDays(date, -off),
            hour: rules.reminderHour,
          ),
  ];
  // Dart sort không ổn định: thêm khóa phụ để thứ tự tất định.
  out.sort((a, b) {
    final c = a.notifyDate.compareTo(b.notifyDate);
    return c != 0 ? c : b.offsetDays - a.offsetDays;
  });
  return out;
}
