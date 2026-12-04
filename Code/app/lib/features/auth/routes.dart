import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/paths.dart';

// Stub story 1.1; story 1.4 thay bằng màn hình đăng nhập thật.
final List<RouteBase> authRoutes = [
  // Tạm cho buổi demo trên trình giả lập: nút vào thẳng Hôm nay; story 1.4 thay
  // bằng màn đăng nhập thật.
  GoRoute(
    path: AppPaths.start,
    builder: (context, _) => Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Nếp Nhà',
              key: Key('stub-auth-start'),
              style: TextStyle(fontSize: 28),
            ),
            const SizedBox(height: 24),
            FilledButton(
              key: const Key('auth-enter'),
              style: FilledButton.styleFrom(minimumSize: const Size(48, 56)),
              onPressed: () => context.go(AppPaths.today),
              child: const Text('Vào ứng dụng', style: TextStyle(fontSize: 18)),
            ),
          ],
        ),
      ),
    ),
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
