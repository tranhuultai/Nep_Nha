import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';

// Không khởi tạo Firebase ở đây: story 1.4 khởi tạo lười trong AuthService.
void main() => runApp(const ProviderScope(child: NepNhaApp()));
