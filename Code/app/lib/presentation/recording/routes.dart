import 'package:go_router/go_router.dart';

import '../../app/paths.dart';
import 'ui/recording_screen.dart';

/// Story 5.2: `?subject=<id>` chọn sẵn người được kể.
final List<RouteBase> recordingRoutes = [
  GoRoute(
    path: AppPaths.recording,
    builder: (_, state) =>
        RecordingScreen(subjectId: state.uri.queryParameters['subject']),
  ),
];
