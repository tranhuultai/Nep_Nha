// Story 1.1 · AC#3 (5 thẻ điều hướng → đúng màn hình stub), AC#4 (strings_common_vi).
// Viết từ AC + plan §3 trước khi có mã sản phẩm (RED). Tìm widget bằng Key/text,
// không dùng find.byTooltip hay matcher dựa trên Card (plan Task B, material_ui).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/app.dart';
import 'package:nepnha/app/paths.dart';
import 'package:nepnha/app/router.dart';
import 'package:nepnha/presentation/auth/controller/auth_providers.dart';
import 'package:nepnha/app/strings_common_vi.dart';

import '../support/fake_auth.dart';

/// Thẻ theo đúng thứ tự AC#3: Hôm nay, Lịch, Gia phả, Phong tục, Nếp nhà.
const _tabs = <({String tabKey, String stubKey, String label})>[
  (tabKey: 'tab-today', stubKey: 'stub-today', label: 'Hôm nay'),
  (tabKey: 'tab-calendar', stubKey: 'stub-calendar', label: 'Lịch'),
  (tabKey: 'tab-family-tree', stubKey: 'stub-family-tree', label: 'Gia phả'),
  (tabKey: 'tab-customs', stubKey: 'stub-customs', label: 'Phong tục'),
  (tabKey: 'tab-family-rules', stubKey: 'stub-family-rules', label: 'Nếp nhà'),
];

Future<void> _pumpAppAtToday(WidgetTester tester) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authServiceProvider.overrideWithValue(FakeAuthService.signedIn()),
        routerProvider.overrideWith(
          (ref) => buildRouter(ref: ref, initialLocation: AppPaths.today),
        ),
      ],
      child: const NepNhaApp(),
    ),
  );
  await tester.pumpAndSettle();
}

void _expectOnlyStub(String stubKey) {
  for (final t in _tabs) {
    expect(
      find.byKey(Key(t.stubKey)),
      t.stubKey == stubKey ? findsOneWidget : findsNothing,
      reason: 'Đang ở $stubKey thì ${t.stubKey} phải '
          '${t.stubKey == stubKey ? 'hiện đúng 1' : 'không hiện'}',
    );
  }
}

void main() {
  group('AC#4 CommonStrings', () {
    test('AC#4 nhãn 5 thẻ trong strings_common_vi khớp AC#3', () {
      expect(CommonStrings.tabToday, 'Hôm nay');
      expect(CommonStrings.tabCalendar, 'Lịch');
      expect(CommonStrings.tabFamilyTree, 'Gia phả');
      expect(CommonStrings.tabCustoms, 'Phong tục');
      expect(CommonStrings.tabFamilyRules, 'Nếp nhà');
    });
  });

  group('AC#3 điều hướng 5 thẻ', () {
    testWidgets('AC#3 có đủ 5 thẻ với nhãn tiếng Việt', (tester) async {
      await _pumpAppAtToday(tester);

      for (final t in _tabs) {
        final tab = find.byKey(Key(t.tabKey));
        expect(tab, findsOneWidget, reason: 'thiếu thẻ ${t.tabKey}');
        expect(
          find.descendant(of: tab, matching: find.text(t.label)),
          findsOneWidget,
          reason: 'thẻ ${t.tabKey} phải có nhãn "${t.label}"',
        );
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('AC#3 khởi động ở /today hiện stub Hôm nay', (tester) async {
      await _pumpAppAtToday(tester);
      _expectOnlyStub('stub-today');
    });

    testWidgets('AC#3 bấm lần lượt từng thẻ hiện đúng màn hình stub',
        (tester) async {
      await _pumpAppAtToday(tester);

      // Đi xuôi rồi quay ngược để chắc mỗi thẻ đều chuyển được từ thẻ khác.
      final order = [..._tabs, ..._tabs.reversed];
      for (final t in order) {
        await tester.tap(find.byKey(Key(t.tabKey)));
        await tester.pumpAndSettle();
        _expectOnlyStub(t.stubKey);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('AC#3 bấm lại thẻ đang chọn không mất route, không lỗi',
        (tester) async {
      await _pumpAppAtToday(tester);

      await tester.tap(find.byKey(const Key('tab-calendar')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('tab-calendar')));
      await tester.pumpAndSettle();

      _expectOnlyStub('stub-calendar');
      expect(tester.takeException(), isNull);
    });

    testWidgets('AC#3 nút Back ở thẻ gốc không ném lỗi, vẫn còn màn hình',
        (tester) async {
      await _pumpAppAtToday(tester);

      await tester.tap(find.byKey(const Key('tab-family-tree')));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      // Sau Back, app vẫn phải hiện một trong 5 màn hình stub (không màn trắng).
      final visible =
          _tabs.where((t) => find.byKey(Key(t.stubKey)).evaluate().isNotEmpty);
      expect(visible, hasLength(1));
    });

    testWidgets('AC#4 chữ hệ thống phóng 2.0 không làm tràn thanh điều hướng',
        (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await _pumpAppAtToday(tester);
      expect(tester.takeException(), isNull, reason: 'overflow ở textScale 2.0');

      for (final t in _tabs) {
        await tester.tap(find.byKey(Key(t.tabKey)));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull,
            reason: 'overflow khi chọn ${t.tabKey} ở textScale 2.0');
      }
    });
  });
}
