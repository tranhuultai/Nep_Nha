// Story 3.3 AC1, AC2 · NotificationService đặt nhắc từ planReminders qua cổng plugin giả.
import 'package:flutter_local_notifications/flutter_local_notifications.dart'
    show AndroidScheduleMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/services/notification_service.dart';
import 'package:nepnha_core/nepnha_core.dart';

import '../features/reminders/fake_port.dart';

PlannedReminder _r(
  SolarDate d, {
  int off = 0,
  int hour = 7,
  String ref = 'p',
}) => PlannedReminder(
  refId: ref,
  eventDate: addDays(d, off),
  offsetDays: off,
  notifyDate: d,
  hour: hour,
);

ReminderEntry _e(PlannedReminder r) =>
    (plan: r, title: 'T ${r.refId}', body: 'B ${r.offsetDays}');

// 06:00 giờ VN ngày 10/01/2027.
final _now = DateTime.utc(2027, 1, 9, 23);

SolarDate addDays(SolarDate d, int n) {
  final t = DateTime.utc(d.year, d.month, d.day + n);
  return SolarDate(t.year, t.month, t.day);
}

void main() {
  test('AC1 có quyền exact → exactAllowWhileIdle', () async {
    final port = FakePort(exact: true);
    final res = await NotificationService(port)
        .rescheduleAll([_e(_r(const SolarDate(2027, 1, 12)))], nowUtc: _now);
    expect(res, isA<Ok<int>>());
    expect(port.scheduled.single.mode, AndroidScheduleMode.exactAllowWhileIdle);
  });

  test('AC1 không có quyền exact → inexactAllowWhileIdle', () async {
    final port = FakePort();
    await NotificationService(port)
        .rescheduleAll([_e(_r(const SolarDate(2027, 1, 12)))], nowUtc: _now);
    expect(
      port.scheduled.single.mode,
      AndroidScheduleMode.inexactAllowWhileIdle,
    );
  });

  test('AC2 đặt lại toàn bộ: hủy nhắc đang chờ trước khi đặt', () async {
    final port = FakePort();
    final svc = NotificationService(port);
    await svc.rescheduleAll([
      _e(_r(const SolarDate(2027, 1, 12), ref: 'a')),
      _e(_r(const SolarDate(2027, 1, 13), ref: 'b')),
    ], nowUtc: _now);
    await svc.rescheduleAll([
      _e(_r(const SolarDate(2027, 1, 14), ref: 'c')),
    ], nowUtc: _now);
    expect(port.calls.first, 'cancelPending');
    expect(port.calls.where((c) => c == 'cancelPending'), hasLength(2));
    expect(port.scheduled.map((s) => s.title), ['T c']);
  });

  test('Mặc định giờ Việt Nam khi chưa biết múi giờ máy', () async {
    final port = FakePort();
    await NotificationService(port).rescheduleAll([
      _e(_r(const SolarDate(2027, 1, 12), hour: 7)),
    ], nowUtc: _now);
    final at = port.scheduled.single.at;
    expect(at.toUtc(), DateTime.utc(2027, 1, 12, 0));
    expect(at.location.name, 'Asia/Ho_Chi_Minh');
  });

  test('AC2 đổi múi giờ: nhắc lúc 7 giờ theo giờ địa phương mới', () async {
    final port = FakePort();
    await NotificationService(port).rescheduleAll(
      [_e(_r(const SolarDate(2027, 1, 12), hour: 7))],
      nowUtc: _now,
      timeZone: 'America/Los_Angeles',
    );
    final at = port.scheduled.single.at;
    expect(at.location.name, 'America/Los_Angeles');
    expect((at.year, at.month, at.day, at.hour), (2027, 1, 12, 7));
    expect(at.toUtc(), DateTime.utc(2027, 1, 12, 15));
  });

  test('Múi giờ lạ → về giờ Việt Nam, không lỗi', () async {
    final port = FakePort();
    final res = await NotificationService(port).rescheduleAll(
      [_e(_r(const SolarDate(2027, 1, 12)))],
      nowUtc: _now,
      timeZone: 'Không/Có',
    );
    expect(res, const Ok(1));
    expect(port.scheduled.single.at.location.name, 'Asia/Ho_Chi_Minh');
  });

  test(
    'Nhắc hôm nay bị hệ thống hoãn (còn chờ) không mất khi đặt lại',
    () async {
      final port = FakePort();
      final svc = NotificationService(port);
      final today7 = _e(_r(const SolarDate(2027, 1, 10), hour: 7, ref: 'x'));
      await svc.rescheduleAll([today7], nowUtc: _now); // 06:00: hẹn 07:00
      // 08:00 VN: hệ thống còn giữ nhắc 07:00 (inexact bị hoãn), người dùng mở app.
      final eight = DateTime.utc(2027, 1, 10, 1);
      final res = await svc.rescheduleAll([today7], nowUtc: eight);
      expect(res, const Ok(1));
      expect(
        port.scheduled.single.at.toUtc(),
        eight.add(NotificationService.lateDelay),
      );
    },
  );

  test('Nhắc hôm nay đã hiện (không còn chờ) thì không đặt lại', () async {
    final port = FakePort();
    final svc = NotificationService(port);
    final today7 = _e(_r(const SolarDate(2027, 1, 10), hour: 7, ref: 'x'));
    await svc.rescheduleAll([today7], nowUtc: _now);
    port.pending = {};
    final res = await svc.rescheduleAll([
      today7,
    ], nowUtc: DateTime.utc(2027, 1, 10, 1));
    expect(res, const Ok(0));
    expect(port.scheduled, isEmpty);
  });

  test('Mốc đã qua bị bỏ, mốc hôm nay chưa tới giờ vẫn đặt', () async {
    final port = FakePort();
    final res = await NotificationService(port).rescheduleAll([
      _e(_r(const SolarDate(2027, 1, 9))), // hôm qua
      _e(_r(const SolarDate(2027, 1, 10), hour: 5)), // hôm nay, đã qua 5 giờ
      _e(_r(const SolarDate(2027, 1, 10), hour: 7, ref: 'x')), // hôm nay 7 giờ
    ], nowUtc: _now);
    expect(res, const Ok(1));
    expect(port.scheduled.single.title, 'T x');
  });

  test(
    'Hơn 200 nhắc: giữ 200 mốc sớm nhất (ADR-011), id không trùng',
    () async {
      final port = FakePort();
      final entries = [
        for (var i = 0; i < 240; i++)
          _e(_r(addDays(const SolarDate(2027, 1, 11), i ~/ 4), ref: 'p$i')),
      ];
      final res = await NotificationService(port)
          .rescheduleAll(entries, nowUtc: _now);
      expect(NotificationService.maxScheduled, 200);
      expect(res, const Ok(200));
      expect(port.scheduled.map((s) => s.id).toSet(), hasLength(200));
      expect(port.scheduled.map((s) => s.title).toSet(), hasLength(200));
      expect(port.scheduled.map((s) => s.key).toSet(), hasLength(200));
    },
  );

  test('Quá giới hạn alarm của Android: chỉ giữ các mốc sớm nhất', () async {
    final port = FakePort();
    final entries = [
      for (var i = NotificationService.maxScheduled + 50; i > 0; i--)
        _e(_r(addDays(const SolarDate(2027, 1, 11), i), ref: 'p$i')),
    ];
    final res = await NotificationService(port)
        .rescheduleAll(entries, nowUtc: _now);
    expect(res, const Ok(NotificationService.maxScheduled));
    expect(port.scheduled.first.title, 'T p1');
    expect(port.scheduled.last.title, 'T p${NotificationService.maxScheduled}');
  });

  test(
    'Hai lần đặt lại chồng lấn: chạy nối tiếp, chỉ còn bộ của lần sau',
    () async {
      final port = FakePort(slow: true);
      final svc = NotificationService(port);
      await Future.wait([
        svc.rescheduleAll([
          _e(_r(const SolarDate(2027, 1, 12), ref: 'a')),
          _e(_r(const SolarDate(2027, 1, 13), ref: 'b')),
        ], nowUtc: _now),
        svc.rescheduleAll([
          _e(_r(const SolarDate(2027, 1, 14), ref: 'c')),
        ], nowUtc: _now),
      ]);
      expect(port.scheduled.map((s) => s.title), ['T c']);
      expect(port.calls, [
        'cancelPending',
        'schedule',
        'schedule',
        'cancelPending',
        'schedule',
      ]);
    },
  );

  test('Plugin lỗi → Err, không ném ra ngoài (ADR-006)', () async {
    final port = FakePort(fail: true);
    final res = await NotificationService(port)
        .rescheduleAll([_e(_r(const SolarDate(2027, 1, 12)))], nowUtc: _now);
    expect(res, isA<Err<int>>());
  });
}
