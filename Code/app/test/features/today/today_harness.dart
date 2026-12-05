// Story 3.2 · tiện ích dùng chung cho test màn Hôm nay và Lịch (không phải file test, chỉ được import).
// Dữ liệu chỉ từ sampleFamily() (nhân vật hư cấu) và tc17Family(); ngày mong đợi tính bằng lõi.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/app.dart';
import 'package:nepnha/app/router.dart';
import 'package:nepnha/presentation/auth/controller/auth_providers.dart';
import 'package:nepnha/features/family_rules/controller/family_rules_controller.dart';
import 'package:nepnha/features/reminders/controller/reminders_controller.dart';
import 'package:nepnha/features/today/controller/today_controller.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/fakes.dart';
import 'package:nepnha/services/notification_service.dart' show vnTimeZone;
import 'package:nepnha_core/testing/sample_family.dart';

import '../family_rules/family_rules_harness.dart';
import '../reminders/fake_port.dart';
import '../../support/fake_auth.dart';

export '../family_rules/family_rules_harness.dart';

/// 10 giờ sáng giờ Việt Nam ngày 10/01/2027 (năm âm 2026, tháng Chạp).
FixedClock defaultClock() => FixedClock(DateTime.utc(2027, 1, 10, 3));

/// Mở cả app tại [location] với kho [snapshot] (mặc định sampleFamily) và đồng hồ [clock].
Future<ProviderContainer> pumpNepNha(
  WidgetTester tester, {
  required String location,
  FamilySnapshot? snapshot,
  Clock? clock,
  bool notificationsAllowed = true,
  Size size = const Size(480, 1600),
  double textScale = 1,
  List<Override> overrides = const [],
  FakePort? port,
  FakeAuthService? auth,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  if (textScale != 1) {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        storeOverride(snapshot ?? sampleFamily()),
        familyClockProvider.overrideWithValue(clock ?? defaultClock()),
        notificationsAllowedProvider.overrideWith(
          (ref) async => notificationsAllowed,
        ),
        // Không gọi plugin thông báo/múi giờ thật trong test (story 3.3).
        notificationsPortProvider.overrideWithValue(port ?? FakePort()),
        deviceTimeZoneProvider.overrideWith((ref) async => vnTimeZone),
        authServiceProvider.overrideWithValue(
          auth ?? FakeAuthService.signedIn(),
        ),
        routerProvider.overrideWith(
          (ref) => buildRouter(ref: ref, initialLocation: location),
        ),
        ...overrides,
      ],
      child: const NepNhaApp(),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.byType(NepNhaApp)));
}

/// [s] với nếp nhà đổi tiên thường/lễ tết; copyWith giữ nguyên day30Rule, leapMonthRule (kể cả null).
FamilySnapshot withRules(
  FamilySnapshot s, {
  bool? tienThuong,
  List<String>? holidays,
}) => s.copyWith(
  familyRules: s.familyRules.copyWith(
    tienThuongEnabled: tienThuong,
    holidaysEnabled: holidays,
  ),
);

/// Gia đình không có ngày mất, không ai cần bổ sung, không bật lễ tết.
FamilySnapshot emptyFamily() {
  final s = sampleFamily();
  return s.copyWith(
    deathDates: [],
    dateSources: [],
    persons: [for (final p in s.persons) p.copyWith(needsInfo: false)],
    familyRules: s.familyRules.copyWith(holidaysEnabled: []),
  );
}

/// Danh sách cuộn chính của màn có Scaffold [screen] (`stub-today` / `stub-calendar`).
Finder screenScrollable(Key screen) => find
    .descendant(of: find.byKey(screen), matching: find.byType(Scrollable))
    .first;

/// Về đầu danh sách rồi cuộn xuống tới khi thấy [key] (ListView dựng lười).
Future<void> scrollTo(
  WidgetTester tester,
  Key key, {
  required Key screen,
}) async {
  await tester.drag(screenScrollable(screen), const Offset(0, 20000));
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(
    find.byKey(key),
    150,
    scrollable: screenScrollable(screen),
  );
  await tester.pumpAndSettle();
}

/// Cuộn từ đầu tới cuối danh sách của [screen], gọi [check] ở mỗi nấc.
Future<void> scrollThrough(
  WidgetTester tester, {
  required Key screen,
  required void Function() check,
}) async {
  await tester.drag(screenScrollable(screen), const Offset(0, 20000));
  await tester.pumpAndSettle();
  check();
  for (var i = 0; i < 40; i++) {
    final pos = tester
        .state<ScrollableState>(screenScrollable(screen))
        .position;
    if (pos.pixels >= pos.maxScrollExtent) break;
    await tester.drag(screenScrollable(screen), const Offset(0, -300));
    await tester.pumpAndSettle();
    check();
  }
}

/// Toàn bộ chữ trong widget có [key] (kể cả chính nó), nối bằng dấu cách.
String textOf(WidgetTester tester, Key key) => tester
    .widgetList<Text>(
      find.descendant(
        of: find.byKey(key),
        matching: find.byType(Text),
        matchRoot: true,
      ),
    )
    .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '')
    .join(' ');

/// "Hôm nay" theo giờ Việt Nam của [c].
SolarDate todayOf(Clock c) {
  final now = c.nowUtc().add(const Duration(hours: 7));
  return SolarDate(now.year, now.month, now.day);
}

SolarDate solarOf(LunarDate l) => switch (toSolar(l, CalendarTz.utc7)) {
  Ok(:final value) => value,
  Err() => throw StateError('Ngày âm không tồn tại: $l'),
};

SolarDate dayBefore(SolarDate d) {
  final t = DateTime.utc(d.year, d.month, d.day - 1);
  return SolarDate(t.year, t.month, t.day);
}

/// dd/MM/yyyy
String dmy(SolarDate d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

/// dd/MM
String dm(SolarDate d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

/// Tháng dương đầu tiên từ 2025-01 có ngày là mùng 1 tháng âm nhuận (tính bằng lõi).
({int year, int month, SolarDate day}) firstLeapMonthStart() {
  for (var y = 2025; y < 2100; y++) {
    for (var m = 1; m <= 12; m++) {
      final n = DateTime.utc(y, m + 1, 0).day;
      for (var d = 1; d <= n; d++) {
        final s = SolarDate(y, m, d);
        final l = toLunar(s, CalendarTz.utc7);
        if (l.isLeap && l.day == 1) return (year: y, month: m, day: s);
      }
    }
  }
  throw StateError('Không tìm thấy mùng 1 tháng nhuận');
}

/// Tháng 6 hàng đầu tiên từ 2027-01: 31 ngày, mùng 1 là Chủ nhật (tuần bắt đầu Thứ Hai).
({int year, int month}) firstSixRowMonth() {
  for (var y = 2027; y < 2100; y++) {
    for (var m = 1; m <= 12; m++) {
      if (DateTime.utc(y, m, 1).weekday == DateTime.sunday &&
          DateTime.utc(y, m + 1, 0).day == 31) {
        return (year: y, month: m);
      }
    }
  }
  throw StateError('Không có tháng 6 hàng');
}

/// Mọi occurrence lõi sinh cho [s] (gioSchedule của từng ngày mất có người).
List<GioOccurrence> coreGio(FamilySnapshot s, Clock c) => [
  for (final d in s.deathDates)
    if (s.personById(d.personId) case final p?)
      if (gioSchedule(p, d, s.familyRules, clock: c) case GioScheduled(
        :final occurrences,
      ))
        ...occurrences,
];

/// Lần giỗ chính đầu tiên từ hôm nay (giờ VN) của [personId], theo lõi.
GioOccurrence nextGio(FamilySnapshot s, String personId, Clock c) {
  final today = todayOf(c);
  final list =
      coreGio(s, c)
          .where(
            (g) =>
                g.personId == personId &&
                g.kind == GioKind.gio &&
                g.solarDate.compareTo(today) >= 0,
          )
          .toList()
        ..sort((a, b) => a.solarDate.compareTo(b.solarDate));
  return list.first;
}
