// Story 2.4 - Bài quét 1900-2100 (AC #1, #2, #5). Bước RED, viết từ AC.
//
// Không cần mã sản phẩm mới: dùng toLunar/toSolar của story 2.1 (package:nepnha_core/nepnha_core.dart).
// Quét chỉ kiểm tính NHẤT QUÁN; độ đúng nằm ở answer_key_test.dart (ThuyetMinhChiTiet_2 §5.1.1).
@Timeout(Duration(minutes: 5))
library;

import 'package:nepnha_core/nepnha_core.dart';
import 'package:test/test.dart';

const _expectedDays =
    73414; // 1/1/1900..31/12/2100 gồm 201 năm, 49 năm nhuận dương lịch
const _expectedTurns = 146828; // 73.414 ngày x 2 múi giờ (NFR-001)

final _first = DateTime.utc(1900, 1, 1);
final _last = DateTime.utc(2100, 12, 31);

class _Result {
  _Result(this.days);
  final int days;
  final problems = <String>[];
}

_Result _sweep(CalendarTz tz) {
  final r = _Result(0);
  var days = 0;
  final seen = <(int, int, bool)>{};
  for (var t = _first; !t.isAfter(_last); t = t.add(const Duration(days: 1))) {
    final d = SolarDate(t.year, t.month, t.day);
    final l = toLunar(d, tz);
    days++;
    // AC#1: về đúng ngày ban đầu.
    if (toSolar(l, tz) != Ok(d)) r.problems.add('khứ hồi lệch: $d -> $l');
    // AC#2: không có ngày 0 / ngày 31 / tháng ngoài 1..12.
    if (l.day < 1 || l.day > 30)
      r.problems.add('ngày âm ngoài 1..30: $d -> $l');
    if (l.month < 1 || l.month > 12)
      r.problems.add('tháng âm ngoài 1..12: $d -> $l');
    seen.add((l.year, l.month, l.isLeap));
    if (r.problems.length > 20) break;
  }
  // AC#2: tháng nhuận phải có thật = có tháng thường cùng số trong cùng năm âm, và mỗi năm tối đa một tháng nhuận.
  final leapPerYear = <int, int>{};
  for (final (y, m, leap) in seen.where((e) => e.$3)) {
    leapPerYear[y] = (leapPerYear[y] ?? 0) + 1;
    if (!seen.contains((y, m, false))) {
      r.problems.add('tháng nhuận $m năm $y không có tháng thường cùng số');
    }
    if (toSolar(LunarDate(y, m, 1, isLeap: leap), tz) is! Ok) {
      r.problems.add('tháng nhuận $m năm $y không đổi ngược được');
    }
  }
  leapPerYear.forEach((y, n) {
    if (n > 1) r.problems.add('năm $y có $n tháng nhuận');
  });
  return _Result(days)..problems.addAll(r.problems);
}

void main() {
  final results = <CalendarTz, _Result>{};
  final watch = Stopwatch();

  group('AC#1 AC#2 quét 1900-2100', () {
    for (final tz in CalendarTz.values) {
      test('AC#1 AC#2 quét ${tz.name}: ${_expectedDays} ngày, 0 lỗi', () {
        watch.start();
        final r = results[tz] = _sweep(tz);
        watch.stop();
        expect(r.days, _expectedDays);
        expect(r.problems, isEmpty);
      });
    }

    test('AC#1 tổng $_expectedTurns lượt (73.414 ngày x 2 múi giờ), 0 lỗi', () {
      // Chạy lại nếu test riêng lẻ bị lọc bằng --name.
      for (final tz in CalendarTz.values) {
        results.putIfAbsent(tz, () => _sweep(tz));
      }
      final turns = results.values.fold<int>(0, (s, r) => s + r.days);
      expect(turns, _expectedTurns);
      expect(results.values.expand((r) => r.problems), isEmpty);
    });

    test('AC#5 thời gian quét ghi vào log CI (hơn 60 giây thì tách job)', () {
      // ignore: avoid_print
      print(
        'SWEEP_SECONDS=${(watch.elapsedMilliseconds / 1000).toStringAsFixed(1)}',
      );
      expect(watch.elapsed, lessThan(const Duration(minutes: 5)));
    });
  });

  group('AC#1 ca biên 1900 và 2100', () {
    for (final tz in CalendarTz.values) {
      test('AC#1 1/1/1900 và 31/12/2100 khứ hồi, ${tz.name}', () {
        for (final d in const [
          SolarDate(1900, 1, 1),
          SolarDate(2100, 12, 31),
        ]) {
          final l = toLunar(d, tz);
          expect(toSolar(l, tz), Ok(d), reason: '$d -> $l');
          expect(l.day, inInclusiveRange(1, 30));
        }
      });
    }
  });
}
