import 'package:go_router/go_router.dart';

import 'ui/kinship_screen.dart';

// Lối vào từ hồ sơ người: /kinship?from=&to= (story 4.3 AC4). Không thêm path (test TV2 khóa cây route).
final List<RouteBase> kinshipRoutes = [
  GoRoute(
    path: '/kinship',
    builder: (_, state) => KinshipScreen(
      from: state.uri.queryParameters['from'],
      to: state.uri.queryParameters['to'],
    ),
  ),
];
