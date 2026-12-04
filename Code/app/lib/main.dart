import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'services/firebase_bootstrap.dart';

// Khởi tạo Firebase trước runApp để biết người đã đăng nhập ngay cả khi không có mạng.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initFirebase();
  runApp(const ProviderScope(child: NepNhaApp()));
}
