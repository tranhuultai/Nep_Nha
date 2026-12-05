// Story 3.3 · màn Nhắc giỗ và đặt lại nhắc (AC2, AC3, AC4, AC5).
// Dữ liệu sampleFamily() (nhân vật hư cấu); ngày kỳ vọng lấy từ lịch theo nếp nhà, không gõ tay.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/app/paths.dart';
import 'package:nepnha/app/theme.dart';
import 'package:nepnha/features/family_rules/controller/family_rules_controller.dart';
import 'package:nepnha/features/reminders/controller/reminders_controller.dart';
import 'package:nepnha/features/reminders/ui/reminders_screen.dart';
import 'package:nepnha/features/today/controller/today_controller.dart';
import 'package:nepnha/features/today/ui/strings_vi.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/fakes.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import '../today/today_harness.dart';
import 'fake_port.dart';

final _clock = clockDaysBeforeTet(2027, 30);

typedef _Shared = ({List<(Uint8List, String)> ics, List<String> text});

Future<(ProviderContainer, _Shared)> _pump(
  WidgetTester tester,
  FakePort port, {
  Size size = const Size(480, 1600),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final shared = (ics: <(Uint8List, String)>[], text: <String>[]);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        storeOverride(sampleFamily()),
        familyClockProvider.overrideWithValue(_clock),
        notificationsPortProvider.overrideWithValue(port),
        deviceTimeZoneProvider.overrideWith((ref) async => 'Asia/Ho_Chi_Minh'),
        icsSharerProvider.overrideWithValue(
          (b, n) async => shared.ics.add((b, n)),
        ),
        textSharerProvider.overrideWithValue((t) async => shared.text.add(t)),
      ],
      child: MaterialApp(
        theme: buildNepNhaTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: const RemindersScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  final c = ProviderScope.containerOf(
    tester.element(find.byType(RemindersScreen)),
  );
  return (c, shared);
}

/// Giỗ sắp tới sớm nhất theo lịch nếp nhà.
Future<GioOccurrence> _firstGio(ProviderContainer c) async {
  final s = await c.read(familyScheduleProvider.future);
  final today = vnToday(_clock);
  return (s.gio
          .where(
            (g) => g.kind == GioKind.gio && g.solarDate.compareTo(today) >= 0,
          )
          .toList()
        ..sort((a, b) => a.solarDate.compareTo(b.solarDate)))
      .first;
}

String _key(String kind, GioOccurrence g) =>
    'reminders-$kind-${g.personId}-${g.lunarYear}';

Future<void> _tapKey(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AC2 đặt lại nhắc', () {
    test('Đặt đủ mốc từ lịch nếp nhà, tên người và tên lễ', () async {
      final port = FakePort();
      // 10 ngày trước giỗ ông Khang (25/10 âm) năm 2026: có cả giỗ lẫn lễ trong 60 ngày.
      final gio = switch (toSolar(LunarDate(2026, 10, 25), CalendarTz.utc7)) {
        Ok(:final value) => value,
        Err() => throw StateError('ngày âm không tồn tại'),
      };
      final c = makeFamilyContainer(
        clock: FixedClock(
          DateTime.utc(
            gio.year,
            gio.month,
            gio.day,
            3,
          ).subtract(const Duration(days: 10)),
        ),
        extra: [notificationsPortProvider.overrideWithValue(port)],
      );
      final schedule = await c.read(familyScheduleProvider.future);
      final res = await c.read(reminderSyncProvider.future);

      expect(res, Ok<int>(schedule.reminders.length));
      expect(schedule.reminders, isNotEmpty);
      expect(port.calls.first, 'cancelPending');
      final titles = port.scheduled.map((s) => s.title).toSet();
      expect(titles, contains('Giỗ Trần Văn Khang'));
      expect(titles, isNot(contains(startsWith('Giỗ Chưa rõ'))));
      expect(
        port.scheduled.map((s) => s.body),
        contains(startsWith('Còn 7 ngày')),
      );
    });

    test('Đổi giờ nhắc ở nếp nhà → đặt lại toàn bộ theo giờ mới', () async {
      final port = FakePort();
      final c = makeFamilyContainer(
        clock: _clock,
        extra: [notificationsPortProvider.overrideWithValue(port)],
      );
      final sub = c.listen(reminderSyncProvider, (_, _) {});
      addTearDown(sub.close);
      await c.read(reminderSyncProvider.future);
      final before = port.calls.where((x) => x == 'cancelPending').length;

      await c
          .read(familyRulesControllerProvider.notifier)
          .updateRules((r) => r.copyWith(reminderHour: 9));
      await flush();
      await c.read(reminderSyncProvider.future);

      expect(port.calls.where((x) => x == 'cancelPending').length, before + 1);
      expect(port.scheduled, isNotEmpty);
      expect(port.scheduled.every((s) => s.at.hour == 9), isTrue);
    });

    test('Mốc lễ mang tên lễ (30 ngày trước Tết)', () async {
      final port = FakePort();
      final c = makeFamilyContainer(
        clock: _clock,
        extra: [notificationsPortProvider.overrideWithValue(port)],
      );
      await c.read(reminderSyncProvider.future);
      expect(
        port.scheduled.map((s) => s.title),
        contains(TodayStrings.holiday('tet-nguyen-dan')),
      );
    });

    test('Quyền thông báo cho mục Cần xem lấy từ plugin', () async {
      final port = FakePort()..on = false;
      final c = makeFamilyContainer(
        clock: _clock,
        extra: [notificationsPortProvider.overrideWithValue(port)],
      );
      expect(await c.read(notificationsAllowedProvider.future), isFalse);
    });
  });

  group('AC3 bật nhắc', () {
    testWidgets('Tắt → bấm Bật nhắc, được phép → đang bật', (tester) async {
      final port = FakePort()
        ..on = false
        ..granted = true;
      await _pump(tester, port);
      expect(find.byKey(const Key('reminders-off')), findsOneWidget);
      expect(find.byKey(const Key('reminders-battery')), findsOneWidget);

      await _tapKey(tester, 'reminders-enable');

      expect(port.permissionRequests, 1);
      expect(find.byKey(const Key('reminders-on')), findsOneWidget);
      expect(find.byKey(const Key('reminders-enable')), findsNothing);
    });

    testWidgets('Bị từ chối → vẫn tắt, báo cách bật, có hướng dẫn pin', (
      tester,
    ) async {
      final port = FakePort()..on = false;
      await _pump(tester, port);

      await _tapKey(tester, 'reminders-enable');

      expect(port.permissionRequests, 1);
      expect(find.byKey(const Key('reminders-off')), findsOneWidget);
      expect(
        find.textContaining('Chưa được phép gửi thông báo'),
        findsOneWidget,
      );
      expect(find.textContaining('tối ưu pin'), findsOneWidget);
    });

    testWidgets('Mở màn không tự xin quyền', (tester) async {
      final port = FakePort()..on = false;
      await _pump(tester, port);
      expect(port.permissionRequests, 0);
    });
  });

  testWidgets('AC4 Thêm vào lịch → tệp .ics đúng ngày giỗ', (tester) async {
    final (c, shared) = await _pump(tester, FakePort());
    final g = await _firstGio(c);

    await _tapKey(tester, _key('ics', g));

    expect(shared.ics, hasLength(1));
    final (bytes, name) = shared.ics.single;
    final ics = utf8.decode(bytes);
    final d = g.solarDate;
    String two(int n) => n.toString().padLeft(2, '0');
    expect(name, 'gio-${d.year}-${two(d.month)}-${two(d.day)}.ics');
    expect(ics, startsWith('BEGIN:VCALENDAR'));
    expect(
      ics.split('\r\n'),
      contains('DTSTART;VALUE=DATE:${d.year}${two(d.month)}${two(d.day)}'),
    );
    final person = sampleFamily().personById(g.personId)!;
    expect(
      ics.replaceAll('\r\n ', ''),
      contains('SUMMARY:Giỗ ${person.fullName}'),
    );
  });

  group('AC5 lời mời giỗ', () {
    testWidgets('Có ngày dương, ngày âm, người được giỗ, nơi', (tester) async {
      final (c, shared) = await _pump(tester, FakePort());
      final g = await _firstGio(c);

      await _tapKey(tester, _key('invite', g));
      final person = sampleFamily().personById(g.personId)!;
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('reminders-invite-name')))
            .controller!
            .text,
        person.fullName,
      );
      await tester.enterText(
        find.byKey(const Key('reminders-invite-place')),
        '  Nhà thờ họ Trần, Nam Định  ',
      );
      await tester.tap(find.byKey(const Key('reminders-invite-send')));
      await tester.pumpAndSettle();

      final text = shared.text.single;
      expect(text, contains(person.fullName));
      expect(text, contains(TodayStrings.dmy(g.solarDate)));
      expect(
        text,
        contains('ngày ${g.lunarDate.day} tháng ${g.lunarDate.month}'),
      );
      expect(text, contains('tại Nhà thờ họ Trần, Nam Định.'));
    });

    testWidgets('Nơi để trống → báo lỗi, không gửi; Hủy → không gửi', (
      tester,
    ) async {
      final (c, shared) = await _pump(tester, FakePort());
      final g = await _firstGio(c);

      await _tapKey(tester, _key('invite', g));
      await tester.enterText(
        find.byKey(const Key('reminders-invite-place')),
        '   ',
      );
      await tester.tap(find.byKey(const Key('reminders-invite-send')));
      await tester.pumpAndSettle();
      expect(find.text('Cần nhập nơi làm giỗ'), findsOneWidget);
      expect(shared.text, isEmpty);

      await tester.tap(find.text('Hủy'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('reminders-invite-dialog')), findsNothing);
      expect(shared.text, isEmpty);
    });
  });

  testWidgets('Chia sẻ lỗi → SnackBar tiếng Việt, không ném', (tester) async {
    tester.view.physicalSize = const Size(480, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storeOverride(sampleFamily()),
          familyClockProvider.overrideWithValue(_clock),
          notificationsPortProvider.overrideWithValue(FakePort()),
          icsSharerProvider.overrideWithValue(
            (_, _) async => throw StateError('không có ứng dụng lịch'),
          ),
        ],
        child: MaterialApp(
          theme: buildNepNhaTheme(),
          home: const RemindersScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(
      tester.element(find.byType(RemindersScreen)),
    );
    final g = await _firstGio(c);

    await _tapKey(tester, _key('ics', g));

    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.textContaining('StateError'), findsNothing);
  });

  testWidgets('AC5 người chưa rõ tên: phải nhập tên mới gửi được', (
    tester,
  ) async {
    final (c, shared) = await _pump(tester, FakePort());
    final g = await _firstGio(c);
    // Đổi người có giỗ sớm nhất thành "chưa rõ tên".
    final repo = c.read(familyRepositoryProvider);
    final s = repo.snapshot();
    await repo.replaceAll(
      s.copyWith(
        persons: [
          for (final p in s.persons)
            p.id == g.personId
                ? Person(
                    id: p.id,
                    fullName: '',
                    isUnknownName: true,
                    gender: p.gender,
                    fatherId: p.fatherId,
                    motherId: p.motherId,
                  )
                : p,
        ],
      ),
    );
    await tester.pumpAndSettle();

    await _tapKey(tester, _key('invite', g));
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('reminders-invite-name')))
          .controller!
          .text,
      isEmpty,
    );
    await tester.enterText(
      find.byKey(const Key('reminders-invite-place')),
      'Nhà thờ họ',
    );
    await tester.tap(find.byKey(const Key('reminders-invite-send')));
    await tester.pumpAndSettle();
    expect(find.text('Cần nhập tên người được giỗ'), findsOneWidget);
    expect(shared.text, isEmpty);

    await tester.enterText(
      find.byKey(const Key('reminders-invite-name')),
      'Cụ Trần',
    );
    await tester.tap(find.byKey(const Key('reminders-invite-send')));
    await tester.pumpAndSettle();
    expect(shared.text.single, contains('dự giỗ Cụ Trần'));
    expect(shared.text.single, isNot(contains('Chưa rõ tên')));
  });

  testWidgets('AC3 bật quyền trong Cài đặt rồi quay lại app → cập nhật', (
    tester,
  ) async {
    final port = FakePort()..on = false;
    await _pump(tester, port);
    expect(find.byKey(const Key('reminders-off')), findsOneWidget);
    final before = port.calls.where((x) => x == 'cancelPending').length;

    port.on = true; // người dùng bật trong Cài đặt
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('reminders-on')), findsOneWidget);
    // Quay lại app cũng đặt lại nhắc (AC2: mở app còn trong bộ nhớ, đổi múi giờ).
    expect(
      port.calls.where((x) => x == 'cancelPending').length,
      greaterThan(before),
    );
  });

  testWidgets('AC2 mở app vào Hôm nay → đặt lại nhắc', (tester) async {
    final port = FakePort();
    await pumpNepNha(tester, location: AppPaths.today, port: port);
    expect(port.calls, contains('cancelPending'));
  });

  testWidgets('AC3 Cần xem trên Hôm nay có hướng dẫn tắt tối ưu pin', (
    tester,
  ) async {
    await pumpNepNha(
      tester,
      location: AppPaths.today,
      notificationsAllowed: false,
    );
    await scrollTo(
      tester,
      const Key('today-review-notifications'),
      screen: const Key('stub-today'),
    );
    expect(
      textOf(tester, const Key('today-review-notifications')),
      allOf(contains('Thông báo đang tắt'), contains('tối ưu pin')),
    );
  });

  testWidgets('360 dp, chữ 2x: không tràn', (tester) async {
    final port = FakePort()..on = false;
    await _pump(tester, port, size: const Size(360, 800), textScale: 2);
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
