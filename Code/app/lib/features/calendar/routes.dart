import 'package:go_router/go_router.dart';

import '../../app/paths.dart';
import 'ui/calendar_screen.dart';

final List<RouteBase> calendarRoutes = [
  GoRoute(path: AppPaths.calendar, builder: (_, _) => const CalendarScreen()),
];
