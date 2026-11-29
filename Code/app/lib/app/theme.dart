import 'package:material_ui/material_ui.dart';

/// Cỡ chữ thân tối thiểu cho người lớn tuổi (AC #4).
const double kMinBodyFontSize = 18.0;

/// Vùng chạm tối thiểu (AC #4).
const double kMinTouchTarget = 48.0;

/// Chiều cao thanh điều hướng khi chữ hệ thống ở mức thường (1.0).
const double kNavBarHeight = 88.0;

/// Chiều cao thanh điều hướng khi chữ phóng tới mức kẹp [kNavLabelMaxScale]:
/// đủ cho nhãn xuống 2–3 dòng ở màn 360 dp mà không tràn đáy.
const double kNavBarMaxHeight = 136.0;

/// Mức phóng chữ tối đa cho nhãn thẻ (NavigationBar cũng tự kẹp ×1.3).
const double kNavLabelMaxScale = 1.3;

const _seed =Color(0xFF8D3B1F); // nâu đỏ trầm, gợi sơn mài/gỗ thờ.

/// Theme Material 3 cho người lớn tuổi: chữ thân ≥ 18 sp, nút ≥ 48 dp,
/// tương phản tăng (`contrastLevel`) để đạt WCAG AA ở cả nền sáng lẫn tối.
ThemeData buildNepNhaTheme({Brightness brightness = Brightness.light}) {
  final colorScheme = ColorScheme.fromSeed(
    seedColor: _seed,
    brightness: brightness,
    contrastLevel: 0.5,
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
  );

  final t = base.textTheme;
  final textTheme = t.copyWith(
    bodyLarge: t.bodyLarge?.copyWith(fontSize: 20, height: 1.4),
    bodyMedium: t.bodyMedium?.copyWith(fontSize: kMinBodyFontSize, height: 1.4),
    bodySmall: t.bodySmall?.copyWith(fontSize: 16, height: 1.4),
    labelLarge: t.labelLarge?.copyWith(fontSize: kMinBodyFontSize),
    labelMedium: t.labelMedium?.copyWith(fontSize: 16),
    titleMedium: t.titleMedium?.copyWith(fontSize: 20),
    titleLarge: t.titleLarge?.copyWith(fontSize: 24),
  );

  const minSize = Size(kMinTouchTarget * 2, kMinTouchTarget);
  const padding = EdgeInsets.symmetric(horizontal: 24, vertical: 12);
  final buttonText = textTheme.labelLarge;

  return base.copyWith(
    textTheme: textTheme,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: minSize,
        padding: padding,
        textStyle: buttonText,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        minimumSize: minSize,
        padding: padding,
        textStyle: buttonText,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: minSize,
        padding: padding,
        textStyle: buttonText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: minSize,
        padding: padding,
        textStyle: buttonText,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      // Chiều cao gốc; ShellScaffold tăng dần tới kNavBarMaxHeight theo cỡ chữ.
      height: kNavBarHeight,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      labelTextStyle: WidgetStatePropertyAll(
        textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
      ),
    ),
  );
}
