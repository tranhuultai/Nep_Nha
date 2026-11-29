import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/paths.dart';

// Stub story 1.1; story 3.2 thay bằng màn hình Lịch thật.
final List<RouteBase> calendarRoutes = [
  GoRoute(
    path: AppPaths.calendar,
    builder: (_, _) => const Scaffold(
        body: Center(child: Text('Lịch', key: Key('stub-calendar')))),
  ),
];
