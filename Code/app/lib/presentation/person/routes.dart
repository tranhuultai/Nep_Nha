import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/paths.dart';

// Stub story 1.1; story 2.7 thay bằng màn hình hồ sơ người thật.
final List<RouteBase> personRoutes = [
  GoRoute(
    path: AppPaths.person,
    builder: (_, _) => const Scaffold(
        body: Center(child: Text('Hồ sơ', key: Key('stub-person')))),
  ),
];
