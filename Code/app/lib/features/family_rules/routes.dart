import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/paths.dart';

// Stub story 1.1; story 3.4 thay bằng màn hình Nếp nhà thật.
final List<RouteBase> familyRulesRoutes = [
  GoRoute(
    path: AppPaths.familyRules,
    builder: (_, _) => const Scaffold(
        body: Center(child: Text('Nếp nhà', key: Key('stub-family-rules')))),
  ),
];
