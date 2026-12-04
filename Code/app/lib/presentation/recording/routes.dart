import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/paths.dart';

// Stub story 1.1; story 5.2 thay bằng màn hình ghi âm thật.
final List<RouteBase> recordingRoutes = [
  GoRoute(
    path: AppPaths.recording,
    builder: (_, _) => const Scaffold(
        body: Center(child: Text('Ghi âm', key: Key('stub-recording')))),
  ),
];
