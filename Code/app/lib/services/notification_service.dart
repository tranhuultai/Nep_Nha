import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Một mốc nhắc kèm chữ hiển thị (chữ do feature soạn, ADR-007).
typedef ReminderEntry = ({PlannedReminder plan, String title, String body});

/// Cổng tới plugin thông báo; test thay bằng bản giả (story 3.3 AC1).
abstract interface class NotificationsPort {
  /// Thông báo của app đang được phép hiện.
  Future<bool> enabled();

  /// Xin `POST_NOTIFICATIONS`; trả quyền sau khi hỏi.
  Future<bool> requestPermission();

  /// Đã có quyền `SCHEDULE_EXACT_ALARM`.
  Future<bool> canScheduleExact();

  /// Khóa (payload) của các nhắc đã hẹn mà chưa hiện.
  Future<Set<String>> pendingKeys();

  /// Hủy các nhắc đã hẹn; không xóa thông báo đang hiện trên thanh thông báo.
  Future<void> cancelPending();

  Future<void> schedule(
    int id,
    String title,
    String body,
    tz.TZDateTime at,
    AndroidScheduleMode mode,
    String key,
  );
}

var _tzReady = false;

/// Múi giờ theo tên IANA; tên lạ hoặc rỗng → giờ Việt Nam.
tz.Location locationOf(String? name) {
  if (!_tzReady) {
    tzdata.initializeTimeZones();
    _tzReady = true;
  }
  try {
    return tz.getLocation(name ?? vnTimeZone);
  } catch (_) {
    return tz.getLocation(vnTimeZone);
  }
}

const vnTimeZone = 'Asia/Ho_Chi_Minh';

/// Khóa ổn định của một mốc nhắc (payload thông báo).
String reminderKey(PlannedReminder r) =>
    '${r.refId}|${r.eventDate.year}-${r.eventDate.month}-${r.eventDate.day}|${r.offsetDays}';

/// Đặt nhắc từ `planReminders` (ADR-011: lịch cuộn, exact nếu được cấp quyền).
final class NotificationService {
  NotificationService(this._port);

  final NotificationsPort _port;

  /// ADR-011: tối đa khoảng 200 nhắc (Android giới hạn 500 alarm mỗi app).
  static const maxScheduled = 200;

  /// Mốc nhắc đã qua giờ nhưng hệ thống còn giữ (inexact bị hoãn) được đặt
  /// lại sau chừng này, để đặt lại không làm mất nhắc.
  static const lateDelay = Duration(minutes: 1);

  /// Hủy các nhắc đang chờ rồi đặt lại mọi mốc chưa qua, sớm nhất trước, theo
  /// giờ [timeZone] của máy. Trả số mốc đã đặt. Các lần gọi trên cùng cổng
  /// chạy nối tiếp để hai lần đặt lại không xen nhau.
  Future<Result<int>> rescheduleAll(
    List<ReminderEntry> entries, {
    required DateTime nowUtc,
    String? timeZone,
  }) {
    final run = (_queue[_port] ?? Future<void>.value()).then<Result<int>>(
      (_) => _reschedule(entries, nowUtc, timeZone),
    );
    _queue[_port] = run.then<void>((_) {});
    return run;
  }

  static final _queue = Expando<Future<void>>();

  Future<Result<int>> _reschedule(
    List<ReminderEntry> entries,
    DateTime nowUtc,
    String? timeZone,
  ) async {
    try {
      final loc = locationOf(timeZone);
      final now = tz.TZDateTime.from(nowUtc, loc);
      final pending = await _port.pendingKeys();
      final timed = <({ReminderEntry e, tz.TZDateTime at})>[];
      for (final e in entries) {
        final d = e.plan.notifyDate;
        final at = tz.TZDateTime(loc, d.year, d.month, d.day, e.plan.hour);
        if (at.isAfter(now)) {
          timed.add((e: e, at: at));
        } else if (pending.contains(reminderKey(e.plan)) &&
            d.year == now.year &&
            d.month == now.month &&
            d.day == now.day) {
          // Hôm nay, đã qua giờ mà chưa hiện: hệ thống đang hoãn, giữ lại.
          timed.add((e: e, at: now.add(lateDelay)));
        }
      }
      timed.sort((a, b) => a.at.compareTo(b.at));
      final mode = await _port.canScheduleExact()
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle;
      await _port.cancelPending();
      final keep = timed.take(maxScheduled).toList();
      for (var i = 0; i < keep.length; i++) {
        final t = keep[i];
        await _port.schedule(
          i,
          t.e.title,
          t.e.body,
          t.at,
          mode,
          reminderKey(t.e.plan),
        );
      }
      return Ok(keep.length);
    } catch (e) {
      return Err(Unknown(e));
    }
  }
}

/// [NotificationsPort] trên flutter_local_notifications (Android).
final class PluginNotificationsPort implements NotificationsPort {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<AndroidFlutterLocalNotificationsPlugin?>? _android;

  Future<AndroidFlutterLocalNotificationsPlugin?> _ready() {
    final f = _android ??= () async {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
      );
      return _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
    }();
    // Khởi tạo lỗi thì lần sau thử lại, không giữ Future lỗi mãi.
    return f.catchError((Object e) {
      _android = null;
      throw e;
    });
  }

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'nhac-gio',
      'Nhắc giỗ và lễ tết',
      channelDescription: 'Nhắc trước 7, 3, 1 ngày và đúng ngày',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  @override
  Future<bool> enabled() async =>
      await (await _ready())?.areNotificationsEnabled() ?? false;

  @override
  Future<bool> requestPermission() async =>
      await (await _ready())?.requestNotificationsPermission() ?? false;

  @override
  Future<bool> canScheduleExact() async =>
      await (await _ready())?.canScheduleExactNotifications() ?? false;

  @override
  Future<Set<String>> pendingKeys() async {
    await _ready();
    return {
      for (final p in await _plugin.pendingNotificationRequests())
        if (p.payload case final k? when k.isNotEmpty) k,
    };
  }

  @override
  Future<void> cancelPending() async {
    await _ready();
    await _plugin.cancelAllPendingNotifications();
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
    await _ready();
    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: at,
      notificationDetails: _details,
      androidScheduleMode: mode,
      payload: key,
    );
  }
}
