import 'package:go_router/go_router.dart';

import '../../app/paths.dart';
import 'ui/backup_screen.dart';

/// Story 9.1: Sao lưu và khôi phục.
final List<RouteBase> backupRoutes = [
  GoRoute(path: AppPaths.backup, builder: (_, _) => const BackupScreen()),
];
