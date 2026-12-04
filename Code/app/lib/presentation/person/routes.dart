import 'package:go_router/go_router.dart';

import '../../app/paths.dart';
import 'ui/person_screen.dart';

/// Story 2.7: hồ sơ người; `/person?id=<id>` sửa, `/person` thêm mới.
final List<RouteBase> personRoutes = [
  GoRoute(
    path: AppPaths.person,
    builder: (_, state) => PersonScreen(id: state.uri.queryParameters['id']),
  ),
];
