import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/paths.dart';

// Stub story 1.1; story 9.1 thay bằng màn hình sao lưu thật.
final List<RouteBase> backupRoutes = [
  GoRoute(
    path: AppPaths.backup,
    builder: (_, _) => const Scaffold(
        body: Center(child: Text('Sao lưu', key: Key('stub-backup')))),
  ),
];
