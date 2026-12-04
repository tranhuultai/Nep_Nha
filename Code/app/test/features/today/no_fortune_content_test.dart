// Story 3.2 · AC4 (BR-10): màn Hôm nay và Lịch không có nội dung ngày tốt xấu, giờ hoàng đạo,
// tuổi hợp. Testing LOCKED: "grep chuỗi cấm trong UI" → quét mã nguồn 2 feature + chữ, nhãn
// trợ năng trên 2 màn. Viết từ AC trước khi có mã (RED).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/paths.dart';

import 'today_harness.dart';

const _words =
    r'tốt|xấu|hoàng đạo|hắc đạo|tuổi hợp|tuổi xung|xung khắc|sao hạn|tam tai|ngày đẹp|giờ đẹp';
final _sourceBan = RegExp(
  '$_words|canChiOfDay|canChiOfMonth',
  caseSensitive: false,
);
final _uiBan = RegExp(_words, caseSensitive: false);

/// Mọi chữ hiện trên cây widget: Text, RichText và nhãn Semantics.
List<String> _visibleStrings(WidgetTester tester) => [
  for (final t in tester.widgetList<Text>(find.byType(Text)))
    t.data ?? t.textSpan?.toPlainText() ?? '',
  for (final r in tester.widgetList<RichText>(find.byType(RichText)))
    r.text.toPlainText(),
  for (final s in tester.widgetList<Semantics>(find.byType(Semantics)))
    s.properties.label ?? '',
  for (final t in tester.widgetList<Tooltip>(find.byType(Tooltip)))
    t.message ?? '',
];

void _expectClean(WidgetTester tester, String where) {
  final hits = _visibleStrings(tester).where(_uiBan.hasMatch).toList();
  expect(hits, isEmpty, reason: 'chuỗi cấm BR-10 trên $where: $hits');
}

void main() {
  test('AC4 mã nguồn today/ và calendar/ không có chuỗi cấm BR-10', () {
    final files = [
      for (final dir in ['lib/features/today', 'lib/features/calendar'])
        ...Directory(dir)
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart'))
            .where((f) => !f.path.endsWith('.g.dart')),
    ];
    // Chống quét rỗng: phải có controller và màn hình của cả hai feature.
    final names = files.map((f) => f.uri.pathSegments.last).toSet();
    expect(
      names,
      containsAll([
        'today_controller.dart',
        'today_screen.dart',
        'calendar_controller.dart',
        'calendar_screen.dart',
      ]),
    );
    for (final f in files) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        expect(
          _sourceBan.hasMatch(lines[i]),
          isFalse,
          reason: '${f.path}:${i + 1}: ${lines[i].trim()}',
        );
      }
    }
  });

  testWidgets('AC4 chữ trên màn Hôm nay không có chuỗi cấm', (tester) async {
    await pumpNepNha(
      tester,
      location: AppPaths.today,
      notificationsAllowed: false,
    );
    expect(find.byKey(const Key('today-solar')), findsOneWidget);

    await scrollThrough(
      tester,
      screen: const Key('stub-today'),
      check: () => _expectClean(tester, 'Hôm nay'),
    );
  });

  testWidgets('AC4 chữ trên màn Lịch không có chuỗi cấm', (tester) async {
    await pumpNepNha(tester, location: AppPaths.calendar);
    expect(find.byKey(const Key('calendar-title')), findsOneWidget);

    await scrollThrough(
      tester,
      screen: const Key('stub-calendar'),
      check: () => _expectClean(tester, 'Lịch'),
    );
    await scrollTo(
      tester,
      const Key('calendar-next'),
      screen: const Key('stub-calendar'),
    );
    await tester.tap(find.byKey(const Key('calendar-next')));
    await tester.pumpAndSettle();
    await scrollThrough(
      tester,
      screen: const Key('stub-calendar'),
      check: () => _expectClean(tester, 'Lịch tháng sau'),
    );
  });
}
