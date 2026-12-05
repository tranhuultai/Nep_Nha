import 'package:nepnha_core/nepnha_core.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../family_rules/controller/family_rules_controller.dart';
import '../../reminders/controller/notifications_providers.dart';
import '../ui/strings_vi.dart';

part 'today_controller.g.dart';

/// Quyền thông báo cho mục Cần xem (story 3.3 AC3); test override seam này.
@riverpod
Future<bool> notificationsAllowed(Ref ref) =>
    ref.watch(notificationsEnabledProvider.future);

typedef UpcomingGio = ({GioOccurrence gio, String name, SolarDate? tienThuong});

enum ReviewKind { confirmDate, personInfo, familyRule, notificationsOff }

typedef ReviewItem = ({ReviewKind kind, String? personId, String name});

typedef TodayView = ({
  SolarDate today,
  LunarDate lunar,
  CanChi canChiYear,
  List<UpcomingGio> gio,
  List<HolidayOccurrence> holidays,
  List<ReviewItem> review,
});

/// Tên hiển thị; người chưa rõ tên hoặc tên rỗng → "Chưa rõ tên".
String displayName(Person? p) =>
    p == null || p.isUnknownName || p.fullName.isEmpty
    ? TodayStrings.unknownName
    : p.fullName;

/// "Hôm nay" theo giờ Việt Nam của [clock].
SolarDate vnToday(Clock clock) {
  final now = clock.nowUtc().add(const Duration(hours: 7));
  return SolarDate(now.year, now.month, now.day);
}

@riverpod
Future<TodayView> todayController(Ref ref) async {
  final today = vnToday(ref.watch(familyClockProvider));
  final snapshot = await ref.watch(familyRulesSnapshotProvider.future);
  final schedule = await ref.watch(familyScheduleProvider.future);
  final allowed = await ref.watch(notificationsAllowedProvider.future);
  // toLunar ném RangeError ngoài 1900–2100: báo lỗi có kiểu thay vì lỗi lập trình (K18, ADR-006).
  if (today.year < 1900 || today.year > 2100) {
    throw const InvalidLunarDate(InvalidLunarDateReason.outOfSupportedRange);
  }
  final lunar = toLunar(today, CalendarTz.utc7);

  bool fromToday(SolarDate d) => d.compareTo(today) >= 0;
  int byDate(SolarDate a, SolarDate b) => a.compareTo(b);

  final upcoming =
      schedule.gio
          .where((g) => g.kind == GioKind.gio && fromToday(g.solarDate))
          .toList()
        ..sort((a, b) => byDate(a.solarDate, b.solarDate));
  final gio = [
    for (final g in upcoming.take(5))
      (
        gio: g,
        name: displayName(snapshot.personById(g.personId)),
        tienThuong: schedule.gio
            .where(
              (t) =>
                  t.kind == GioKind.tienThuong &&
                  t.personId == g.personId &&
                  t.lunarYear == g.lunarYear,
            )
            .firstOrNull
            ?.solarDate,
      ),
  ];

  final hs = schedule.holidays.where((h) => fromToday(h.solarDate)).toList()
    ..sort((a, b) => byDate(a.solarDate, b.solarDate));

  final review = <ReviewItem>[
    for (final d in snapshot.deathDates)
      if ((d.status == DateStatus.needsConfirmation ||
              d.status == DateStatus.estimated) &&
          snapshot.personById(d.personId) != null)
        (
          kind: ReviewKind.confirmDate,
          personId: d.personId,
          name: displayName(snapshot.personById(d.personId)),
        ),
    for (final p in snapshot.persons)
      if (p.needsInfo)
        (kind: ReviewKind.personInfo, personId: p.id, name: displayName(p)),
    // Giỗ chờ quy tắc ngày 30/tháng nhuận không có trong lịch: nhắc ở đây để không biến mất.
    for (final n in schedule.needs)
      (
        kind: ReviewKind.familyRule,
        personId: n.personId,
        name: displayName(snapshot.personById(n.personId)),
      ),
    if (!allowed) (kind: ReviewKind.notificationsOff, personId: null, name: ''),
  ];

  return (
    today: today,
    lunar: lunar,
    canChiYear: canChiOfYear(lunar.year),
    gio: gio,
    holidays: hs.take(5).toList(),
    review: review,
  );
}
