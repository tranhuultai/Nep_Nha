import 'package:go_router/go_router.dart';

import 'ui/ritual_screen.dart';

// Không thêm path (test TV2 khóa cây route).
final List<RouteBase> ritualRoutes = [
  GoRoute(path: '/ritual', builder: (_, _) => const RitualScreen()),
];
