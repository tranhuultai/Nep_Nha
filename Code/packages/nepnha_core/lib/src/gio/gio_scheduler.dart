import 'package:equatable/equatable.dart';
import 'package:nepnha_core/nepnha_core.dart';

import 'solar_math.dart';

/// Giỗ chính hay lễ tiên thường hôm trước (BR-07).
enum GioKind { gio, tienThuong }

final class GioOccurrence extends Equatable {
  const GioOccurrence({
    required this.personId,
    required this.kind,
    required this.lunarYear,
    required this.lunarDate,
    required this.solarDate,
  });

  final String personId;
  final GioKind kind;
  final int lunarYear;
  final LunarDate lunarDate;
  final SolarDate solarDate;

  @override
  List<Object?> get props => [personId, kind, lunarYear, lunarDate, solarDate];
}

/// Quy tắc nhà chưa chọn: ngày 30 tháng thiếu (BR-05) hay tháng nhuận (BR-06).
enum FamilyRuleKind { day30, leapMonth }

sealed class GioScheduleResult {
  const GioScheduleResult();
}

final class GioScheduled extends GioScheduleResult {
  const GioScheduled(this.occurrences);
  final List<GioOccurrence> occurrences;
}

/// Cần gia đình chọn quy tắc; [lunarYear] là năm âm đầu tiên bị ảnh hưởng,
/// [suggested] là phương án tính sẵn của năm đó.
final class NeedsFamilyRule extends GioScheduleResult {
  const NeedsFamilyRule(this.kind, this.lunarYear, this.suggested);
  final FamilyRuleKind kind;
  final int lunarYear;
  final LunarDate suggested;
}

bool _exists(LunarDate l) => toSolar(l, CalendarTz.utc7) is Ok<SolarDate>;

/// Lịch giỗ [years] năm âm từ năm âm của hôm nay. Chỉ confirmed/variant sinh lịch (BR-03);
/// âm sang dương luôn theo UTC+7, bỏ qua [DeathDate.calendarTz] (BR-04).
GioScheduleResult gioSchedule(
  Person p,
  DeathDate d,
  FamilyRules r, {
  required Clock clock,
  int years = 20,
}) {
  final death = d.lunarDate;
  if ((d.status != DateStatus.confirmed && d.status != DateStatus.variant) ||
      death == null) {
    return const GioScheduled([]);
  }
  final now = clock.nowUtc().add(const Duration(hours: 7));
  // toLunar chỉ hỗ trợ 1900-2100 và ném RangeError ngoài phạm vi (ADR-006: không ném qua ranh giới).
  if (now.year < 1900 || now.year > 2100) return const GioScheduled([]);
  final start = toLunar(
    SolarDate(now.year, now.month, now.day),
    CalendarTz.utc7,
  ).year;
  final out = <GioOccurrence>[];
  for (var y = start; y < start + years; y++) {
    var isLeap = death.isLeap;
    if (isLeap) {
      final hasLeap = _exists(LunarDate(y, death.month, 1, isLeap: true));
      if (hasLeap && r.leapMonthRule == null) {
        return NeedsFamilyRule(
          FamilyRuleKind.leapMonth,
          y,
          LunarDate(y, death.month, death.day),
        );
      }
      isLeap = hasLeap && r.leapMonthRule == LeapMonthRule.leapMonthWhenPresent;
    }
    var day = LunarDate(y, death.month, death.day, isLeap: isLeap);
    if (!_exists(day)) {
      if (day.day != 30) continue; // ngoài phạm vi hỗ trợ
      switch (r.day30Rule) {
        case null:
          return NeedsFamilyRule(
            FamilyRuleKind.day30,
            y,
            day.copyWith(day: 29),
          );
        case Day30Rule.lastDayOfMonth:
          day = day.copyWith(day: 29);
        case Day30Rule.firstDayOfNextMonth:
          // Sau tháng thường m có thể là tháng nhuận m; sau tháng nhuận hay tháng 12 thì không.
          final nextLeap =
              !isLeap && _exists(LunarDate(y, day.month, 1, isLeap: true));
          day = day.month == 12 && !isLeap
              ? LunarDate(y + 1, 1, 1)
              : LunarDate(
                  y,
                  nextLeap ? day.month : day.month + 1,
                  1,
                  isLeap: nextLeap,
                );
      }
    }
    final solar = toSolar(day, CalendarTz.utc7);
    if (solar is! Ok<SolarDate>) continue;
    out.add(
      GioOccurrence(
        personId: p.id,
        kind: GioKind.gio,
        lunarYear: y,
        lunarDate: day,
        solarDate: solar.value,
      ),
    );
    final eve = addDays(solar.value, -1);
    if (r.tienThuongEnabled && eve.year >= 1900) {
      out.add(
        GioOccurrence(
          personId: p.id,
          kind: GioKind.tienThuong,
          lunarYear: y,
          lunarDate: toLunar(eve, CalendarTz.utc7),
          solarDate: eve,
        ),
      );
    }
  }
  return GioScheduled(out);
}
