import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../presentation/account/routes.dart';
import '../presentation/auth/routes.dart';
import '../presentation/backup/routes.dart';
import '../features/calendar/routes.dart';
import '../features/customs/routes.dart';
import '../presentation/death_date/routes.dart';
import '../features/export/routes.dart';
import '../features/family_rules/routes.dart';
import '../presentation/family_tree/routes.dart';
import '../features/kinship/routes.dart';
import '../presentation/person/routes.dart';
import '../presentation/recording/routes.dart';
import '../features/reminders/routes.dart';
import '../features/ritual/routes.dart';
import '../features/today/routes.dart';
import 'paths.dart';
import 'shell_scaffold.dart';

/// Ghép sẵn 15 danh sách route của các tính năng (ADR-018). Story sau chỉ sửa
/// `features/<f>/routes.dart`, không sửa file này.
GoRouter buildRouter({
  required Ref ref,
  String initialLocation = AppPaths.start,
}) {
  return GoRouter(
    initialLocation: initialLocation,
    redirect: (context, state) => authRedirect(ref, state),
    refreshListenable: authRefresh(ref),
    routes: [
      ...authRoutes,
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            ShellScaffold(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(routes: todayRoutes),
          StatefulShellBranch(routes: calendarRoutes),
          StatefulShellBranch(routes: familyTreeRoutes),
          StatefulShellBranch(routes: customsRoutes),
          StatefulShellBranch(routes: familyRulesRoutes),
        ],
      ),
      ...personRoutes,
      ...deathDateRoutes,
      ...remindersRoutes,
      ...recordingRoutes,
      ...backupRoutes,
      ...exportRoutes,
      ...accountRoutes,
      ...kinshipRoutes,
      ...ritualRoutes,
    ],
  );
}

final routerProvider = Provider<GoRouter>((ref) {
  final router = buildRouter(ref: ref);
  ref.onDispose(router.dispose);
  return router;
});
