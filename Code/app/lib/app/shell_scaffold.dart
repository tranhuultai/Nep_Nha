import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'strings_common_vi.dart';
import 'theme.dart';

/// Khung 5 thẻ (AC #3). Trạng thái thẻ do go_router giữ, không dùng setState.
class ShellScaffold extends StatelessWidget {
  const ShellScaffold({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _onSelect(int index) => navigationShell.goBranch(
        index,
        // Bấm lại thẻ đang chọn thì về màn hình gốc của thẻ đó.
        initialLocation: index == navigationShell.currentIndex,
      );

  /// Chiều cao thanh tăng tuyến tính theo cỡ chữ hệ thống (đã kẹp), để nhãn
  /// xuống dòng vẫn nằm trọn trong thanh mà không phải giảm chữ hay cắt nhãn.
  static double _barHeight(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: kNavLabelMaxScale)
        .scale(1.0);
    final t = ((scale - 1.0) / (kNavLabelMaxScale - 1.0)).clamp(0.0, 1.0);
    return kNavBarHeight + (kNavBarMaxHeight - kNavBarHeight) * t;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      // Giới hạn phóng chữ riêng cho thanh thẻ để nhãn không tràn khi chữ hệ thống lớn.
      bottomNavigationBar: MediaQuery.withClampedTextScaling(
        maxScaleFactor: kNavLabelMaxScale,
        child: NavigationBar(
          height: _barHeight(context),
          selectedIndex: navigationShell.currentIndex,
          onDestinationSelected: _onSelect,
          destinations: const [
            NavigationDestination(
              key: Key('tab-today'),
              icon: Icon(Icons.today_outlined),
              selectedIcon: Icon(Icons.today),
              label: CommonStrings.tabToday,
            ),
            NavigationDestination(
              key: Key('tab-calendar'),
              icon: Icon(Icons.calendar_month_outlined),
              selectedIcon: Icon(Icons.calendar_month),
              label: CommonStrings.tabCalendar,
            ),
            NavigationDestination(
              key: Key('tab-family-tree'),
              icon: Icon(Icons.account_tree_outlined),
              selectedIcon: Icon(Icons.account_tree),
              label: CommonStrings.tabFamilyTree,
            ),
            NavigationDestination(
              key: Key('tab-customs'),
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon: Icon(Icons.menu_book),
              label: CommonStrings.tabCustoms,
            ),
            NavigationDestination(
              key: Key('tab-family-rules'),
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: CommonStrings.tabFamilyRules,
            ),
          ],
        ),
      ),
    );
  }
}
