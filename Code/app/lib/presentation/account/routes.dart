import 'package:go_router/go_router.dart';

import '../../app/paths.dart';
import 'ui/account_screen.dart';

/// Story 9.3: Tài khoản, xóa tài khoản.
final List<RouteBase> accountRoutes = [
  GoRoute(path: AppPaths.account, builder: (_, _) => const AccountScreen()),
];
