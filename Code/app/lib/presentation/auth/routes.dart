import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/paths.dart';

// Stub story 1.1; story 1.4 thay bằng màn hình đăng nhập thật.
final List<RouteBase> authRoutes = [
  GoRoute(
    path: AppPaths.start,
    builder: (_, _) => const Scaffold(
        body: Center(child: Text('Nếp Nhà', key: Key('stub-auth-start')))),
  ),
  GoRoute(
    path: AppPaths.signIn,
    builder: (_, _) => const Scaffold(
        body: Center(child: Text('Đăng nhập', key: Key('stub-auth-sign-in')))),
  ),
  GoRoute(
    path: AppPaths.signUp,
    builder: (_, _) => const Scaffold(
        body: Center(child: Text('Tạo tài khoản', key: Key('stub-auth-sign-up')))),
  ),
];

/// Seam đăng nhập lần đầu (Q5). 1.4 trả về đường dẫn chuyển hướng khi chưa đăng nhập.
FutureOr<String?> authRedirect(Ref ref, GoRouterState state) => null;

/// Seam làm mới router khi trạng thái đăng nhập đổi (Q5). 1.4 cài đặt.
Listenable? authRefresh(Ref ref) => null;
