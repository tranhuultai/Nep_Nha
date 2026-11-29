import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/paths.dart';

// Stub story 1.1; story 8.3/8.4 thay bằng màn hình xuất dữ liệu thật.
final List<RouteBase> exportRoutes = [
  GoRoute(
    path: AppPaths.export,
    builder: (_, _) => const Scaffold(
        body: Center(child: Text('Xuất dữ liệu', key: Key('stub-export')))),
  ),
];
