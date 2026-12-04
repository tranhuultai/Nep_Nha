import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../services/notification_service.dart';

part 'notifications_providers.g.dart';

/// Cổng plugin thông báo; test thay bằng bản giả.
@Riverpod(keepAlive: true)
NotificationsPort notificationsPort(Ref ref) => PluginNotificationsPort();

/// Mỗi lần app quay lại foreground thì tính lại provider này: người dùng có
/// thể vừa bật quyền trong Cài đặt, đổi múi giờ, hoặc mở lại app còn trong bộ nhớ.
void refreshOnResume(Ref ref) {
  final l = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(l.dispose);
}

/// Thông báo của app đang được phép (AC3). Không hỏi được plugin thì coi như
/// đang bật để mục Cần xem không báo nhầm.
@riverpod
Future<bool> notificationsEnabled(Ref ref) async {
  refreshOnResume(ref);
  try {
    return await ref.watch(notificationsPortProvider).enabled();
  } catch (_) {
    return true;
  }
}
