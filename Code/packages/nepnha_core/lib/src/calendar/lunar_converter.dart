import 'package:nepnha_core/nepnha_core.dart';

import 'astro.dart';

// Bộ đổi dương <-> âm (ADR-009, thuyết minh 2.2.1). Quy tắc:
//  - tháng âm bắt đầu từ ngày (theo múi giờ) chứa điểm sóc;
//  - tháng 11 là tháng chứa Đông chí (kinh độ Mặt Trời 270 độ);
//  - giữa hai tháng 11 liên tiếp có 13 tháng thì tháng nhuận là tháng đầu tiên sau
//    tháng 11 không chứa trung khí (kinh độ Mặt Trời không đổi cung 30 độ).
// Chỉ hỗ trợ 1900-2100. Kết quả trước 1945 và quy tắc nhóm trước 1976 chưa được đối chiếu độc lập.

const int _minYear = 1900;
const int _maxYear = 2100;

class _Month {
  _Month(this.start, this.year, this.month, this.isLeap);
  final int start; // số ngày Julian của mùng 1
  final int year;
  final int month;
  final bool isLeap;
  int length = 0;
}

final Map<CalendarTz, List<_Month>> _tables = {};

int _newMoonDay(int k, CalendarTz tz) =>
    (newMoonJdUt(k) + 0.5 + tz.offsetHours / 24).floor();

/// Cung 30 độ của Mặt Trời lúc 0 giờ địa phương của ngày [jdn].
int _sector(int jdn, CalendarTz tz) =>
    sunLongitudeDeg(jdn - 0.5 - tz.offsetHours / 24) ~/ 30;

/// Chỉ số sóc của tháng 11 (chứa Đông chí) của năm dương [y].
int _month11Index(int y, CalendarTz tz) {
  final target = julianDayNumber(y, 12, 31);
  var k = newMoonIndexNear(target.toDouble());
  while (_newMoonDay(k, tz) > target) {
    k--;
  }
  while (_newMoonDay(k + 1, tz) <= target) {
    k++;
  }
  // Sóc đã sau Đông chí (cung 9 trở đi) thì tháng chứa Đông chí là tháng trước.
  return _sector(_newMoonDay(k, tz), tz) >= 9 ? k - 1 : k;
}

List<_Month> _table(CalendarTz tz) => _tables[tz] ??= _build(tz);

List<_Month> _build(CalendarTz tz) {
  final out = <_Month>[];
  for (var y = _minYear; y <= _maxYear + 1; y++) {
    final a = _month11Index(y - 1, tz);
    final b = _month11Index(y, tz);
    final n = b - a; // 12 hoặc 13 tháng
    final starts = [for (var i = 0; i <= n; i++) _newMoonDay(a + i, tz)];
    var leap = 0; // chỉ số tháng nhuận trong khoảng, 0 = không có
    if (n == 13) {
      for (var i = 1; i < n; i++) {
        if (_sector(starts[i], tz) == _sector(starts[i + 1], tz)) {
          leap = i;
          break;
        }
      }
    }
    var year = y - 1;
    var number = 11;
    for (var i = 0; i < n; i++) {
      var isLeap = false;
      if (i > 0) {
        if (i == leap) {
          isLeap = true;
        } else {
          number = number % 12 + 1;
          if (number == 1) year = y;
        }
      }
      out.add(_Month(starts[i], year, number, isLeap));
    }
  }
  final nextStart = _newMoonDay(_month11Index(_maxYear + 1, tz), tz);
  for (var i = 0; i < out.length; i++) {
    final end = i + 1 < out.length ? out[i + 1].start : nextStart;
    out[i].length = end - out[i].start;
  }
  return out;
}

// Năm âm 1899 chỉ có tháng 11, 12 (cần cho 1/1/1900); các tháng khác của 1899 trả outOfSupportedRange.
/// Đổi ngày dương 1/1/1900-31/12/2100 sang ngày âm. Ngoài phạm vi: ném [RangeError] (lỗi lập trình).
LunarDate toLunar(SolarDate d, CalendarTz tz) {
  final jdn = julianDayNumber(d.year, d.month, d.day);
  final t = _table(tz);
  if (jdn < t.first.start || jdn >= t.last.start + t.last.length) {
    throw RangeError('Ngày dương $d ngoài phạm vi $_minYear-$_maxYear');
  }
  var lo = 0, hi = t.length - 1;
  while (lo < hi) {
    final mid = (lo + hi + 1) ~/ 2;
    if (t[mid].start <= jdn) {
      lo = mid;
    } else {
      hi = mid - 1;
    }
  }
  final m = t[lo];
  return LunarDate(m.year, m.month, jdn - m.start + 1, isLeap: m.isLeap);
}

Result<SolarDate> toSolar(LunarDate l, CalendarTz tz) {
  if (l.year < _minYear - 1 || l.year > _maxYear) {
    return const Err(
      InvalidLunarDate(InvalidLunarDateReason.outOfSupportedRange),
    );
  }
  if (l.month < 1 || l.month > 12) {
    return const Err(InvalidLunarDate(InvalidLunarDateReason.dayNotInMonth));
  }
  for (final m in _table(tz)) {
    if (m.year == l.year && m.month == l.month && m.isLeap == l.isLeap) {
      if (l.day < 1 || l.day > m.length) {
        return const Err(
          InvalidLunarDate(InvalidLunarDateReason.dayNotInMonth),
        );
      }
      final (y, mo, d) = civilFromJulianDayNumber(m.start + l.day - 1);
      return Ok(SolarDate(y, mo, d));
    }
  }
  return Err(
    InvalidLunarDate(
      l.isLeap
          ? InvalidLunarDateReason.leapMonthNotInYear
          : InvalidLunarDateReason.outOfSupportedRange,
    ),
  );
}
