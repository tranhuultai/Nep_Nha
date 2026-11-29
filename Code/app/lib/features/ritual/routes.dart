import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

// Stub X2 (story 1.1, TV2 tạo theo ngoại lệ X2); story 7.3 của TV1 thay bằng màn hình thật.
final List<RouteBase> ritualRoutes = [
  GoRoute(
    path: '/ritual',
    builder: (_, _) => const Scaffold(
        body: Center(child: Text('Văn khấn', key: Key('stub-ritual')))),
  ),
];
