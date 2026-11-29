import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/paths.dart';

// Stub story 1.1; story 3.3 thay bằng màn hình nhắc giỗ thật.
final List<RouteBase> remindersRoutes = [
  GoRoute(
    path: AppPaths.reminders,
    builder: (_, _) => const Scaffold(
        body: Center(child: Text('Nhắc giỗ', key: Key('stub-reminders')))),
  ),
];
