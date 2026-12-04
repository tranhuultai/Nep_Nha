import 'package:nepnha_core/nepnha_core.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../family_rules/controller/family_rules_controller.dart';
import '../../today/controller/today_controller.dart';

part 'calendar_controller.g.dart';

typedef CalendarDay = ({
  SolarDate solar,
  LunarDate lunar,
  bool isToday,
  List<GioOccurrence> gio,
  List<HolidayOccurrence> holidays,
});

/// [days] = ngày 1..cuối tháng; [names]: personId → tên hiển thị.
typedef CalendarMonth = ({
  int year,
  int month,
  List<CalendarDay> days,
  Map<String, String> names,
});

// toLunar chỉ hỗ trợ 1900–2100 (ném RangeError ngoài khoảng): kẹp tháng xem.
const _first = 1901 * 12;
const _last = 2099 * 12 + 11;

/// Tháng đang xem trên màn Lịch.
@riverpod
class CalendarController extends _$CalendarController {
  @override
  ({int year, int month}) build() {
    final t = vnToday(ref.read(familyClockProvider));
    return _at(t.year * 12 + t.month - 1);
  }

  int get _index => state.year * 12 + state.month - 1;

  ({int year, int month}) _at(int i) {
    final c = i.clamp(_first, _last);
    return (year: c ~/ 12, month: c % 12 + 1);
  }

  bool get canGoBack => _index > _first;
  bool get canGoForward => _index < _last;

  void next() => state = _at(_index + 1);
  void previous() => state = _at(_index - 1);
  void show(int year, int month) => state = _at(year * 12 + month - 1);
}

/// Ngày dương, âm, giỗ (từ lịch theo nếp nhà) và lễ tết của tháng đang xem.
@riverpod
Future<CalendarMonth> calendarMonth(Ref ref) async {
  final (:year, :month) = ref.watch(calendarControllerProvider);
  final today = vnToday(ref.watch(familyClockProvider));
  final snapshot = await ref.watch(familyRulesSnapshotProvider.future);

  final count = DateTime.utc(year, month + 1, 0).day;
  final solars = [for (var d = 1; d <= count; d++) SolarDate(year, month, d)];
  final lunars = [for (final s in solars) toLunar(s, CalendarTz.utc7)];
  // Giỗ tính theo tháng đang xem (không theo cửa sổ 20 năm từ hôm nay):
  // bắt đầu trước ~1 năm để có giỗ năm âm trước rơi vào tháng này (ngày 30
  // dời sang mùng 1, tiên thường hôm trước).
  final from = _AtClock(
    DateTime.utc(year, month).subtract(const Duration(days: 365)),
  );
  final persons = {for (final p in snapshot.persons) p.id: p};
  final gio = [
    for (final d in snapshot.deathDates)
      if (persons[d.personId] case final p?)
        if (gioSchedule(p, d, snapshot.familyRules, clock: from, years: 4)
            case GioScheduled(:final occurrences))
          ...occurrences,
  ];
  // Lễ tết tính theo tháng đang xem để chuyển tới năm nào cũng đúng.
  final hs = [
    for (final y in {lunars.first.year, lunars.last.year})
      ...holidays(y, snapshot.familyRules),
  ];

  return (
    year: year,
    month: month,
    days: [
      for (var i = 0; i < count; i++)
        (
          solar: solars[i],
          lunar: lunars[i],
          isToday: solars[i] == today,
          gio: [
            for (final g in gio)
              if (g.solarDate == solars[i]) g,
          ],
          holidays: [
            for (final h in hs)
              if (h.solarDate == solars[i]) h,
          ],
        ),
    ],
    names: {for (final p in snapshot.persons) p.id: displayName(p)},
  );
}

final class _AtClock implements Clock {
  const _AtClock(this._t);
  final DateTime _t;
  @override
  DateTime nowUtc() => _t;
}
