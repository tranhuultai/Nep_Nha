// Story 3.2 · màn Hôm nay (widget test cả app, kho in-memory). Viết từ AC trước khi có mã (RED).
// AC1 các ô hiển thị và lối tắt; AC5 luồng chính (điều hướng); edge: không có giỗ nào;
// 360 dp × chữ 2.0 không tràn.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/paths.dart';
import 'package:nepnha_core/testing/fakes.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import 'today_harness.dart';

const _screen = Key('stub-today');

Future<void> _show(WidgetTester tester, String key) =>
    scrollTo(tester, Key(key), screen: _screen);

Future<void> _tap(WidgetTester tester, String key) async {
  await _show(tester, key);
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('AC1 ngày dương, ngày âm, năm can chi ngày Tết 2027', (
    tester,
  ) async {
    await pumpNepNha(
      tester,
      location: AppPaths.today,
      clock: FixedClock(DateTime.utc(2027, 2, 6, 3)),
    );

    expect(find.byKey(_screen), findsOneWidget);
    expect(textOf(tester, const Key('today-solar')), 'Thứ Bảy, 06/02/2027');
    expect(textOf(tester, const Key('today-lunar')), 'Ngày 1 tháng 1 âm lịch');
    expect(textOf(tester, const Key('today-can-chi')), 'Năm Đinh Mùi');
    expect(tester.takeException(), isNull);
  });

  testWidgets('AC1 ngày thường: Chủ nhật 10/01/2027, ngày 3 tháng 12 âm', (
    tester,
  ) async {
    await pumpNepNha(tester, location: AppPaths.today);

    expect(textOf(tester, const Key('today-solar')), 'Chủ nhật, 10/01/2027');
    expect(textOf(tester, const Key('today-lunar')), 'Ngày 3 tháng 12 âm lịch');
    expect(textOf(tester, const Key('today-can-chi')), 'Năm Bính Ngọ');
  });

  testWidgets('AC1 lối tắt Thêm người, Ghi lời ông bà, Xem lịch', (
    tester,
  ) async {
    await pumpNepNha(tester, location: AppPaths.today);

    for (final (key, label) in [
      ('today-add-person', 'Thêm người'),
      ('today-record', 'Ghi lời ông bà'),
      ('today-open-calendar', 'Xem lịch'),
    ]) {
      await _show(tester, key);
      expect(textOf(tester, Key(key)), contains(label), reason: key);
    }
    // Lối tắt nằm trong Wrap để xuống dòng khi chữ to.
    expect(
      find.ancestor(
        of: find.byKey(const Key('today-add-person')),
        matching: find.byType(Wrap),
      ),
      findsWidgets,
    );
  });

  testWidgets('AC1 giỗ sắp tới kèm ngày âm và tiên thường', (tester) async {
    final s = sampleFamily();
    final clock = defaultClock();
    await pumpNepNha(tester, location: AppPaths.today);

    expect(find.text('Giỗ sắp tới'), findsOneWidget);
    final g = nextGio(s, khangId, clock);
    final key = 'today-gio-$khangId-${g.solarDate}';
    await _show(tester, key);
    final text = textOf(tester, Key(key));
    expect(text, contains('Giỗ Trần Văn Khang'));
    expect(text, contains(dmy(g.solarDate)));
    expect(text, contains('${g.lunarDate.day}/${g.lunarDate.month} âm'));
    expect(text, contains('Tiên thường ${dm(dayBefore(g.solarDate))}'));
  });

  testWidgets(
    'AC1 giỗ sắp tới: nhà tắt tiên thường thì không ghi tiên thường',
    (tester) async {
      final s = withRules(sampleFamily(), tienThuong: false);
      final g = nextGio(s, khangId, defaultClock());
      await pumpNepNha(tester, location: AppPaths.today, snapshot: s);

      final key = 'today-gio-$khangId-${g.solarDate}';
      await _show(tester, key);
      expect(textOf(tester, Key(key)), isNot(contains('Tiên thường')));
    },
  );

  testWidgets('AC1 lễ tết sắp tới: Tết Nguyên đán 06/02/2027', (tester) async {
    await pumpNepNha(tester, location: AppPaths.today);

    expect(find.text('Lễ tết sắp tới'), findsOneWidget);
    const key = 'today-holiday-tet-nguyen-dan-2027-02-06';
    await _show(tester, key);
    final text = textOf(tester, const Key(key));
    expect(text, contains('Tết Nguyên đán'));
    expect(text, contains('06/02/2027'));
  });

  testWidgets('AC1 Cần xem: ngày cần xác nhận, người cần bổ sung', (
    tester,
  ) async {
    await pumpNepNha(tester, location: AppPaths.today);

    for (final (key, label) in [
      ('today-review-date-$locId', 'Xác nhận ngày mất: Trần Văn Lộc'),
      ('today-review-date-$phucId', 'Xác nhận ngày mất: Trần Văn Phúc'),
      ('today-review-person-$baCoId', 'Bổ sung thông tin: Chưa rõ tên'),
      ('today-review-person-$khoiId', 'Bổ sung thông tin: Trần Văn Khôi'),
    ]) {
      await _show(tester, key);
      expect(textOf(tester, Key(key)), contains(label), reason: key);
    }
    expect(find.byKey(const Key('today-review-notifications')), findsNothing);
  });

  testWidgets('AC1 Cần xem: quyền thông báo bị tắt', (tester) async {
    await pumpNepNha(
      tester,
      location: AppPaths.today,
      notificationsAllowed: false,
    );

    await _show(tester, 'today-review-notifications');
    expect(
      textOf(tester, const Key('today-review-notifications')),
      contains('Thông báo đang tắt'),
    );
  });

  group('AC1 AC5 điều hướng', () {
    for (final (key, target, allowed) in [
      ('today-add-person', 'stub-person', true),
      ('today-record', 'stub-recording', true),
      ('today-open-calendar', 'stub-calendar', true),
      ('today-review-date-$phucId', 'stub-death-date', true),
      ('today-review-person-$khoiId', 'stub-person', true),
      ('today-review-notifications', 'stub-reminders', false),
    ]) {
      testWidgets('AC5 bấm $key → $target', (tester) async {
        await pumpNepNha(
          tester,
          location: AppPaths.today,
          notificationsAllowed: allowed,
        );

        await _tap(tester, key);

        expect(find.byKey(Key(target)), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  testWidgets('Edge không có giỗ nào: ba trạng thái rỗng, không lỗi', (
    tester,
  ) async {
    await pumpNepNha(tester, location: AppPaths.today, snapshot: emptyFamily());

    for (final (key, label) in [
      ('today-gio-empty', 'Chưa có ngày giỗ nào'),
      ('today-holiday-empty', 'Chưa có lễ tết sắp tới'),
      ('today-review-empty', 'Không có việc cần xem'),
    ]) {
      await _show(tester, key);
      expect(textOf(tester, Key(key)), contains(label), reason: key);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('360 dp textScale 2.0: cuộn hết màn Hôm nay không tràn', (
    tester,
  ) async {
    await pumpNepNha(
      tester,
      location: AppPaths.today,
      notificationsAllowed: false,
      size: const Size(360, 800),
      textScale: 2.0,
    );
    expect(tester.takeException(), isNull, reason: 'tràn khi mở');

    await _show(tester, 'today-review-notifications');
    expect(tester.takeException(), isNull, reason: 'tràn khi cuộn');
    // Chữ trong màn thật sự được phóng 2.0.
    final ctx = tester.element(
      find.byKey(const Key('today-review-notifications')),
    );
    expect(MediaQuery.textScalerOf(ctx).scale(10), closeTo(20, 0.001));
  });
}
