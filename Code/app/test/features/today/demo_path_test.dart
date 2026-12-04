// Đường demo: màn mở đầu → Hôm nay → menu Thêm → Nhắc giỗ, Xưng hô, Văn khấn, Xuất dữ liệu.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/paths.dart';
import 'package:nepnha/features/export/nepnha/nepnha_screen.dart';
import 'package:nepnha/features/export/pdf/pdf_export_screen.dart';
import 'package:nepnha/features/kinship/ui/kinship_screen.dart';
import 'package:nepnha/features/reminders/ui/reminders_screen.dart';
import 'package:nepnha/features/ritual/ui/ritual_screen.dart';

import 'today_harness.dart';

void main() {
  Future<void> openApp(WidgetTester tester) async {
    await pumpNepNha(tester, location: AppPaths.start);
    await tester.tap(find.byKey(const Key('auth-enter')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('stub-today')), findsOneWidget);
  }

  Future<void> openMenu(WidgetTester tester, String item) async {
    await tester.tap(find.byKey(const Key('today-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('today-menu-$item')));
    await tester.pumpAndSettle();
  }

  for (final (item, type) in [
    ('reminders', RemindersScreen),
    ('kinship', KinshipScreen),
    ('ritual', RitualScreen),
  ]) {
    testWidgets('menu Thêm mở $item', (tester) async {
      await openApp(tester);
      await openMenu(tester, item);
      expect(find.byType(type), findsOneWidget);
    });
  }

  testWidgets('Xuất dữ liệu: chọn sổ PDF hoặc tệp .nepnha', (tester) async {
    await openApp(tester);
    await openMenu(tester, 'export');
    expect(find.byKey(const Key('stub-export')), findsOneWidget);
    await tester.tap(find.byKey(const Key('export-hub-pdf')));
    await tester.pumpAndSettle();
    expect(find.byType(PdfExportScreen), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator).last).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('export-hub-nepnha')));
    await tester.pumpAndSettle();
    expect(find.byType(NepnhaScreen), findsOneWidget);
  });
}
