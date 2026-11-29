import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/paths.dart';

// Stub story 1.1; story 3.2 thay bằng màn hình Hôm nay thật.
final List<RouteBase> todayRoutes = [
  GoRoute(
    path: AppPaths.today,
    builder: (_, _) => const Scaffold(
        body: Center(child: Text('Hôm nay', key: Key('stub-today')))),
  ),
];
