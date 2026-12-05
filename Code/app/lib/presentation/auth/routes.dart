import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/paths.dart';
import 'controller/auth_providers.dart';
import 'ui/auth_screens.dart';

/// Story 1.4: Khởi động, Đăng nhập, Tạo tài khoản.
final List<RouteBase> authRoutes = [
  GoRoute(path: AppPaths.start, builder: (_, _) => const StartScreen()),
  GoRoute(path: AppPaths.signIn, builder: (_, _) => const SignInScreen()),
  GoRoute(path: AppPaths.signUp, builder: (_, _) => const SignUpScreen()),
];

/// Lần đầu mở ứng dụng phải đăng nhập (ADR-004). Firebase giữ người đã đăng nhập
/// trên máy nên lần sau vào thẳng, kể cả khi không có mạng (NFR-003).
FutureOr<String?> authRedirect(Ref ref, GoRouterState state) {
  final signedIn = ref.read(authServiceProvider).currentUser != null;
  final inAuth = state.matchedLocation.startsWith(AppPaths.start);
  if (!signedIn) return inAuth ? null : AppPaths.start;
  return inAuth ? AppPaths.today : null;
}

/// Làm mới router khi đăng nhập/đăng xuất.
Listenable? authRefresh(Ref ref) {
  final n = ValueNotifier(0);
  final sub = ref.read(authServiceProvider).changes().listen((_) => n.value++);
  ref.onDispose(() {
    sub.cancel();
    n.dispose();
  });
  return n;
}
