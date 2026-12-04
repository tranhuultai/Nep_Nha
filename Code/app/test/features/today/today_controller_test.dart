// Story 3.2 · todayControllerProvider (plan 3.2 §Interfaces). Viết từ AC trước khi có mã (RED).
// AC1 dữ liệu màn Hôm nay (ngày dương/âm, can chi năm, giỗ kèm tiên thường, lễ tết, Cần xem);
// Review Focus 2 ranh giới ngày giờ Việt Nam; edge: không có giỗ nào.
// TC15 gõ đúng giá trị spec: Tết 06/02/2027, Thanh minh 05/04/2027.
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/features/today/controller/today_controller.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/fakes.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import 'today_harness.dart';

Future<TodayView> _view(
  Clock clock, {
  FamilySnapshot? snapshot,
  bool notificationsAllowed = true,
}) async {
  final c = makeFamilyContainer(
    snapshot: snapshot,
    clock: clock,
    extra: [
      notificationsAllowedProvider.overrideWith(
        (ref) async => notificationsAllowed,
      ),
    ],
  );
  c.listen(todayControllerProvider, (_, _) {});
  await flush();
  return c.read(todayControllerProvider.future);
}

void main() {
  final jan10 = defaultClock();

  test('AC1 Tết 2027: ngày dương, ngày âm, can chi năm Đinh Mùi', () async {
    final v = await _view(FixedClock(DateTime.utc(2027, 2, 6, 3)));

    expect(v.today, const SolarDate(2027, 2, 6));
    expect(v.lunar, const LunarDate(2027, 1, 1));
    expect(v.canChiYear, const CanChi('Đinh', 'Mùi'));
  });

  test(
    'Review Focus 2 ranh giới ngày VN: 05/02 17:30 UTC là 06/02 giờ VN',
    () async {
      final v = await _view(FixedClock(DateTime.utc(2027, 2, 5, 17, 30)));

      expect(v.today, const SolarDate(2027, 2, 6));
      expect(v.lunar, const LunarDate(2027, 1, 1));
    },
  );

  test('AC1 ngày âm luôn khớp toLunar của ngày dương hôm nay', () async {
    final v = await _view(jan10);

    expect(v.today, const SolarDate(2027, 1, 10));
    expect(v.lunar, toLunar(const SolarDate(2027, 1, 10), CalendarTz.utc7));
    expect(v.canChiYear, canChiOfYear(v.lunar.year));
  });

  test(
    'AC1 giỗ sắp tới: tăng dần, tối đa 5, khớp GioScheduler, kèm tiên thường',
    () async {
      final s = sampleFamily();
      final v = await _view(jan10);
      final today = todayOf(jan10);

      final expected =
          coreGio(s, jan10)
              .where(
                (g) =>
                    g.kind == GioKind.gio && g.solarDate.compareTo(today) >= 0,
              )
              .toList()
            ..sort((a, b) => a.solarDate.compareTo(b.solarDate));
      expect(
        v.gio.map((u) => u.gio).toList(),
        expected.take(5).toList(),
        reason: 'gio = kind gio, solarDate >= hôm nay, tăng dần, tối đa 5',
      );
      // Ba người đã khuất có ngày mất sinh lịch đều có lần giỗ kế tiếp trong danh sách.
      expect(v.gio.take(3).map((u) => u.gio).toSet(), {
        nextGio(s, khangId, jan10),
        nextGio(s, maiId, jan10),
        nextGio(s, dinhId, jan10),
      });
      for (final u in v.gio) {
        expect(u.gio.kind, GioKind.gio);
        expect(u.tienThuong, dayBefore(u.gio.solarDate), reason: '${u.gio}');
        expect(u.name, s.personById(u.gio.personId)!.fullName);
      }
    },
  );

  test('AC1 nhà tắt tiên thường → mọi tienThuong null', () async {
    final v = await _view(
      jan10,
      snapshot: withRules(sampleFamily(), tienThuong: false),
    );

    expect(v.gio, isNotEmpty);
    for (final u in v.gio) {
      expect(u.tienThuong, isNull, reason: '${u.gio}');
    }
  });

  test(
    'AC1 TC15 lễ tết sắp tới: Tết 06/02/2027, Thanh minh 05/04/2027',
    () async {
      final v = await _view(
        jan10,
        snapshot: withRules(
          sampleFamily(),
          holidays: ['tet-nguyen-dan', 'thanh-minh'],
        ),
      );

      expect(v.holidays.take(2).map((h) => (h.id, h.solarDate)).toList(), [
        ('tet-nguyen-dan', const SolarDate(2027, 2, 6)),
        ('thanh-minh', const SolarDate(2027, 4, 5)),
      ]);
    },
  );

  test('AC1 lễ tết sắp tới: từ hôm nay, tăng dần, tối đa 5', () async {
    final v = await _view(
      jan10,
      snapshot: withRules(
        sampleFamily(),
        holidays: ['tet-nguyen-dan', 'thanh-minh', 'mung-1', 'ram'],
      ),
    );
    final today = todayOf(jan10);

    expect(v.holidays, hasLength(5));
    for (var i = 0; i < v.holidays.length; i++) {
      expect(v.holidays[i].solarDate.compareTo(today), greaterThanOrEqualTo(0));
      if (i > 0) {
        expect(
          v.holidays[i].solarDate.compareTo(v.holidays[i - 1].solarDate),
          greaterThanOrEqualTo(0),
          reason: 'lễ tết phải tăng dần theo ngày',
        );
      }
    }
    // Rằm tháng Chạp năm âm 2026 là lễ gần nhất sau 10/01/2027.
    expect(v.holidays.first.id, 'ram');
    expect(v.holidays.first.solarDate, solarOf(const LunarDate(2026, 12, 15)));
  });

  test(
    'AC1 Cần xem (sample): ngày cần xác nhận rồi người cần bổ sung',
    () async {
      final v = await _view(jan10);

      expect(v.review.map((r) => r.kind).toList(), [
        ReviewKind.confirmDate,
        ReviewKind.confirmDate,
        ReviewKind.personInfo,
        ReviewKind.personInfo,
      ], reason: 'thứ tự: confirmDate, personInfo, notificationsOff');
      expect(
        v.review
            .where((r) => r.kind == ReviewKind.confirmDate)
            .map((r) => (r.personId, r.name))
            .toSet(),
        {(locId, 'Trần Văn Lộc'), (phucId, 'Trần Văn Phúc')},
      );
      expect(
        v.review
            .where((r) => r.kind == ReviewKind.personInfo)
            .map((r) => (r.personId, r.name))
            .toSet(),
        {(baCoId, 'Chưa rõ tên'), (khoiId, 'Trần Văn Khôi')},
      );
    },
  );

  test('AC1 quyền thông báo bị tắt → mục cuối notificationsOff', () async {
    final v = await _view(jan10, notificationsAllowed: false);

    expect(v.review, hasLength(5));
    expect(v.review.last.kind, ReviewKind.notificationsOff);
    expect(v.review.last.personId, isNull);
    expect(
      v.review.where((r) => r.kind == ReviewKind.notificationsOff),
      hasLength(1),
    );
  });

  test('Edge không có giỗ nào: gio, holidays, review đều rỗng', () async {
    final v = await _view(jan10, snapshot: emptyFamily());

    expect(v.gio, isEmpty);
    expect(v.holidays, isEmpty);
    expect(v.review, isEmpty);
  });

  test('Edge người chưa rõ tên có giỗ → tên "Chưa rõ tên"', () async {
    final base = sampleFamily();
    // Bà cố (isUnknownName) mất ngày đã xác nhận: lịch giỗ phải hiện tên thay thế.
    final s = base.copyWith(
      deathDates: [
        for (final d in base.deathDates)
          d.personId == baCoId
              ? d.copyWith(
                  lunarDate: const LunarDate(1970, 3, 8),
                  status: DateStatus.confirmed,
                )
              : d,
      ],
    );
    final v = await _view(jan10, snapshot: s);

    final baCo = v.gio.where((u) => u.gio.personId == baCoId).toList();
    expect(baCo, isNotEmpty);
    expect(baCo.first.name, 'Chưa rõ tên');
  });

  // QA-3.2-01 (kiểm độc lập): người mất 30 tháng Chạp, nhà chưa chọn quy tắc
  // ngày 30 → gioSchedule trả NeedsFamilyRule, lịch giỗ của người đó trống.
  // AC1: giỗ sắp tới hoặc mục Cần xem phải nhắc tới người này, không được im lặng biến mất.
  test('AC1 giỗ chờ quy tắc ngày 30 không biến mất khỏi Hôm nay', () async {
    final v = await _view(clockDaysBeforeTet(2027, 30), snapshot: tc17Family());

    final ids = {
      for (final u in v.gio) u.gio.personId,
      for (final r in v.review) r.personId,
    };
    expect(ids, contains(tc17PersonIds.first));
  });
}
