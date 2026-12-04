import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../services/ics_service.dart';
import '../../../services/notification_service.dart';
import '../../family_rules/controller/family_rules_controller.dart';
import '../../today/controller/today_controller.dart';
import '../../today/ui/strings_vi.dart';
import '../ui/strings_vi.dart';

part 'reminders_controller.g.dart';

/// Cổng plugin thông báo; test thay bằng bản giả.
@Riverpod(keepAlive: true)
NotificationsPort notificationsPort(Ref ref) => PluginNotificationsPort();

@riverpod
IcsSharer icsSharer(Ref ref) => shareIcsWithSystem;

@riverpod
TextSharer textSharer(Ref ref) => shareTextWithSystem;

/// Mỗi lần app quay lại foreground thì tính lại provider này: người dùng có
/// thể vừa bật quyền trong Cài đặt, đổi múi giờ, hoặc mở lại app còn trong bộ nhớ.
void _refreshOnResume(Ref ref) {
  final l = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(l.dispose);
}

/// Thông báo của app đang được phép (AC3). Không hỏi được plugin thì coi như
/// đang bật để mục Cần xem không báo nhầm.
@riverpod
Future<bool> notificationsEnabled(Ref ref) async {
  _refreshOnResume(ref);
  try {
    return await ref.watch(notificationsPortProvider).enabled();
  } catch (_) {
    return true;
  }
}

/// Múi giờ IANA của máy; không đọc được → giờ Việt Nam.
@riverpod
Future<String> deviceTimeZone(Ref ref) async {
  try {
    return (await FlutterTimezone.getLocalTimezone()).identifier;
  } catch (_) {
    return vnTimeZone;
  }
}

/// Đặt lại toàn bộ nhắc (AC2): khi mở app hoặc quay lại app (kể cả sau khi
/// đổi múi giờ), và mỗi khi lịch giỗ, lễ tết hoặc nếp nhà đổi. Sau khi khởi
/// động lại máy, receiver của plugin đặt lại các nhắc đã hẹn.
@Riverpod(keepAlive: true)
Future<Result<int>> reminderSync(Ref ref) async {
  _refreshOnResume(ref);
  final schedule = await ref.watch(familyScheduleProvider.future);
  final snapshot = await ref.watch(familyRulesSnapshotProvider.future);
  final timeZone = await ref.watch(deviceTimeZoneProvider.future);
  final clock = ref.watch(familyClockProvider);
  final entries = [
    for (final r in schedule.reminders)
      (
        plan: r,
        title: switch (snapshot.personById(r.refId)) {
          final p? => RemindersStrings.gioEvent(displayName(p)),
          null => TodayStrings.holiday(r.refId),
        },
        body: RemindersStrings.notifyBody(
          r.offsetDays,
          r.eventDate,
          toLunar(r.eventDate, CalendarTz.utc7),
        ),
      ),
  ];
  return NotificationService(ref.watch(notificationsPortProvider))
      .rescheduleAll(entries, nowUtc: clock.nowUtc(), timeZone: timeZone);
}

/// Giỗ sắp tới (kể cả hôm nay) để thêm vào lịch hoặc gửi lời mời.
typedef ReminderGio = ({GioOccurrence gio, Person? person, String name});

@riverpod
Future<List<ReminderGio>> upcomingGio(Ref ref) async {
  final schedule = await ref.watch(familyScheduleProvider.future);
  final snapshot = await ref.watch(familyRulesSnapshotProvider.future);
  final today = vnToday(ref.watch(familyClockProvider));
  final gio =
      schedule.gio
          .where(
            (g) => g.kind == GioKind.gio && g.solarDate.compareTo(today) >= 0,
          )
          .toList()
        ..sort((a, b) => a.solarDate.compareTo(b.solarDate));
  return [
    for (final g in gio.take(10))
      (
        gio: g,
        person: snapshot.personById(g.personId),
        name: displayName(snapshot.personById(g.personId)),
      ),
  ];
}

/// Bật nhắc, thêm giỗ vào lịch, gửi lời mời.
@riverpod
class RemindersController extends _$RemindersController {
  @override
  void build() {}

  /// Xin quyền thông báo (AC3) rồi đặt lại nhắc. Trả quyền sau khi hỏi.
  Future<Result<bool>> enable() async {
    try {
      final granted = await ref
          .read(notificationsPortProvider)
          .requestPermission();
      ref
        ..invalidate(notificationsEnabledProvider)
        ..invalidate(reminderSyncProvider);
      return Ok(granted);
    } catch (e) {
      return Err(Unknown(e));
    }
  }

  /// Mở tệp `.ics` của ngày giỗ bằng ứng dụng lịch (AC4).
  Future<Result<void>> addToCalendar(ReminderGio g) async {
    try {
      final d = g.gio.solarDate;
      final ics = buildGioIcs(
        uid: 'gio-${g.gio.personId}-${g.gio.lunarYear}@nepnha',
        date: d,
        summary: RemindersStrings.gioEvent(g.name),
        description: RemindersStrings.icsDescription(g.gio.lunarDate),
        stampUtc: ref.read(familyClockProvider).nowUtc(),
      );
      final dm = TodayStrings.dm(d).split('/').reversed.join('-');
      await ref.read(icsSharerProvider)(
        Uint8List.fromList(utf8.encode(ics)),
        'gio-${d.year}-$dm.ics',
      );
      return const Ok(null);
    } catch (e) {
      return Err(Unknown(e));
    }
  }

  /// Gửi lời mời giỗ qua bảng chia sẻ (AC5).
  Future<Result<void>> invite(
    ReminderGio g, {
    required String name,
    required String place,
  }) async {
    final n = name.trim();
    final p = place.trim();
    if (n.isEmpty || p.isEmpty) return const Err(Unknown('loi-moi-thieu'));
    try {
      await ref.read(textSharerProvider)(
        RemindersStrings.inviteText(
          name: n,
          solar: g.gio.solarDate,
          lunarDate: g.gio.lunarDate,
          place: p,
        ),
      );
      return const Ok(null);
    } catch (e) {
      return Err(Unknown(e));
    }
  }
}
