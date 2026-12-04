import 'package:go_router/go_router.dart';

import '../../app/paths.dart';
import 'ui/today_screen.dart';

final List<RouteBase> todayRoutes = [
  GoRoute(path: AppPaths.today, builder: (_, _) => const TodayScreen()),
];
