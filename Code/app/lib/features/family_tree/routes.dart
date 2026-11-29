import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/paths.dart';

// Stub story 1.1; story 2.6 thay bằng màn hình Gia phả thật.
final List<RouteBase> familyTreeRoutes = [
  GoRoute(
    path: AppPaths.familyTree,
    builder: (_, _) => const Scaffold(
        body: Center(child: Text('Gia phả', key: Key('stub-family-tree')))),
  ),
];
