// Story 3.2 · màn Lịch (widget test cả app, kho in-memory). Viết từ AC trước khi có mã (RED).
// AC2 ngày âm dưới ngày dương, đánh dấu hôm nay/giỗ/lễ, chuyển tháng; AC3 TC15 trên lịch 2027;
// 3.4 AC2 TC17 hỏi quy tắc nhà lần đầu trên màn Lịch; Review Focus 1 (Để sau không hỏi lại),
// 5 (tháng 6 hàng ở 360 dp × 2.0); edge: mùng 1 tháng nhuận, không có giỗ; lưu lỗi.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/app/dependency_injection/family_rules_providers.dart';
import 'package:nepnha/app/paths.dart';
import 'package:nepnha/app/strings_common_vi.dart';
import 'package:nepnha/data/repositories/store_family_rules_repository.dart';
import 'package:nepnha/domain/repositories/family_rules_repository.dart';
import 'package:nepnha/features/calendar/controller/calendar_controller.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import '../today/today_harness.dart';

const _screen = Key('stub-calendar');
const _dialog = Key('family-rule-dialog');
const _tc15 = ['tet-nguyen-dan', 'thanh-minh', 'ong-cong-ong-tao'];

/// Kho nếp nhà thật trên kho in-memory, riêng saveRules luôn lỗi kỹ thuật.
final class _FailingSaveRulesRepository implements FamilyRulesRepository {
  _FailingSaveRulesRepository(this._inner);
  final FamilyRulesRepository _inner;

  @override
  Future<Result<void>> saveRules(FamilyRules r) async =>
      const Err(Unknown('hong-ky-thuat StateError saveRules'));

  @override
  Future<Result<Household>> household() => _inner.household();
  @override
  Stream<Household> watchHousehold() => _inner.watchHousehold();
  @override
  Future<Result<void>> saveHousehold(Household h) => _inner.saveHousehold(h);
  @override
  Future<Result<FamilyRules>> rules() => _inner.rules();
  @override
  Stream<FamilyRules> watchRules() => _inner.watchRules();
  @override
  Stream<List<CustomRule>> watchCustomRules() => _inner.watchCustomRules();
  @override
  Future<Result<void>> saveCustomRule(CustomRule c) => _inner.saveCustomRule(c);
  @override
  Future<Result<void>> deleteCustomRule(String id) =>
      _inner.deleteCustomRule(id);
}

Future<ProviderContainer> _pump(
  WidgetTester tester, {
  FamilySnapshot? snapshot,
  Clock? clock,
  Size size = const Size(480, 1600),
  double textScale = 1,
  List<Override> overrides = const [],
}) => pumpNepNha(
  tester,
  location: AppPaths.calendar,
  snapshot: snapshot,
  clock: clock,
  size: size,
  textScale: textScale,
  overrides: overrides,
);

Future<void> _goTo(
  WidgetTester tester,
  ProviderContainer c,
  int year,
  int month,
) async {
  c.read(calendarControllerProvider.notifier).show(year, month);
  await tester.pumpAndSettle();
  expect(textOf(tester, const Key('calendar-title')), 'Tháng $month/$year');
}

Future<void> _show(WidgetTester tester, String key) =>
    scrollTo(tester, Key(key), screen: _screen);

Future<void> _tap(WidgetTester tester, String key) async {
  await _show(tester, key);
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

/// TC17: đồng hồ 30 ngày trước Tết 2027; Y = năm âm đầu tiên có tháng Chạp thiếu.
final _tc17Clock = clockDaysBeforeTet(2027, 30);
final _y = firstShortChapYear(lunarYearOf(_tc17Clock));

bool _hasLeap(int y, int m) =>
    toSolar(LunarDate(y, m, 1, isLeap: true), CalendarTz.utc7) is Ok;

/// Tháng nhuận đầu tiên từ năm âm [from] (tính bằng lõi).
({int year, int month}) _firstLeapFrom(int from) {
  for (var y = from; y <= 2100; y++) {
    for (var m = 1; m <= 12; m++) {
      if (_hasLeap(y, m)) return (year: y, month: m);
    }
  }
  throw StateError('Không có tháng nhuận từ $from');
}

/// TC17 (Khang mất 30 Chạp, cần quy tắc ngày 30) + Mai mất 15 tháng [m] nhuận
/// của một năm trước 2020 có tháng đó nhuận; nhà chưa chọn cả hai quy tắc.
FamilySnapshot _day30AndLeapFamily(Clock clock) {
  final s = tc17Family();
  final m = _firstLeapFrom(lunarYearOf(clock)).month;
  var deathYear = 2019;
  while (!_hasLeap(deathYear, m)) {
    deathYear--;
  }
  final death = LunarDate(deathYear, m, 15, isLeap: true);
  final r = s.familyRules;
  return s.copyWith(
    deathDates: [
      for (final d in s.deathDates)
        d.personId == maiId
            ? d.copyWith(lunarDate: death, status: DateStatus.confirmed)
            : d,
    ],
    // copyWith không đặt lại null được: dựng lại để cả hai quy tắc là null.
    familyRules: FamilyRules(
      householdId: r.householdId,
      tienThuongEnabled: r.tienThuongEnabled,
      reminderHour: r.reminderHour,
      holidaysEnabled: r.holidaysEnabled,
    ),
  );
}

/// Loại quy tắc đang hỏi, nhận theo các lựa chọn trong hộp.
FamilyRuleKind _dialogKind() {
  bool has(String v) =>
      find.byKey(Key('family-rule-option-$v')).evaluate().isNotEmpty;
  if (has('lastDayOfMonth')) return FamilyRuleKind.day30;
  if (has('regularMonth')) return FamilyRuleKind.leapMonth;
  throw StateError('Không có hộp hỏi quy tắc');
}

/// Phương án khác mặc định của mỗi loại, để thấy đúng lựa chọn được lưu.
const _nonDefault = {
  FamilyRuleKind.day30: 'firstDayOfNextMonth',
  FamilyRuleKind.leapMonth: 'leapMonthWhenPresent',
};

Object? _ruleOf(FamilyRules r, FamilyRuleKind k) => switch (k) {
  FamilyRuleKind.day30 => r.day30Rule,
  FamilyRuleKind.leapMonth => r.leapMonthRule,
};

void main() {
  testWidgets('AC2 ngày âm nằm dưới ngày dương (tháng 2/2027)', (tester) async {
    final c = await _pump(tester);
    expect(find.byKey(_screen), findsOneWidget);

    await _goTo(tester, c, 2027, 2);

    expect(textOf(tester, const Key('calendar-solar-2027-02-06')), '6');
    expect(textOf(tester, const Key('calendar-lunar-2027-02-06')), '1/1');
    expect(textOf(tester, const Key('calendar-lunar-2027-02-10')), '5');
    for (final day in ['2027-02-01', '2027-02-06', '2027-02-28']) {
      final solar = tester.getRect(find.byKey(Key('calendar-solar-$day')));
      final lunar = tester.getRect(find.byKey(Key('calendar-lunar-$day')));
      expect(lunar.top, greaterThan(solar.top), reason: day);
      // Cùng một ô.
      expect(
        find.descendant(
          of: find.byKey(Key('calendar-day-$day')),
          matching: find.byKey(Key('calendar-lunar-$day')),
        ),
        findsOneWidget,
      );
    }
    // Đủ 28 ô ngày.
    for (var d = 1; d <= 28; d++) {
      final day = '2027-02-${d.toString().padLeft(2, '0')}';
      expect(find.byKey(Key('calendar-day-$day')), findsOneWidget, reason: day);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('AC2 hàng thứ bắt đầu Thứ Hai; ô trống đầu tháng đúng', (
    tester,
  ) async {
    final c = await _pump(tester);
    await _goTo(tester, c, 2027, 2);

    for (final w in ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN']) {
      expect(find.text(w), findsOneWidget, reason: w);
    }
    // 01/02/2027 là Thứ Hai → cột đầu; 07/02/2027 Chủ nhật → cột cuối, cùng hàng.
    final mon = tester.getRect(
      find.byKey(const Key('calendar-day-2027-02-01')),
    );
    final sun = tester.getRect(
      find.byKey(const Key('calendar-day-2027-02-07')),
    );
    final t2 = tester.getRect(find.text('T2'));
    final cn = tester.getRect(find.text('CN'));
    expect(mon.center.dx, closeTo(t2.center.dx, mon.width / 2));
    expect(sun.center.dx, closeTo(cn.center.dx, sun.width / 2));
    expect(sun.top, closeTo(mon.top, 1));
  });

  testWidgets('AC2 đánh dấu hôm nay chỉ ở ô 10/01/2027', (tester) async {
    final c = await _pump(tester);

    expect(textOf(tester, const Key('calendar-title')), 'Tháng 1/2027');
    expect(find.byKey(const Key('calendar-today')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('calendar-day-2027-01-10')),
        matching: find.byKey(const Key('calendar-today')),
      ),
      findsOneWidget,
    );

    await _goTo(tester, c, 2027, 2);
    expect(find.byKey(const Key('calendar-today')), findsNothing);
  });

  testWidgets('AC2 AC5 chuyển tháng bằng nút Tháng sau / Tháng trước', (
    tester,
  ) async {
    await _pump(tester);

    await _tap(tester, 'calendar-next');
    expect(textOf(tester, const Key('calendar-title')), 'Tháng 2/2027');
    expect(find.byKey(const Key('calendar-day-2027-02-28')), findsOneWidget);

    await _tap(tester, 'calendar-prev');
    await _tap(tester, 'calendar-prev');
    expect(textOf(tester, const Key('calendar-title')), 'Tháng 12/2026');
    expect(find.byKey(const Key('calendar-day-2026-12-31')), findsOneWidget);
    expect(find.byTooltip('Tháng trước'), findsOneWidget);
    expect(find.byTooltip('Tháng sau'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Review Focus 3 nút ở biên 1901-01 bị tắt', (tester) async {
    final c = await _pump(tester);

    await _goTo(tester, c, 1901, 1);
    final prev = tester.widget<IconButton>(
      find.byKey(const Key('calendar-prev')),
    );
    expect(prev.onPressed, isNull);
    await _goTo(tester, c, 2099, 12);
    final next = tester.widget<IconButton>(
      find.byKey(const Key('calendar-next')),
    );
    expect(next.onPressed, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AC3 TC15 trên lịch 2027: Tết, Thanh minh, ông Công ông Táo', (
    tester,
  ) async {
    final c = await _pump(
      tester,
      snapshot: withRules(sampleFamily(), holidays: _tc15),
    );

    await _goTo(tester, c, 2027, 2);
    expect(
      find.byKey(const Key('calendar-holiday-2027-02-06')),
      findsOneWidget,
    );
    const tet = 'calendar-event-holiday-tet-nguyen-dan-2027-02-06';
    await _show(tester, tet);
    expect(textOf(tester, const Key(tet)), contains('06/02'));
    expect(textOf(tester, const Key(tet)), contains('Tết Nguyên đán'));

    await _goTo(tester, c, 2027, 4);
    expect(
      find.byKey(const Key('calendar-holiday-2027-04-05')),
      findsOneWidget,
    );
    await _show(tester, 'calendar-event-holiday-thanh-minh-2027-04-05');
    expect(
      textOf(tester, const Key('calendar-event-holiday-thanh-minh-2027-04-05')),
      contains('Thanh minh'),
    );

    await _goTo(tester, c, 2028, 1);
    expect(
      find.byKey(const Key('calendar-holiday-2028-01-19')),
      findsOneWidget,
    );
    await _show(tester, 'calendar-event-holiday-ong-cong-ong-tao-2028-01-19');
    expect(
      textOf(
        tester,
        const Key('calendar-event-holiday-ong-cong-ong-tao-2028-01-19'),
      ),
      contains('Ông Công ông Táo'),
    );
  });

  testWidgets('AC2 AC3 đánh dấu giỗ và tiên thường khớp GioScheduler', (
    tester,
  ) async {
    final s = sampleFamily();
    final g = nextGio(s, khangId, defaultClock());
    final eve = dayBefore(g.solarDate);
    final c = await _pump(tester);

    await _goTo(tester, c, g.solarDate.year, g.solarDate.month);
    expect(find.byKey(Key('calendar-gio-${g.solarDate}')), findsOneWidget);
    final gioKey = 'calendar-event-gio-$khangId-${g.solarDate}';
    await _show(tester, gioKey);
    expect(textOf(tester, Key(gioKey)), contains('Giỗ Trần Văn Khang'));
    expect(textOf(tester, Key(gioKey)), contains(dm(g.solarDate)));

    await _goTo(tester, c, eve.year, eve.month);
    final eveKey = 'calendar-event-tienThuong-$khangId-$eve';
    await _show(tester, eveKey);
    expect(textOf(tester, Key(eveKey)), contains('Tiên thường Trần Văn Khang'));
    expect(
      find.byKey(Key('calendar-gio-$eve')),
      findsNothing,
      reason: 'ngày tiên thường không đánh dấu như ngày giỗ',
    );
  });

  testWidgets('Edge mùng 1 tháng nhuận hiện "1/{m} nhuận"', (tester) async {
    final leap = firstLeapMonthStart();
    final l = toLunar(leap.day, CalendarTz.utc7);
    final c = await _pump(tester);

    await _goTo(tester, c, leap.year, leap.month);
    expect(
      textOf(tester, Key('calendar-lunar-${leap.day}')),
      '1/${l.month} nhuận',
    );
  });

  testWidgets('Edge không có giỗ nào: danh sách sự kiện rỗng', (tester) async {
    await _pump(tester, snapshot: emptyFamily());

    await _show(tester, 'calendar-events-empty');
    expect(
      textOf(tester, const Key('calendar-events-empty')),
      'Tháng này không có giỗ hay lễ tết',
    );
    expect(find.byKey(const Key('calendar-today')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Không cần quy tắc nhà → không hỏi', (tester) async {
    await _pump(tester);

    expect(find.byKey(_dialog), findsNothing);
  });

  testWidgets(
    '3.4 AC2 TC17 trên màn Lịch: hỏi một lần, lưu, lịch có giỗ 29 Chạp',
    (tester) async {
      final c = await _pump(tester, snapshot: tc17Family(), clock: _tc17Clock);

      expect(find.byKey(_dialog), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(_dialog),
          matching: find.text('Năm âm $_y, tháng 12 chỉ có 29 ngày.'),
        ),
        findsOneWidget,
      );
      expect(
        tester.getSemantics(
          find.byKey(const Key('family-rule-option-lastDayOfMonth')),
        ),
        isSemantics(isChecked: true),
      );

      await tester.tap(find.byKey(const Key('family-rule-save')));
      await tester.pumpAndSettle();

      expect(find.byKey(_dialog), findsNothing);
      expect(storedRules(c).day30Rule, Day30Rule.lastDayOfMonth);

      final day = solarOf(LunarDate(_y, 12, 29));
      await _goTo(tester, c, day.year, day.month);
      expect(find.byKey(Key('calendar-gio-$day')), findsOneWidget);
      await _show(tester, 'calendar-event-gio-${tc17PersonIds[0]}-$day');
      expect(find.byKey(_dialog), findsNothing);
    },
  );

  testWidgets('3.4 AC2 hai người cùng ngày 30: một hộp hỏi, lưu áp cả hai', (
    tester,
  ) async {
    final c = await _pump(
      tester,
      snapshot: tc17Family(people: 2),
      clock: _tc17Clock,
    );

    expect(find.byKey(_dialog), findsOneWidget);
    await tester.tap(find.byKey(const Key('family-rule-save')));
    await tester.pumpAndSettle();
    expect(find.byKey(_dialog), findsNothing, reason: 'không mở hộp thứ hai');
    expect(storedRules(c).day30Rule, Day30Rule.lastDayOfMonth);

    final day = solarOf(LunarDate(_y, 12, 29));
    await _goTo(tester, c, day.year, day.month);
    for (final id in tc17PersonIds) {
      final key = 'calendar-event-gio-$id-$day';
      await _show(tester, key);
      expect(find.byKey(Key(key)), findsOneWidget, reason: id);
    }
    expect(find.byKey(_dialog), findsNothing);
  });

  testWidgets(
    'Review Focus 1 Để sau: không lưu, chuyển tháng, đổi dữ liệu vẫn không hỏi lại',
    (tester) async {
      final c = await _pump(tester, snapshot: tc17Family(), clock: _tc17Clock);

      expect(find.byKey(_dialog), findsOneWidget);
      await tester.tap(find.byKey(const Key('family-rule-cancel')));
      await tester.pumpAndSettle();
      expect(find.byKey(_dialog), findsNothing);
      expect(storedRules(c).day30Rule, isNull);

      await _tap(tester, 'calendar-next');
      await _tap(tester, 'calendar-prev');
      expect(find.byKey(_dialog), findsNothing, reason: 'chuyển tháng');

      // Dữ liệu gia đình đổi (stream phát lại), nhà vẫn chưa chọn quy tắc ngày 30.
      final r = await c
          .read(familyRulesRepositoryProvider)
          .saveRules(storedRules(c).copyWith(tienThuongEnabled: false));
      expect(r, isA<Ok<void>>());
      await tester.pumpAndSettle();
      expect(find.byKey(_dialog), findsNothing, reason: 'đổi dữ liệu');
      expect(storedRules(c).day30Rule, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  group('3.4 AC2 cần cả quy tắc ngày 30 và tháng nhuận (review TV2 PR #35)', () {
    final family = _day30AndLeapFamily(_tc17Clock);

    test('tiền đề: lõi trả cần cả day30 và leapMonth', () {
      final kinds = {
        for (final d in family.deathDates)
          if (family.personById(d.personId) case final p?)
            if (gioSchedule(p, d, family.familyRules, clock: _tc17Clock)
                case NeedsFamilyRule(:final kind))
              kind,
      };
      expect(kinds, FamilyRuleKind.values.toSet());
    });

    testWidgets(
      '3.4 AC2 lưu hộp thứ nhất → hỏi tiếp loại còn lại, kho có cả hai quy tắc',
      (tester) async {
        final c = await _pump(tester, snapshot: family, clock: _tc17Clock);

        final asked = <FamilyRuleKind>[];
        for (var i = 1; i <= 2; i++) {
          expect(find.byKey(_dialog), findsOneWidget, reason: 'hộp thứ $i');
          final kind = _dialogKind();
          asked.add(kind);
          await tester.tap(
            find.byKey(Key('family-rule-option-${_nonDefault[kind]}')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('family-rule-save')));
          await tester.pumpAndSettle();
        }

        expect(asked.toSet(), FamilyRuleKind.values.toSet());
        expect(find.byKey(_dialog), findsNothing, reason: 'không hỏi thêm');
        expect(storedRules(c).day30Rule, Day30Rule.firstDayOfNextMonth);
        expect(
          storedRules(c).leapMonthRule,
          LeapMonthRule.leapMonthWhenPresent,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '3.4 AC2 Để sau hộp thứ nhất → vẫn hỏi loại kia một lần; không hỏi lại loại đã Để sau',
      (tester) async {
        final c = await _pump(tester, snapshot: family, clock: _tc17Clock);

        expect(find.byKey(_dialog), findsOneWidget);
        final first = _dialogKind();
        await tester.tap(find.byKey(const Key('family-rule-cancel')));
        await tester.pumpAndSettle();

        expect(find.byKey(_dialog), findsOneWidget, reason: 'loại còn lại');
        final second = _dialogKind();
        expect(second, isNot(first));
        await tester.tap(find.byKey(const Key('family-rule-save')));
        await tester.pumpAndSettle();

        // Lưu làm dữ liệu phát lại; loại đã Để sau vẫn chưa có quy tắc.
        expect(find.byKey(_dialog), findsNothing, reason: 'sau khi lưu');
        expect(_ruleOf(storedRules(c), second), isNotNull);
        expect(_ruleOf(storedRules(c), first), isNull);

        await _tap(tester, 'calendar-next');
        await _tap(tester, 'calendar-prev');
        expect(find.byKey(_dialog), findsNothing, reason: 'chuyển tháng');

        final r = await c
            .read(familyRulesRepositoryProvider)
            .saveRules(storedRules(c).copyWith(tienThuongEnabled: false));
        expect(r, isA<Ok<void>>());
        await tester.pumpAndSettle();
        expect(find.byKey(_dialog), findsNothing, reason: 'đổi dữ liệu');
        expect(_ruleOf(storedRules(c), first), isNull);
        expect(tester.takeException(), isNull);
      },
    );
  });

  testWidgets('Lưu lỗi → SnackBar tiếng Việt, không chuỗi kỹ thuật', (
    tester,
  ) async {
    final c = await _pump(
      tester,
      snapshot: tc17Family(),
      clock: _tc17Clock,
      overrides: [
        familyRulesRepositoryProvider.overrideWith(
          (ref) => _FailingSaveRulesRepository(
            InMemoryFamilyRulesRepository(
              ref.watch(inMemoryFamilyStoreProvider),
            ),
          ),
        ),
      ],
    );

    expect(find.byKey(_dialog), findsOneWidget);
    await tester.tap(find.byKey(const Key('family-rule-save')));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final snack = find.byType(SnackBar);
    expect(snack, findsOneWidget);
    final text = tester
        .widgetList<Text>(
          find.descendant(of: snack, matching: find.byType(Text)),
        )
        .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '')
        .join(' ');
    expect(text, contains(CommonStrings.failureUnknown));
    for (final tech in ['hong-ky-thuat', 'StateError', 'Unknown', 'Err(']) {
      expect(text, isNot(contains(tech)), reason: tech);
    }
    expect(storedRules(c).day30Rule, isNull);
  });

  group('Review Focus 5 360 dp textScale 2.0', () {
    final sixRows = firstSixRowMonth();

    for (final which in ['six-rows', 'feb-2027']) {
      testWidgets('360 dp × 2.0 tháng $which: cuộn hết không tràn', (
        tester,
      ) async {
        final c = await _pump(
          tester,
          snapshot: withRules(sampleFamily(), holidays: _tc15),
          size: const Size(360, 800),
          textScale: 2.0,
        );
        expect(tester.takeException(), isNull, reason: 'tràn khi mở');

        final (y, m) = which == 'six-rows'
            ? (sixRows.year, sixRows.month)
            : (2027, 2);
        c.read(calendarControllerProvider.notifier).show(y, m);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'tràn khi sang $m/$y');

        await scrollThrough(
          tester,
          screen: _screen,
          check: () => expect(tester.takeException(), isNull),
        );
        final last = DateTime.utc(y, m + 1, 0).day;
        final lastKey = 'calendar-day-${SolarDate(y, m, last)}';
        await _show(tester, lastKey);
        expect(find.byKey(Key(lastKey)), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
