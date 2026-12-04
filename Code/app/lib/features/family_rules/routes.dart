import 'package:go_router/go_router.dart';

import '../../app/paths.dart';
import 'ui/family_rules_screen.dart';

final List<RouteBase> familyRulesRoutes = [
  GoRoute(
    path: AppPaths.familyRules,
    builder: (_, _) => const FamilyRulesScreen(),
  ),
];
