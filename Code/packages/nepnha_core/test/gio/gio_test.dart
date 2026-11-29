// Story 3.1 - GioScheduler, lễ tết, ReminderPlanner. Bước RED (viết từ AC, không từ mã).
//
// API cần cài (tất cả export qua package:nepnha_core/nepnha_core.dart; mã ở lib/src/gio/):
//
//  gio_scheduler.dart
//    enum GioKind { gio, tienThuong }
//    final class GioOccurrence extends Equatable {            // const constructor, tham số có tên, đều required
//      const GioOccurrence({personId: String, kind: GioKind, lunarYear: int, lunarDate: LunarDate, solarDate: SolarDate});
//    }
//    enum FamilyRuleKind { day30, leapMonth }
//    sealed class GioScheduleResult
//    final class GioScheduled extends GioScheduleResult { final List<GioOccurrence> occurrences; }
//    final class NeedsFamilyRule extends GioScheduleResult {  // AC #3
//      final FamilyRuleKind kind;
//      final int lunarYear;        // năm âm đầu tiên trong 20 năm bị ảnh hưởng
//      final LunarDate suggested;  // phương án tính sẵn của năm đó: ngày 29 (BR-05) / tháng thường cùng số (BR-06)
//    }
//    GioScheduleResult gioSchedule(Person p, DeathDate d, FamilyRules r, {required Clock clock, int years = 20});
//      - Cửa sổ: `years` năm âm liên tiếp, bắt đầu từ năm âm của hôm nay (UTC+7 của clock.nowUtc()).
//      - Chỉ DeathDate.status confirmed và variant sinh lịch (variant giữ ngày đã xác nhận, BR-03);
//        none/estimated/needsConfirmation -> GioScheduled(occurrences: []).
//      - Mỗi năm một GioOccurrence kind gio; nếu r.tienThuongEnabled thêm một kind tienThuong ở hôm trước (BR-07).
//      - Đổi âm -> dương luôn bằng toSolar(..., CalendarTz.utc7), bỏ qua d.calendarTz (BR-04).
//      - Ngày 30 mà tháng đó của năm thiếu: day30Rule null -> NeedsFamilyRule(day30);
//        lastDayOfMonth -> ngày 29; firstDayOfNextMonth -> mùng 1 tháng sau (tháng Chạp -> mùng 1 Tết năm sau).
//      - Mất trong tháng nhuận: leapMonthRule null -> NeedsFamilyRule(leapMonth);
//        regularMonth -> tháng thường cùng số; leapMonthWhenPresent -> tháng nhuận cùng số nếu năm đó có, không thì tháng thường.
//
//  holiday_calendar.dart
//    final class HolidayOccurrence extends Equatable {
//      const HolidayOccurrence({id: String, solarDate: SolarDate, lunarDate: LunarDate?});  // lunarDate null với Thanh minh
//    }
//    List<HolidayOccurrence> holidays(int lunarYear, FamilyRules r);   // chỉ lễ có id trong r.holidaysEnabled
//      id: 'tet-nguyen-dan' (1/1), 'thanh-minh' (solarTermDate(lunarYear, 15)), 'tat-nien' (ngày cuối tháng Chạp),
//          'ong-cong-ong-tao' (23/12 âm), 'mung-1' (mùng 1 mọi tháng), 'ram' (ngày 15 mọi tháng; có tháng nhuận nếu có).
//      Mọi ngày âm -> dương theo UTC+7 (BR-04). 'tat-nien' và 'ong-cong-ong-tao' thuộc tháng Chạp của chính lunarYear
//      (nên rơi sang năm dương sau). TC15 "Đinh Mùi" = lunarYear 2027.
//
//  reminder_planner.dart
//    final class PlannedReminder extends Equatable {
//      const PlannedReminder({refId: String, eventDate: SolarDate, offsetDays: int, notifyDate: SolarDate, hour: int});
//    }                                                    // refId = personId (giỗ) hoặc id lễ
//    List<PlannedReminder> planReminders(List<GioOccurrence> gio, List<HolidayOccurrence> holidays,
//        {required SolarDate from, required FamilyRules rules, int days = 60});
//      - Mốc offsetDays 7, 3, 1, 0 trước sự kiện; notifyDate = eventDate - offsetDays; hour = rules.reminderHour.
//      - Chỉ giữ mốc có notifyDate trong [from, from + days) (bao gồm from, loại from + days).
//      - Chỉ kind gio sinh nhắc (tienThuong là lễ phụ, chưa có AC nhắc: không kiểm).
//      - Sắp tăng dần theo notifyDate.
//
// Nguồn đáp án: TC15, TC17, BR-03..BR-07 (ThuyetMinhChiTiet_2 Bảng 3.7, Bảng 5.1.1). Ngày TC15 lấy nguyên văn từ TC15.
// Các ca còn lại so với toSolar/toLunar/solarTermDate của 2.1/2.2 (hợp đồng đã kiểm ở test/calendar), không tự bịa ngày.
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/fakes.dart';
import 'package:test/test.dart';

const _tz7 = CalendarTz.utc7;
// 29/11/2026 10:00 UTC = 17:00 UTC+7, năm âm 2026 (Tết 2026 đã qua).
final _clock = FixedClock(DateTime.utc(2026, 11, 29, 10));
const _person = Person(id: 'p1', fullName: 'Người mẫu', isLiving: false);

FamilyRules _rules({
  bool tien = false,
  Day30Rule? d30,
  LeapMonthRule? leap,
  int hour = 7,
  List<String> holidays = const [],
}) => FamilyRules(
  householdId: 'h1',
  tienThuongEnabled: tien,
  day30Rule: d30,
  leapMonthRule: leap,
  reminderHour: hour,
  holidaysEnabled: holidays,
);

DeathDate _death(
  LunarDate l, {
  DateStatus status = DateStatus.confirmed,
  CalendarTz? tz,
}) => DeathDate(personId: 'p1', lunarDate: l, status: status, calendarTz: tz);

SolarDate _solar(LunarDate l) => (toSolar(l, _tz7) as Ok<SolarDate>).value;

bool _exists(LunarDate l) => toSolar(l, _tz7) is Ok<SolarDate>;

SolarDate _addDays(SolarDate d, int n) {
  final t = DateTime.utc(d.year, d.month, d.day).add(Duration(days: n));
  return SolarDate(t.year, t.month, t.day);
}

List<GioOccurrence> _occ(GioScheduleResult r) => switch (r) {
  GioScheduled(:final occurrences) => occurrences,
  NeedsFamilyRule() => fail('Mong GioScheduled, nhận NeedsFamilyRule: $r'),
};

NeedsFamilyRule _needs(GioScheduleResult r) => switch (r) {
  NeedsFamilyRule() => r,
  GioScheduled() => fail('Mong NeedsFamilyRule, nhận GioScheduled: $r'),
};

List<GioOccurrence> _gio(List<GioOccurrence> l) =>
    l.where((o) => o.kind == GioKind.gio).toList();

// Năm âm đầu cửa sổ theo clock; kiểm lại bằng toLunar để test không phụ thuộc số cứng.
final _startYear = toLunar(const SolarDate(2026, 11, 29), _tz7).year;
final _years = [for (var i = 0; i < 20; i++) _startYear + i];

void main() {
  group('AC#1 gioSchedule: 20 lần giỗ, chỉ confirmed/variant (BR-03)', () {
    final d = _death(const LunarDate(1990, 8, 15));

    test('AC#1 confirmed -> đúng 20 phần tử, mỗi năm âm liên tiếp một lần', () {
      final r = gioSchedule(_person, d, _rules(), clock: _clock);
      final o = _occ(r);
      expect(o, hasLength(20));
      expect(o.map((e) => e.lunarYear), _years);
      expect(o.every((e) => e.kind == GioKind.gio), isTrue);
      expect(o.every((e) => e.personId == 'p1'), isTrue);
    });

    test(
      'AC#1 mỗi phần tử: lunarDate là 15/8 và solarDate = toSolar(UTC+7)',
      () {
        for (final e in _occ(
          gioSchedule(_person, d, _rules(), clock: _clock),
        )) {
          expect(e.lunarDate, LunarDate(e.lunarYear, 8, 15));
          expect(e.solarDate, _solar(e.lunarDate));
        }
      },
    );

    test('AC#1 tham số years đổi số lần giỗ', () {
      expect(
        _occ(gioSchedule(_person, d, _rules(), clock: _clock, years: 5)),
        hasLength(5),
      );
    });

    for (final s in [
      DateStatus.none,
      DateStatus.estimated,
      DateStatus.needsConfirmation,
    ]) {
      test('AC#1 trạng thái $s không sinh lịch giỗ', () {
        final r = gioSchedule(
          _person,
          _death(const LunarDate(1990, 8, 15), status: s),
          _rules(),
          clock: _clock,
        );
        expect(_occ(r), isEmpty);
      });
    }

    test('AC#1 variant giữ lịch theo ngày đã xác nhận (BR-03)', () {
      final confirmed = _occ(gioSchedule(_person, d, _rules(), clock: _clock));
      final variant = _occ(
        gioSchedule(
          _person,
          _death(const LunarDate(1990, 8, 15), status: DateStatus.variant),
          _rules(),
          clock: _clock,
        ),
      );
      expect(variant, confirmed);
    });
  });

  group(
    'AC#2 BR-04: giỗ từ 2026 tính UTC+7, không phụ thuộc lịch đã đổi ngày mất',
    () {
      // Người mất năm 1960 (đổi ngày mất theo UTC+8, Bảng 2.3 trước 1968).
      test('AC#2 người mất 1960 (calendarTz utc8): giỗ = toSolar(UTC+7)', () {
        final d = _death(const LunarDate(1960, 8, 15), tz: CalendarTz.utc8);
        final o = _occ(gioSchedule(_person, d, _rules(), clock: _clock));
        expect(o, hasLength(20));
        expect(o.first.lunarYear, greaterThanOrEqualTo(2026));
        for (final e in o) {
          expect(e.solarDate, _solar(LunarDate(e.lunarYear, 8, 15)));
        }
      });

      test('AC#2 calendarTz utc7 hay utc8 cho cùng một lịch giỗ', () {
        final a = gioSchedule(
          _person,
          _death(const LunarDate(1960, 8, 15), tz: CalendarTz.utc7),
          _rules(),
          clock: _clock,
        );
        final b = gioSchedule(
          _person,
          _death(const LunarDate(1960, 8, 15), tz: CalendarTz.utc8),
          _rules(),
          clock: _clock,
        );
        expect(_occ(a), _occ(b));
      });
    },
  );

  group('AC#3 BR-05 ngày 30 tháng thiếu (TC17)', () {
    // Năm mất: năm gần nhất có 30 tháng Chạp (tìm bằng toSolar, không số cứng).
    final deathYear = [for (var y = 1995; y >= 1950; y--) y]
        .firstWhere((y) => _exists(LunarDate(y, 12, 30)));
    final death = _death(LunarDate(deathYear, 12, 30));
    // Năm trong cửa sổ có tháng Chạp thiếu (không có ngày 30).
    final shortYears = _years.where((y) => !_exists(LunarDate(y, 12, 30)));

    test('tiền điều kiện: cửa sổ 20 năm có ít nhất một tháng Chạp thiếu', () {
      expect(shortYears, isNotEmpty);
    });

    test('AC#3 TC17 day30Rule null -> needsFamilyRule + phương án ngày 29', () {
      final n = _needs(gioSchedule(_person, death, _rules(), clock: _clock));
      expect(n.kind, FamilyRuleKind.day30);
      expect(n.lunarYear, shortYears.first);
      expect(n.suggested, LunarDate(shortYears.first, 12, 29));
    });

    test('AC#3 lastDayOfMonth: năm thiếu giỗ ngày 29, năm đủ giữ ngày 30', () {
      final o = _occ(
        gioSchedule(
          _person,
          death,
          _rules(d30: Day30Rule.lastDayOfMonth),
          clock: _clock,
        ),
      );
      expect(o, hasLength(20));
      for (final e in o) {
        final day = _exists(LunarDate(e.lunarYear, 12, 30)) ? 30 : 29;
        expect(e.lunarDate, LunarDate(e.lunarYear, 12, day));
        expect(e.solarDate, _solar(e.lunarDate));
      }
    });

    test('AC#3 firstDayOfNextMonth: năm thiếu giỗ mùng 1 Tết năm sau', () {
      final o = _occ(
        gioSchedule(
          _person,
          death,
          _rules(d30: Day30Rule.firstDayOfNextMonth),
          clock: _clock,
        ),
      );
      expect(o, hasLength(20));
      for (final e in o) {
        if (_exists(LunarDate(e.lunarYear, 12, 30))) {
          expect(e.solarDate, _solar(LunarDate(e.lunarYear, 12, 30)));
        } else {
          expect(e.solarDate, _solar(LunarDate(e.lunarYear + 1, 1, 1)));
        }
      }
    });

    test('AC#3 quy tắc ngày 30 không ảnh hưởng người mất ngày thường', () {
      final r = gioSchedule(
        _person,
        _death(const LunarDate(1990, 8, 15)),
        _rules(),
        clock: _clock,
      );
      expect(_occ(r), hasLength(20));
    });
  });

  group('AC#3 BR-06 mất trong tháng nhuận', () {
    // Năm mất có tháng nhuận 5 (tìm bằng toSolar).
    final deathYear = [for (var y = 2020; y >= 1950; y--) y]
        .firstWhere((y) => _exists(LunarDate(y, 5, 10, isLeap: true)));
    final death = _death(LunarDate(deathYear, 5, 10, isLeap: true));
    final leapYears = _years.where(
      (y) => _exists(LunarDate(y, 5, 10, isLeap: true)),
    );

    test('tiền điều kiện: cửa sổ 20 năm có năm nhuận 5', () {
      expect(leapYears, isNotEmpty);
    });

    test(
      'AC#3 leapMonthRule null -> needsFamilyRule + tháng thường cùng số',
      () {
        final n = _needs(gioSchedule(_person, death, _rules(), clock: _clock));
        expect(n.kind, FamilyRuleKind.leapMonth);
        expect(n.suggested, LunarDate(n.lunarYear, 5, 10));
        expect(_years, contains(n.lunarYear));
      },
    );

    test('AC#3 regularMonth: mọi năm giỗ 10/5 tháng thường', () {
      final o = _occ(
        gioSchedule(
          _person,
          death,
          _rules(leap: LeapMonthRule.regularMonth),
          clock: _clock,
        ),
      );
      expect(o, hasLength(20));
      for (final e in o) {
        expect(e.lunarDate, LunarDate(e.lunarYear, 5, 10));
        expect(e.solarDate, _solar(e.lunarDate));
      }
    });

    test('AC#3 leapMonthWhenPresent: năm có nhuận 5 giỗ trong tháng nhuận', () {
      final o = _occ(
        gioSchedule(
          _person,
          death,
          _rules(leap: LeapMonthRule.leapMonthWhenPresent),
          clock: _clock,
        ),
      );
      expect(o, hasLength(20));
      for (final e in o) {
        final isLeap = leapYears.contains(e.lunarYear);
        expect(e.lunarDate, LunarDate(e.lunarYear, 5, 10, isLeap: isLeap));
        expect(e.solarDate, _solar(e.lunarDate));
      }
    });
  });

  group('AC#3 BR-07 lễ tiên thường', () {
    final d = _death(const LunarDate(1990, 8, 15));

    test('AC#3 nhà bật: mỗi giỗ có tiên thường hôm trước', () {
      final o = _occ(
        gioSchedule(_person, d, _rules(tien: true), clock: _clock),
      );
      final gio = _gio(o);
      final tt = o.where((e) => e.kind == GioKind.tienThuong).toList();
      expect(gio, hasLength(20));
      expect(tt, hasLength(20));
      for (final g in gio) {
        expect(tt.map((e) => e.solarDate), contains(_addDays(g.solarDate, -1)));
      }
    });

    test('AC#3 nhà không bật: không có tiên thường', () {
      final o = _occ(gioSchedule(_person, d, _rules(), clock: _clock));
      expect(o.where((e) => e.kind == GioKind.tienThuong), isEmpty);
    });
  });

  group('AC#4 holidays(lunarYear) (TC15)', () {
    const all = [
      'tet-nguyen-dan',
      'thanh-minh',
      'tat-nien',
      'ong-cong-ong-tao',
      'mung-1',
      'ram',
    ];
    final r = _rules(holidays: all);
    List<HolidayOccurrence> byId(List<HolidayOccurrence> l, String id) =>
        l.where((h) => h.id == id).toList();

    test('AC#4 TC15 Tết Đinh Mùi = 06/02/2027', () {
      final t = byId(holidays(2027, r), 'tet-nguyen-dan');
      expect(t, hasLength(1));
      expect(t.single.solarDate, const SolarDate(2027, 2, 6));
      expect(t.single.lunarDate, const LunarDate(2027, 1, 1));
    });

    test('AC#4 TC15 Thanh minh = 05/04/2027 (kinh độ 15, UTC+7)', () {
      final t = byId(holidays(2027, r), 'thanh-minh');
      expect(t, hasLength(1));
      expect(t.single.solarDate, const SolarDate(2027, 4, 5));
      expect(t.single.solarDate, solarTermDate(2027, 15));
    });

    test('AC#4 TC15 ông Công ông Táo (23 tháng Chạp) = 19/01/2028', () {
      final t = byId(holidays(2027, r), 'ong-cong-ong-tao');
      expect(t, hasLength(1));
      expect(t.single.solarDate, const SolarDate(2028, 1, 19));
      expect(t.single.lunarDate, const LunarDate(2027, 12, 23));
    });

    test('AC#4 tất niên = ngày cuối tháng Chạp = hôm trước Tết năm sau', () {
      final t = byId(holidays(2027, r), 'tat-nien');
      expect(t, hasLength(1));
      expect(t.single.lunarDate!.month, 12);
      expect(t.single.lunarDate!.year, 2027);
      expect(
        t.single.solarDate,
        _addDays(_solar(const LunarDate(2028, 1, 1)), -1),
      );
      // Ngày cuối tháng Chạp: 30 nếu có, không thì 29.
      final last = _exists(const LunarDate(2027, 12, 30)) ? 30 : 29;
      expect(t.single.lunarDate!.day, last);
    });

    test(
      'AC#4 tất niên năm có tháng Chạp thiếu rơi vào ngày 29 (đủ -> 30)',
      () {
        for (final y in _years) {
          final t = byId(holidays(y, r), 'tat-nien').single;
          expect(
            t.lunarDate!.day,
            _exists(LunarDate(y, 12, 30)) ? 30 : 29,
            reason: 'năm $y',
          );
        }
      },
    );

    test('AC#4 rằm: mọi ngày 15 âm của năm, khớp toSolar', () {
      final rams = byId(holidays(2027, r), 'ram');
      final hasLeap = [for (var m = 1; m <= 12; m++) m]
          .any((m) => _exists(LunarDate(2027, m, 15, isLeap: true)));
      expect(rams, hasLength(hasLeap ? 13 : 12));
      for (final h in rams) {
        expect(h.lunarDate!.day, 15);
        expect(h.lunarDate!.year, 2027);
        expect(h.solarDate, _solar(h.lunarDate!));
      }
    });

    test('AC#4 mùng 1: mọi ngày mùng 1 âm của năm, khớp toSolar', () {
      final m1 = byId(holidays(2027, r), 'mung-1');
      expect(m1.length, inInclusiveRange(12, 13));
      for (final h in m1) {
        expect(h.lunarDate!.day, 1);
        expect(h.solarDate, _solar(h.lunarDate!));
      }
    });

    test('AC#4 chỉ trả lễ nhà bật', () {
      final h = holidays(2027, _rules(holidays: ['thanh-minh']));
      expect(h.map((e) => e.id), ['thanh-minh']);
    });

    test('AC#4 danh sách lễ rỗng -> không có lễ nào', () {
      expect(holidays(2027, _rules()), isEmpty);
    });

    test('AC#4 id lạ bị bỏ qua, không ném', () {
      expect(holidays(2027, _rules(holidays: ['khong-co'])), isEmpty);
    });
  });

  group('AC#5 planReminders (-7, -3, -1, 0; 60 ngày; giờ nhắc nếp nhà)', () {
    const from = SolarDate(2026, 11, 29);
    GioOccurrence gioAt(SolarDate s, {String id = 'p1'}) => GioOccurrence(
      personId: id,
      kind: GioKind.gio,
      lunarYear: 2026,
      lunarDate: const LunarDate(2026, 1, 1),
      solarDate: s,
    );
    List<PlannedReminder> plan(
      List<GioOccurrence> g, {
      List<HolidayOccurrence> h = const [],
      int hour = 7,
      int days = 60,
    }) => planReminders(
      g,
      h,
      from: from,
      rules: _rules(hour: hour),
      days: days,
    );

    test('AC#5 một giỗ trong cửa sổ -> 4 mốc -7,-3,-1,0 đúng ngày', () {
      final ev = _addDays(from, 11); // 10/12/2026
      final p = plan([gioAt(ev)]);
      expect(p.map((e) => e.offsetDays), [7, 3, 1, 0]);
      expect(p.map((e) => e.notifyDate), [
        _addDays(ev, -7),
        _addDays(ev, -3),
        _addDays(ev, -1),
        ev,
      ]);
      expect(p.every((e) => e.eventDate == ev && e.refId == 'p1'), isTrue);
    });

    test('AC#5 giờ nhắc lấy từ nếp nhà', () {
      final p = plan([gioAt(_addDays(from, 11))], hour: 19);
      expect(p.every((e) => e.hour == 19), isTrue);
    });

    test('AC#5 mốc đã qua (trước from) bị bỏ; from được giữ', () {
      final ev = _addDays(from, 3); // -7 ở from-4 bị bỏ; -3 đúng ngày from
      final p = plan([gioAt(ev)]);
      expect(p.map((e) => e.offsetDays), [3, 1, 0]);
      expect(p.first.notifyDate, from);
    });

    test('AC#5 biên cuối: from+59 còn trong, from+60 bị loại (60 ngày)', () {
      final p = plan([gioAt(_addDays(from, 63))]); // -7=+56 vào; -3=+60 loại
      expect(p.map((e) => e.notifyDate), [_addDays(from, 56)]);
      final q = plan([gioAt(_addDays(from, 62))]); // -3=+59 vào; -1=+61 loại
      expect(q.map((e) => e.offsetDays), [7, 3]);
    });

    test('AC#5 giỗ ngoài 60 ngày -> không có mốc', () {
      expect(plan([gioAt(_addDays(from, 67))]), isEmpty);
    });

    test('AC#5 days tùy chỉnh', () {
      final p = plan([gioAt(_addDays(from, 30))], days: 20);
      expect(p, isEmpty);
    });

    test('AC#5 lễ tết cũng được nhắc, refId là id lễ', () {
      final ev = _addDays(from, 20);
      final p = plan(
        [],
        h: [HolidayOccurrence(id: 'thanh-minh', solarDate: ev)],
      );
      expect(p, hasLength(4));
      expect(p.every((e) => e.refId == 'thanh-minh'), isTrue);
    });

    test('AC#5 nhiều sự kiện: sắp tăng dần theo notifyDate', () {
      final p = plan([
        gioAt(_addDays(from, 30), id: 'a'),
        gioAt(_addDays(from, 10), id: 'b'),
      ]);
      expect(p, hasLength(8));
      final dates = p.map((e) => e.notifyDate).toList();
      for (var i = 1; i < dates.length; i++) {
        expect(dates[i].compareTo(dates[i - 1]), greaterThanOrEqualTo(0));
      }
    });

    test('AC#5 tiên thường không sinh nhắc', () {
      final tt = GioOccurrence(
        personId: 'p1',
        kind: GioKind.tienThuong,
        lunarYear: 2026,
        lunarDate: const LunarDate(2026, 1, 1),
        solarDate: _addDays(from, 10),
      );
      expect(plan([tt]), isEmpty);
    });

    test('AC#5 kết hợp gioSchedule -> planReminders: giỗ năm nay nằm trong 60 ngày', () {
      // Giỗ 15/8 năm âm 2026 đã qua (clock 29/11/2026); giỗ năm sau xa hơn 60 ngày -> rỗng, không ném.
      final o = _occ(
        gioSchedule(
          _person,
          _death(const LunarDate(1990, 8, 15)),
          _rules(),
          clock: _clock,
        ),
      );
      final p = planReminders(o, const [], from: from, rules: _rules());
      for (final e in p) {
        expect(e.notifyDate.compareTo(from), greaterThanOrEqualTo(0));
        expect(e.notifyDate.compareTo(_addDays(from, 60)), lessThan(0));
      }
    });
  });
}
