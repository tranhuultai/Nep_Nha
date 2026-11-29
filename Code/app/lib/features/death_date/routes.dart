import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/paths.dart';

// Stub story 1.1; story 2.8 thay bằng màn hình nhập ngày mất thật.
final List<RouteBase> deathDateRoutes = [
  GoRoute(
    path: AppPaths.deathDate,
    builder: (_, _) => const Scaffold(
        body: Center(child: Text('Ngày mất', key: Key('stub-death-date')))),
  ),
];
