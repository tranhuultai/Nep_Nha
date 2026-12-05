import 'package:go_router/go_router.dart';

import '../../app/paths.dart';
import 'ui/death_date_screen.dart';

/// Story 2.8: `/death-date?id=<personId>`; không có id thì chọn người đã mất.
final List<RouteBase> deathDateRoutes = [
  GoRoute(
    path: AppPaths.deathDate,
    builder: (_, state) => DeathDateScreen(id: state.uri.queryParameters['id']),
  ),
];
