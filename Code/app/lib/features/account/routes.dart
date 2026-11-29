import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/paths.dart';

// Stub story 1.1; story 9.3 thay bằng màn hình tài khoản thật.
final List<RouteBase> accountRoutes = [
  GoRoute(
    path: AppPaths.account,
    builder: (_, _) => const Scaffold(
        body: Center(child: Text('Tài khoản', key: Key('stub-account')))),
  ),
];
