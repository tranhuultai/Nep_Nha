// Story 3.2 · CalendarController + calendarMonthProvider (plan 3.2 §Interfaces). Viết từ AC trước khi có mã (RED).
// AC2 tháng mặc định, chuyển tháng, ngày âm mỗi ngày; AC3 khớp GioScheduler 12 tháng 2027 và TC15
// (Tết 06/02/2027, Thanh minh 05/04/2027, ông Công ông Táo 19/01/2028 — giá trị spec, gõ tay);
// edge: mùng 1 tháng nhuận, không có giỗ; Review Focus 3 biên 1901-01 / 2099-12.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/features/calendar/controller/calendar_controller.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/fakes.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import '../today/today_harness.dart';

const _tc15 = ['tet-nguyen-dan', 'thanh-minh', 'ong-cong-ong-tao'];

ProviderContainer _container({FamilySnapshot? snapshot, Clock? clock}) {
  final c = makeFamilyContainer(
    snapshot: snapshot,
    clock: clock ?? defaultClock(),
  );
  c.listen(calendarControllerProvider, (_, _) {});
  c.listen(calendarMonthProvider, (_, _) {});
  return c;
}

Future<CalendarMonth> _month(ProviderContainer c, [int? y, int? m]) async {
  if (y != null && m != null) {
    c.read(calendarControllerProvider.notifier).show(y, m);
  }
  await flush();
  return c.read(calendarMonthProvider.future);
}

({int year, int month}) _ym(ProviderContainer c) =>
    c.read(calendarControllerProvider);

Set<int> _daysWith(CalendarMonth m, bool Function(CalendarDay d) test) => {
  for (final d in m.days)
    if (test(d)) d.solar.day,
};

void main() {
  test(
    'AC2 tháng mặc định là tháng hôm nay; next, previous chuyển tháng',
    () async {
      final c = _container();

      expect(_ym(c), (year: 2027, month: 1));
      final m = await _month(c);
      expect((m.year, m.month), (2027, 1));

      c.read(calendarControllerProvider.notifier).next();
      expect(_ym(c), (year: 2027, month: 2));
      c.read(calendarControllerProvider.notifier).previous();
      c.read(calendarControllerProvider.notifier).previous();
      expect(_ym(c), (year: 2026, month: 12));
      final dec = await _month(c);
      expect((dec.year, dec.month), (2026, 12));
      expect(dec.days, hasLength(31));
    },
  );

  test(
    'AC2 tháng mặc định theo giờ VN: 31/12 17:30 UTC là tháng 1 năm sau',
    () {
      final c = _container(
        clock: FixedClock(DateTime.utc(2026, 12, 31, 17, 30)),
      );

      expect(_ym(c), (year: 2027, month: 1));
    },
  );

  test('AC2 tháng 2/2027: 28 ngày, ngày âm mỗi ngày khớp toLunar', () async {
    final c = _container();
    final m = await _month(c, 2027, 2);

    expect((m.year, m.month), (2027, 2));
    expect(m.days, hasLength(28));
    for (var i = 0; i < m.days.length; i++) {
      final d = m.days[i];
      expect(d.solar, SolarDate(2027, 2, i + 1));
      expect(d.lunar, toLunar(d.solar, CalendarTz.utc7), reason: '${d.solar}');
    }
    expect(m.days[5].lunar, const LunarDate(2027, 1, 1), reason: 'Tết 06/02');
    expect(
      m.days.where((d) => d.isToday),
      isEmpty,
      reason: 'tháng không chứa hôm nay thì không có ô hôm nay',
    );
  });

  test('AC2 đánh dấu hôm nay: đúng một ngày 10/01/2027', () async {
    final c = _container();
    final m = await _month(c);

    expect(m.days.where((d) => d.isToday).map((d) => d.solar).toList(), [
      const SolarDate(2027, 1, 10),
    ]);
  });

  test('AC3 khớp GioScheduler 12 tháng 2027 (giỗ và tiên thường)', () async {
    final s = sampleFamily();
    final clock = defaultClock();
    final core = coreGio(s, clock);
    final c = _container(snapshot: s, clock: clock);

    var gioMonths = 0;
    for (var month = 1; month <= 12; month++) {
      final m = await _month(c, 2027, month);
      expect((m.year, m.month), (2027, month));
      for (final kind in GioKind.values) {
        final expected = {
          for (final g in core)
            if (g.kind == kind &&
                g.solarDate.year == 2027 &&
                g.solarDate.month == month)
              g.solarDate.day,
        };
        final actual = _daysWith(m, (d) => d.gio.any((g) => g.kind == kind));
        expect(actual, expected, reason: '$kind tháng $month/2027');
        if (kind == GioKind.gio && expected.isNotEmpty) gioMonths++;
      }
      // Mỗi occurrence trong ô phải nằm đúng ngày của ô.
      for (final d in m.days) {
        for (final g in d.gio) {
          expect(g.solarDate, d.solar);
        }
      }
    }
    expect(gioMonths, 3, reason: 'Khang, Mai, Định mỗi người một lần giỗ 2027');
  });

  group('AC2 AC3 giỗ ở năm âm ngoài cửa sổ lịch theo nếp nhà', () {
    // Review TV2 PR #35: lịch giỗ chỉ tính từ năm âm hôm nay, 20 năm; xem tháng
    // ngoài khoảng đó thì mất dấu giỗ. Ngày dương kỳ vọng tính bằng toSolar.
    final clock = defaultClock();
    final s = sampleFamily();
    final death = s.deathDates
        .singleWhere((d) => d.personId == khangId)
        .lunarDate!;
    final y0 = lunarYearOf(clock);

    Future<void> expectGio(int lunarYear) async {
      final day = solarOf(LunarDate(lunarYear, death.month, death.day));
      final c = _container(snapshot: s, clock: clock);
      final m = await _month(c, day.year, day.month);

      expect((m.year, m.month), (day.year, day.month));
      final cell = m.days.singleWhere((d) => d.solar == day);
      expect(
        cell.gio.where((g) => g.kind == GioKind.gio && g.personId == khangId),
        hasLength(1),
        reason: 'giỗ Khang năm âm $lunarYear ở $day',
      );
      expect(_daysWith(m, (d) => d.gio.any((g) => g.kind == GioKind.gio)), {
        day.day,
      }, reason: 'chỉ một ngày giỗ trong tháng ${day.month}/${day.year}');
    }

    test('AC2 lùi về tháng có giỗ của năm âm trước năm âm hôm nay', () async {
      final day = solarOf(LunarDate(y0 - 1, death.month, death.day));
      expect(day.compareTo(todayOf(clock)), lessThan(0), reason: 'tiền đề');

      await expectGio(y0 - 1);
    });

    for (final ahead in [20, 30]) {
      test(
        'AC2 xem tháng có giỗ năm âm hôm nay + $ahead (quá 20 năm)',
        () async {
          await expectGio(y0 + ahead);
        },
      );
    }
  });

  test('AC3 names: personId → tên hiển thị', () async {
    final c = _container();
    final m = await _month(c, 2027, 11);

    expect(m.names[khangId], 'Trần Văn Khang');
  });

  test('AC3 TC15: Tết 06/02/2027, Thanh minh 05/04/2027, ông Công ông Táo 19/01/2028', () async {
    final c = _container(snapshot: withRules(sampleFamily(), holidays: _tc15));

    bool has(CalendarDay d, String id) => d.holidays.any((h) => h.id == id);

    final feb = await _month(c, 2027, 2);
    expect(_daysWith(feb, (d) => has(d, 'tet-nguyen-dan')), {6});
    final apr = await _month(c, 2027, 4);
    expect(_daysWith(apr, (d) => has(d, 'thanh-minh')), {5});
    final jan28 = await _month(c, 2028, 1);
    expect(_daysWith(jan28, (d) => has(d, 'ong-cong-ong-tao')), {19});
    for (final d in [...feb.days, ...apr.days, ...jan28.days]) {
      for (final h in d.holidays) {
        expect(h.solarDate, d.solar);
      }
    }
  });

  test('AC3 lễ tết theo tháng đang xem: tháng 2/2030 vẫn có Tết', () async {
    final c = _container(snapshot: withRules(sampleFamily(), holidays: _tc15));
    final tet2030 = solarOf(const LunarDate(2030, 1, 1));

    final m = await _month(c, tet2030.year, tet2030.month);
    expect(
      _daysWith(m, (d) => d.holidays.any((h) => h.id == 'tet-nguyen-dan')),
      {tet2030.day},
    );
  });

  test('Edge mùng 1 tháng nhuận: ô ngày đó có lunar.isLeap, day 1', () async {
    final leap = firstLeapMonthStart();
    final c = _container();
    final m = await _month(c, leap.year, leap.month);

    final d = m.days.singleWhere((d) => d.solar == leap.day);
    expect(d.lunar.isLeap, isTrue);
    expect(d.lunar.day, 1);
    expect(d.lunar, toLunar(leap.day, CalendarTz.utc7));
  });

  test('Edge không có giỗ nào: mọi ô không có giỗ, không có lễ', () async {
    final c = _container(snapshot: emptyFamily());

    for (final (y, mo) in [(2027, 1), (2027, 2), (2027, 11)]) {
      final m = await _month(c, y, mo);
      for (final d in m.days) {
        expect(d.gio, isEmpty, reason: '${d.solar}');
        expect(d.holidays, isEmpty, reason: '${d.solar}');
      }
    }
  });

  test(
    'Review Focus 3 biên 1901-01 / 2099-12: kẹp, tắt nút, không lỗi',
    () async {
      final c = _container();
      final ctrl = c.read(calendarControllerProvider.notifier);

      expect(ctrl.canGoBack, isTrue);
      expect(ctrl.canGoForward, isTrue);

      ctrl.show(1850, 1);
      expect(_ym(c), (year: 1901, month: 1));
      expect(ctrl.canGoBack, isFalse);
      ctrl.previous();
      expect(_ym(c), (year: 1901, month: 1));
      final first = await _month(c);
      expect((first.year, first.month, first.days.length), (1901, 1, 31));

      ctrl.show(2200, 5);
      expect(_ym(c), (year: 2099, month: 12));
      expect(ctrl.canGoForward, isFalse);
      ctrl.next();
      expect(_ym(c), (year: 2099, month: 12));
      final last = await _month(c);
      expect((last.year, last.month, last.days.length), (2099, 12, 31));
    },
  );
}
