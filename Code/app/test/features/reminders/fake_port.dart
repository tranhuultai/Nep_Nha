// Story 3.3 · cổng plugin thông báo giả dùng chung cho test (chỉ được import).
import 'package:flutter_local_notifications/flutter_local_notifications.dart'
    show AndroidScheduleMode;
import 'package:nepnha/services/notification_service.dart';
import 'package:timezone/timezone.dart' as tz;

final class FakePort implements NotificationsPort {
  FakePort({this.exact = false, this.fail = false, this.slow = false});
  bool exact;
  bool fail;

  /// Mỗi lệnh plugin nhường một lượt event loop (để thử gọi chồng lấn).
  bool slow;
  bool granted = false;
  bool on = true;
  int permissionRequests = 0;

  /// Khóa hệ thống còn giữ mà chưa hiện; null → mọi nhắc đã hẹn đều còn chờ.
  Set<String>? pending;
  final calls = <String>[];
  final scheduled =
      <
        ({
          int id,
          String title,
          String body,
          tz.TZDateTime at,
          AndroidScheduleMode mode,
          String key,
        })
      >[];

  @override
  Future<bool> canScheduleExact() async => exact;

  @override
  Future<Set<String>> pendingKeys() async =>
      pending ?? {for (final s in scheduled) s.key};

  @override
  Future<void> cancelPending() async {
    if (slow) await Future<void>.delayed(Duration.zero);
    calls.add('cancelPending');
    scheduled.clear();
    pending = null;
  }

  @override
  Future<bool> enabled() async => on;
  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    on = granted;
    return granted;
  }

  @override
  Future<void> schedule(
    int id,
    String title,
    String body,
    tz.TZDateTime at,
    AndroidScheduleMode mode,
    String key,
  ) async {
    if (slow) await Future<void>.delayed(Duration.zero);
    if (fail) throw StateError('plugin hỏng');
    calls.add('schedule');
    scheduled.add((
      id: id,
      title: title,
      body: body,
      at: at,
      mode: mode,
      key: key,
    ));
  }
}
