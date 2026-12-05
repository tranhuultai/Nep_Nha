// Story 1.1 · AC#3 + AC#4 (người lớn tuổi): màn hình hẹp 360 dp, chữ hệ thống
// phóng 2.0 → bấm đủ 5 thẻ không tràn (overflow) và nhãn thẻ vẫn hiển thị.
// Task D (kiểm độc lập), viết sau RED; không dùng byTooltip/Card.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/app.dart';
import 'package:nepnha/app/paths.dart';
import 'package:nepnha/app/router.dart';
import 'package:nepnha/presentation/auth/controller/auth_providers.dart';

import '../support/fake_auth.dart';

const _tabs = <({String tabKey, String stubKey, String label})>[
  (tabKey: 'tab-today', stubKey: 'stub-today', label: 'Hôm nay'),
  (tabKey: 'tab-calendar', stubKey: 'stub-calendar', label: 'Lịch'),
  (tabKey: 'tab-family-tree', stubKey: 'stub-family-tree', label: 'Gia phả'),
  (tabKey: 'tab-customs', stubKey: 'stub-customs', label: 'Phong tục'),
  (tabKey: 'tab-family-rules', stubKey: 'stub-family-rules', label: 'Nếp nhà'),
];

const _screen = Size(360, 800);

void _useNarrowScreen(WidgetTester tester) {
  tester.view.physicalSize = _screen;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Widget _app({required bool wrapMediaQuery}) {
  final Widget app = ProviderScope(
    overrides: [
      authServiceProvider.overrideWithValue(FakeAuthService.signedIn()),
      routerProvider.overrideWith(
        (ref) => buildRouter(ref: ref, initialLocation: AppPaths.today),
      ),
    ],
    child: const NepNhaApp(),
  );
  if (!wrapMediaQuery) return app;
  return MediaQuery(
    data: const MediaQueryData(
      size: _screen,
      textScaler: TextScaler.linear(2.0),
    ),
    child: app,
  );
}

Future<void> _tapAllTabsAndCheck(WidgetTester tester) async {
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull, reason: 'overflow khi mở /today');

  // Bảo đảm phép thử có ý nghĩa: chữ trong app thật sự được phóng 2.0.
  final ctx = tester.element(find.byKey(const Key('stub-today')));
  expect(MediaQuery.textScalerOf(ctx).scale(10), closeTo(20, 0.001),
      reason: 'textScaler 2.0 không tới được cây widget của app');

  for (final t in _tabs) {
    await tester.tap(find.byKey(Key(t.tabKey)));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull,
        reason: 'overflow khi chọn ${t.tabKey} ở 360 dp, textScale 2.0');
    expect(find.byKey(Key(t.stubKey)), findsOneWidget);

    for (final other in _tabs) {
      final label = find.descendant(
        of: find.byKey(Key(other.tabKey)),
        matching: find.text(other.label),
      );
      expect(label, findsOneWidget,
          reason: 'nhãn "${other.label}" không hiển thị khi đang ở ${t.tabKey}');
      final rect = tester.getRect(label);
      expect(rect.left, greaterThanOrEqualTo(0), reason: other.label);
      expect(rect.right, lessThanOrEqualTo(_screen.width), reason: other.label);
      expect(rect.bottom, lessThanOrEqualTo(_screen.height), reason: other.label);
    }
  }
}

void main() {
  testWidgets(
      'AC#3 AC#4 360 dp + MediaQuery textScaler 2.0: 5 thẻ không tràn, nhãn hiển thị',
      (tester) async {
    _useNarrowScreen(tester);
    await tester.pumpWidget(_app(wrapMediaQuery: true));
    await _tapAllTabsAndCheck(tester);
  });

  testWidgets(
      'AC#3 AC#4 360 dp + cỡ chữ hệ thống 2.0: 5 thẻ không tràn, nhãn hiển thị',
      (tester) async {
    _useNarrowScreen(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(_app(wrapMediaQuery: false));
    await _tapAllTabsAndCheck(tester);
  });
}
