import 'package:go_router/go_router.dart';

import 'ui/customs_screen.dart';

// Chi tiết thẻ và hỏi đáp mở bằng Navigator.push, không thêm path (test TV2 khóa cây route).
final List<RouteBase> customsRoutes = [
  GoRoute(path: '/customs', builder: (_, _) => const CustomsScreen()),
];
