import 'package:go_router/go_router.dart';

import '../../app/paths.dart';
import 'ui/family_tree_screen.dart';

/// Story 2.6: màn Gia phả (thẻ thứ 3 của thanh dưới).
final List<RouteBase> familyTreeRoutes = [
  GoRoute(
    path: AppPaths.familyTree,
    builder: (_, _) => const FamilyTreeScreen(),
  ),
];
