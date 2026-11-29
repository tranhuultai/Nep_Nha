// Story 1.1 · AC#4: Theme Material 3 cho người lớn tuổi — chữ thân ≥ 18 sp,
// nút ≥ 48 dp, tương phản đạt WCAG AA (≥ 4.5:1 cho chữ thường).
// Hàm luminance/contrast viết TRONG test (không import từ mã sản phẩm).
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/theme.dart';

/// WCAG 2.x relative luminance: kênh sRGB 0..1 → tuyến tính → 0.2126R + 0.7152G + 0.0722B.
double _channel(double c) =>
    c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

double _luminance(Color color) =>
    0.2126 * _channel(color.r) +
    0.7152 * _channel(color.g) +
    0.0722 * _channel(color.b);

double _contrast(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

const _wcagAaNormal = 4.5;

void main() {
  group('tự kiểm hàm tương phản trong test', () {
    test('đen/trắng = 21:1, trắng/trắng = 1:1', () {
      expect(_contrast(const Color(0xFF000000), const Color(0xFFFFFFFF)),
          closeTo(21.0, 0.01));
      expect(_contrast(const Color(0xFFFFFFFF), const Color(0xFFFFFFFF)),
          closeTo(1.0, 0.0001));
    });

    test('#767676 trên trắng ≈ 4.54:1 (mốc AA đã biết)', () {
      expect(_contrast(const Color(0xFF767676), const Color(0xFFFFFFFF)),
          closeTo(4.54, 0.01));
    });
  });

  group('AC#4 hằng số theme', () {
    test('AC#4 kMinBodyFontSize ≥ 18, kMinTouchTarget ≥ 48', () {
      expect(kMinBodyFontSize, greaterThanOrEqualTo(18.0));
      expect(kMinTouchTarget, greaterThanOrEqualTo(48.0));
    });
  });

  for (final brightness in Brightness.values) {
    group('AC#4 theme ${brightness.name}', () {
      late ThemeData theme;
      setUp(() => theme = buildNepNhaTheme(brightness: brightness));

      test('AC#4 Material 3 và đúng brightness', () {
        expect(theme.useMaterial3, isTrue);
        expect(theme.colorScheme.brightness, brightness);
      });

      test('AC#4 bodyLarge/bodyMedium/labelLarge ≥ 18 sp', () {
        final tt = theme.textTheme;
        for (final (name, style) in [
          ('bodyLarge', tt.bodyLarge),
          ('bodyMedium', tt.bodyMedium),
          ('labelLarge', tt.labelLarge),
        ]) {
          expect(style?.fontSize, isNotNull, reason: '$name thiếu fontSize');
          expect(style!.fontSize, greaterThanOrEqualTo(18.0), reason: name);
        }
      });

      test('AC#4 minimumSize.height ≥ 48 cho Filled/Elevated/Outlined/TextButton',
          () {
        for (final (name, style) in [
          ('filledButtonTheme', theme.filledButtonTheme.style),
          ('elevatedButtonTheme', theme.elevatedButtonTheme.style),
          ('outlinedButtonTheme', theme.outlinedButtonTheme.style),
          ('textButtonTheme', theme.textButtonTheme.style),
        ]) {
          final size = style?.minimumSize?.resolve(<WidgetState>{});
          expect(size, isNotNull, reason: '$name chưa đặt minimumSize');
          expect(size!.height, greaterThanOrEqualTo(48.0), reason: name);
        }
      });

      test('AC#4 tương phản WCAG AA ≥ 4.5:1 cho các cặp màu chữ/nền', () {
        final cs = theme.colorScheme;
        final pairs = <(String, Color, Color)>[
          ('onSurface/surface', cs.onSurface, cs.surface),
          ('onPrimary/primary', cs.onPrimary, cs.primary),
          ('onPrimaryContainer/primaryContainer', cs.onPrimaryContainer,
              cs.primaryContainer),
          ('onSecondaryContainer/secondaryContainer', cs.onSecondaryContainer,
              cs.secondaryContainer),
          ('onError/error', cs.onError, cs.error),
          ('onSurfaceVariant/surface', cs.onSurfaceVariant, cs.surface),
        ];
        final failures = <String>[];
        for (final (name, fg, bg) in pairs) {
          final ratio = _contrast(fg, bg);
          if (ratio < _wcagAaNormal) {
            failures.add('$name = ${ratio.toStringAsFixed(2)}:1');
          }
        }
        expect(failures, isEmpty, reason: 'dưới 4.5:1: $failures');
      });

      testWidgets('AC#4 Text mặc định trong Scaffold hiển thị ≥ 18 sp',
          (tester) async {
        await tester.pumpWidget(MaterialApp(
          theme: theme,
          home: const Scaffold(body: Text('Chữ mặc định', key: Key('plain'))),
        ));
        final rich = tester.widget<RichText>(find.descendant(
          of: find.byKey(const Key('plain')),
          matching: find.byType(RichText),
        ));
        expect(rich.text.style?.fontSize, greaterThanOrEqualTo(18.0));
      });

      testWidgets('AC#4 4 loại nút hiển thị cao ≥ 48 dp', (tester) async {
        await tester.pumpWidget(MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FilledButton(
                    key: const Key('b-filled'),
                    onPressed: () {},
                    child: const Text('A')),
                ElevatedButton(
                    key: const Key('b-elevated'),
                    onPressed: () {},
                    child: const Text('B')),
                OutlinedButton(
                    key: const Key('b-outlined'),
                    onPressed: () {},
                    child: const Text('C')),
                TextButton(
                    key: const Key('b-text'),
                    onPressed: () {},
                    child: const Text('D')),
              ],
            ),
          ),
        ));
        for (final k in ['b-filled', 'b-elevated', 'b-outlined', 'b-text']) {
          expect(tester.getSize(find.byKey(Key(k))).height,
              greaterThanOrEqualTo(48.0),
              reason: k);
        }
      });
    });
  }
}
