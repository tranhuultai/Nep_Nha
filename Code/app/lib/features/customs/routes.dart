import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

// Stub X2 (story 1.1, TV2 tạo theo ngoại lệ X2); story 6.4 của TV1 thay bằng màn hình thật.
final List<RouteBase> customsRoutes = [
  GoRoute(
    path: '/customs',
    builder: (_, _) => const Scaffold(
        body: Center(child: Text('Phong tục', key: Key('stub-customs')))),
  ),
];
