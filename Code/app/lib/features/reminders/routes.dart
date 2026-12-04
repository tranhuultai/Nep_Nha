import 'package:go_router/go_router.dart';

import '../../app/paths.dart';
import 'ui/reminders_screen.dart';

// Story 3.3: màn Nhắc giỗ thật (giữ key stub-reminders cho test điều hướng).
final List<RouteBase> remindersRoutes = [
  GoRoute(path: AppPaths.reminders, builder: (_, _) => const RemindersScreen()),
];
