// Story 2.1 - Bộ đổi dương <-> âm có tham số múi giờ. Bước RED (viết từ AC, không từ mã).
//
// API cần cài (tên và chữ ký theo architecture.md §6.1):
//   package:nepnha_core/src/calendar/lunar_converter.dart
//     LunarDate toLunar(SolarDate d, CalendarTz tz);
//     Result<SolarDate> toSolar(LunarDate l, CalendarTz tz);
//   (SolarDate, LunarDate, CalendarTz, Result, Ok, Err, InvalidLunarDate lấy từ nepnha_core.dart của story 1.2)
//   package:nepnha_core/src/calendar/astro.dart  (Julian day, sóc, kinh độ Mặt Trời; không có test trực tiếp
//     vì chữ ký nội bộ không bị AC khóa, AC #2 được kiểm qua kết quả đổi ngày)
//   lib/src/calendar/README.md  ghi công Hồ Ngọc Đức và Meeus (AC #4)
import 'dart:io';

import 'package:nepnha_core/nepnha_core.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

const _longTimeout = Timeout(Duration(minutes: 10));

final _first = DateTime.utc(1900, 1, 1);
final _last = DateTime.utc(2100, 12, 31);

SolarDate _s(DateTime d) => SolarDate(d.year, d.month, d.day);
DateTime _dt(SolarDate s) => DateTime.utc(s.year, s.month, s.day);

Iterable<SolarDate> _allDays() sync* {
  for (var d = _first; !d.isAfter(_last); d = d.add(const Duration(days: 1))) {
    yield _s(d);
  }
}

CalendarTz _tz(String s) => switch (s) {
  'utc7' => CalendarTz.utc7,
  'utc8' => CalendarTz.utc8,
  _ => throw ArgumentError('tz lạ trong fixture: $s'),
};

SolarDate _parseSolar(String iso) {
  final p = iso.split('-').map(int.parse).toList();
  return SolarDate(p[0], p[1], p[2]);
}

void _expectInvalid(Result<SolarDate> r, [InvalidLunarDateReason? reason]) {
  expect(r, isA<Err<SolarDate>>());
  final f = (r as Err<SolarDate>).failure;
  expect(f, isA<InvalidLunarDate>());
  if (reason != null) expect((f as InvalidLunarDate).reason, reason);
}

/// Mọi ngày dương trong [from, to) -> ngày âm, theo múi giờ.
List<LunarDate> _lunarRange(SolarDate from, SolarDate to, CalendarTz tz) {
  final out = <LunarDate>[];
  for (
    var d = _dt(from);
    d.isBefore(_dt(to));
    d = d.add(const Duration(days: 1))
  ) {
    out.add(toLunar(_s(d), tz));
  }
  return out;
}

void main() {
  final fixture = loadYaml(
    File('test/calendar/fixtures/reference_dates.yaml').readAsStringSync(),
  ) as YamlMap;
  final refs = (fixture['reference_dates'] as YamlList).cast<YamlMap>();

  group('AC#5 TC-ref Ngày tham chiếu có nguồn', () {
    test('AC#5 fixture có >= 10 ca và mỗi ca có cột nguồn', () {
      expect(refs.length, greaterThanOrEqualTo(10));
      for (final r in refs) {
        expect(
          (r['source'] as String).trim(),
          isNotEmpty,
          reason: '${r['id']}',
        );
        expect(r['id'], isA<String>());
      }
      expect(
        refs.map((r) => r['id']).toSet().length,
        refs.length,
        reason: 'id trùng',
      );
    });

    for (final r in refs) {
      final id = r['id'] as String;
      final tz = _tz(r['tz'] as String);
      final solar = _parseSolar(r['solar'] as String);
      final l = r['lunar'] as YamlMap;
      final lunar = LunarDate(
        l['year'] as int,
        l['month'] as int,
        l['day'] as int,
        isLeap: l['leap'] as bool,
      );
      test('AC#5 AC#2 $id: toLunar($solar, ${tz.name}) = $lunar', () {
        expect(toLunar(solar, tz), lunar);
      });
      test('AC#5 AC#1 $id: toSolar($lunar, ${tz.name}) = $solar', () {
        expect(toSolar(lunar, tz), Ok(solar));
      });
    }
  });

  group('AC#3 Tết 2007 khác nhau giữa UTC+7 và UTC+8', () {
    test(
      'AC#3 mùng 1 Tết Đinh Hợi: UTC+7 = 17/02/2007, UTC+8 = 18/02/2007',
      () {
        const tet = LunarDate(2007, 1, 1);
        final s7 = toSolar(tet, CalendarTz.utc7);
        final s8 = toSolar(tet, CalendarTz.utc8);
        expect(s7, const Ok(SolarDate(2007, 2, 17)));
        expect(s8, const Ok(SolarDate(2007, 2, 18)));
        expect(s7, isNot(equals(s8)));
      },
    );

    test('AC#3 ngày 17/02/2007 cho hai ngày âm khác nhau theo múi giờ', () {
      const d = SolarDate(2007, 2, 17);
      final a = toLunar(d, CalendarTz.utc7);
      final b = toLunar(d, CalendarTz.utc8);
      expect(a, const LunarDate(2007, 1, 1));
      expect(b, const LunarDate(2006, 12, 30));
      expect(a, isNot(equals(b)));
    });

    test('AC#3 Tết 1985 cũng khác nhau theo múi giờ (21/01 và 20/02/1985)', () {
      const tet = LunarDate(1985, 1, 1);
      expect(toSolar(tet, CalendarTz.utc7), const Ok(SolarDate(1985, 1, 21)));
      expect(toSolar(tet, CalendarTz.utc8), const Ok(SolarDate(1985, 2, 20)));
    });
  });

  group('AC#1 Phạm vi 1900-2100 và khứ hồi', () {
    test('AC#1 biên 01/01/1900 và 31/12/2100 đổi được, không ném lỗi', () {
      final a = toLunar(const SolarDate(1900, 1, 1), CalendarTz.utc7);
      // Tết 1900 rơi cuối tháng 1 dương lịch nên 01/01/1900 còn thuộc tháng Một/Chạp năm 1899 âm.
      expect(a.year, 1899);
      expect(a.month, anyOf(11, 12));
      final b = toLunar(const SolarDate(2100, 12, 31), CalendarTz.utc7);
      expect(b.year, 2100);
      expect(b.month, anyOf(11, 12));
      for (final tz in CalendarTz.values) {
        expect(() => toLunar(const SolarDate(1900, 1, 1), tz), returnsNormally);
        expect(
          () => toLunar(const SolarDate(2100, 12, 31), tz),
          returnsNormally,
        );
      }
    });

    for (final tz in CalendarTz.values) {
      test(
        'AC#1 khứ hồi toSolar(toLunar(d)) == d cho mọi ngày 1900-2100, ${tz.name}',
        () {
          var n = 0;
          for (final d in _allDays()) {
            final l = toLunar(d, tz);
            final back = toSolar(l, tz);
            if (back != Ok(d)) {
              fail('Khứ hồi lệch: $d -> $l -> $back (${tz.name})');
            }
            n++;
          }
          expect(n, 73414); // 201 năm, 49 năm nhuận dương lịch tính từ 1904..2096 (1900 không nhuận)
        },
        timeout: _longTimeout,
      );

      test(
        'AC#1 ngày liên tiếp cho ngày âm liên tiếp, tháng dài 29 hoặc 30 ngày, ${tz.name}',
        () {
          LunarDate? prev;
          var run = 0; // số ngày trong tháng âm hiện tại
          for (final d in _allDays()) {
            final cur = toLunar(d, tz);
            expect(cur.day, inInclusiveRange(1, 30), reason: '$d -> $cur');
            expect(cur.month, inInclusiveRange(1, 12), reason: '$d -> $cur');
            if (prev != null) {
              if (cur.day == prev.day + 1) {
                expect(
                  [cur.year, cur.month, cur.isLeap],
                  [prev.year, prev.month, prev.isLeap],
                  reason: '$d: cùng tháng phải giữ năm/tháng/nhuận',
                );
                run++;
              } else {
                expect(
                  cur.day,
                  1,
                  reason: '$d: ngày nhảy phải về mùng 1 ($prev -> $cur)',
                );
                expect(
                  prev.day,
                  anyOf(29, 30),
                  reason: '$d: tháng $prev dài $run+1 ngày',
                );
                final wrap = prev.month == 12;
                final nextMonth = wrap ? 1 : prev.month + 1;
                final nextYear = wrap ? prev.year + 1 : prev.year;
                final okNormal =
                    !cur.isLeap &&
                    cur.month == nextMonth &&
                    cur.year == nextYear;
                final okLeap =
                    !prev.isLeap &&
                    cur.isLeap &&
                    cur.month == prev.month &&
                    cur.year == prev.year;
                expect(
                  okNormal || okLeap,
                  isTrue,
                  reason: '$d: $prev -> $cur không phải tháng kế tiếp hợp lệ',
                );
                run = 0;
              }
            }
            prev = cur;
          }
        },
        timeout: _longTimeout,
      );
    }

    test('AC#1 toSolar: tháng nhuận không có thật -> Err(InvalidLunarDate.leapMonthNotInYear)', () {
      // TC09 thuyết minh: mùng 1 tháng Giêng nhuận năm 2021 (2021 không có tháng nhuận).
      _expectInvalid(
        toSolar(const LunarDate(2021, 1, 1, isLeap: true), CalendarTz.utc7),
        InvalidLunarDateReason.leapMonthNotInYear,
      );
      // 2020 chỉ nhuận tháng 4 (UTC+7): nhuận tháng 2 và nhuận tháng 5 đều không có thật.
      _expectInvalid(
        toSolar(const LunarDate(2020, 2, 1, isLeap: true), CalendarTz.utc7),
        InvalidLunarDateReason.leapMonthNotInYear,
      );
      _expectInvalid(
        toSolar(const LunarDate(2020, 5, 1, isLeap: true), CalendarTz.utc7),
        InvalidLunarDateReason.leapMonthNotInYear,
      );
      // 2023 chỉ nhuận tháng 2: nhuận tháng 4 không có thật.
      _expectInvalid(
        toSolar(const LunarDate(2023, 4, 1, isLeap: true), CalendarTz.utc7),
        InvalidLunarDateReason.leapMonthNotInYear,
      );
    });

    test('AC#1 toSolar: tháng nhuận có thật vẫn đổi được (2020 nhuận 4, 2023 nhuận 2)', () {
      expect(
        toSolar(const LunarDate(2020, 4, 1, isLeap: true), CalendarTz.utc7),
        isA<Ok<SolarDate>>(),
      );
      expect(
        toSolar(const LunarDate(2023, 2, 1, isLeap: true), CalendarTz.utc7),
        isA<Ok<SolarDate>>(),
      );
    });

    test('AC#1 toSolar: ngày 30 của tháng thiếu -> Err(dayNotInMonth); tháng đủ vẫn Ok', () {
      for (final tz in CalendarTz.values) {
        final short =
            <
              LunarDate
            >{}; // tháng có ngày cuối = 29 (đại diện bằng ngày 30 của nó)
        final full = <LunarDate>{};
        LunarDate? prev;
        for (final d in _allDays()) {
          final cur = toLunar(d, tz);
          if (prev != null && cur.day == 1) {
            if (prev.day == 29) short.add(prev.copyWith(day: 30));
            if (prev.day == 30) full.add(prev);
          }
          prev = cur;
        }
        expect(short, isNotEmpty);
        expect(full, isNotEmpty);
        for (final l in short) {
          _expectInvalid(toSolar(l, tz), InvalidLunarDateReason.dayNotInMonth);
        }
        for (final l in full) {
          expect(toSolar(l, tz), isA<Ok<SolarDate>>(), reason: '$l ${tz.name}');
        }
      }
    }, timeout: _longTimeout);

    test('AC#1 toSolar: ngày 0, 31, tháng 0 và 13 đều bị từ chối bằng Err, không ném', () {
      for (final l in const [
        LunarDate(2020, 5, 0),
        LunarDate(2020, 5, 31),
        LunarDate(2020, 0, 1),
        LunarDate(2020, 13, 1),
        LunarDate(2020, 13, 1, isLeap: true),
      ]) {
        late Result<SolarDate> r;
        expect(
          () => r = toSolar(l, CalendarTz.utc7),
          returnsNormally,
          reason: '$l',
        );
        _expectInvalid(r);
      }
    });

    test(
      'AC#1 toSolar: năm âm ngoài phạm vi hỗ trợ -> Err(outOfSupportedRange)',
      () {
        for (final y in [1500, 1850, 2200, 3000]) {
          _expectInvalid(
            toSolar(LunarDate(y, 1, 1), CalendarTz.utc7),
            InvalidLunarDateReason.outOfSupportedRange,
          );
        }
      },
    );
  });

  group('AC#2 Quy tắc sóc, Đông chí, tháng nhuận (Meeus)', () {
    test('AC#2 tháng 11 là tháng chứa Đông chí: 21 hoặc 22/12 mỗi năm rơi vào tháng 11 thường của năm âm đó', () {
      // Đông chí rơi ngày 21 hoặc 22/12 dương lịch (giờ địa phương, 1900-2100).
      // Mọi tháng "chứa Đông chí" phải được đánh số 11 và không phải tháng nhuận.
      for (final tz in CalendarTz.values) {
        for (var y = 1900; y <= 2100; y++) {
          final a = toLunar(SolarDate(y, 12, 21), tz);
          final b = toLunar(SolarDate(y, 12, 22), tz);
          final hit = [
            a,
            b,
          ].where((l) => l.month == 11 && !l.isLeap && l.year == y);
          expect(
            hit,
            isNotEmpty,
            reason: '$y ${tz.name}: 21/12 -> $a, 22/12 -> $b',
          );
        }
      }
    });

    test('AC#2 mỗi năm âm 1900-2100 có 12 hoặc 13 tháng, tối đa một tháng nhuận, nhuận không đứng sau tháng 12 thường', () {
      for (final tz in CalendarTz.values) {
        // Gom (năm, tháng, nhuận) theo thứ tự xuất hiện.
        final byYear = <int, List<(int, bool)>>{};
        (int, int, bool)? last;
        for (final d in _allDays()) {
          final l = toLunar(d, tz);
          final key = (l.year, l.month, l.isLeap);
          if (last != key) {
            byYear.putIfAbsent(l.year, () => []).add((l.month, l.isLeap));
            last = key;
          }
        }
        var leapYears = 0;
        for (final e in byYear.entries) {
          if (e.key == 1899 || e.key == 2100)
            continue; // năm đầu/cuối bị cắt biên
          final months = e.value;
          final leaps = months.where((m) => m.$2).toList();
          expect(
            months.length,
            leaps.isEmpty ? 12 : 13,
            reason: '${e.key} ${tz.name}',
          );
          expect(
            leaps.length,
            lessThanOrEqualTo(1),
            reason: '${e.key} ${tz.name}',
          );
          if (leaps.isNotEmpty) {
            leapYears++;
            // Tháng nhuận đứng ngay sau tháng thường cùng số.
            final i = months.indexOf(leaps.single);
            expect(months[i - 1], (
              leaps.single.$1,
              false,
            ), reason: '${e.key} ${tz.name}');
          }
        }
        // Chu kỳ Meton: 7 năm nhuận trong 19 năm, ~74 năm nhuận trong 199 năm.
        expect(leapYears, inInclusiveRange(70, 78), reason: tz.name);
      }
    }, timeout: _longTimeout);

    test('AC#2 năm 2020 (UTC+7): 13 tháng, nhuận tháng 4; thứ tự 1..4, 4 nhuận, 5..12', () {
      final months = _monthSeq(2020, CalendarTz.utc7);
      expect(months, [
        for (var m = 1; m <= 4; m++) (m, false),
        (4, true),
        for (var m = 5; m <= 12; m++) (m, false),
      ]);
    });

    test('AC#2 năm 2023 (UTC+7): 13 tháng, nhuận tháng 2; thứ tự 1, 2, 2 nhuận, 3..12', () {
      final months = _monthSeq(2023, CalendarTz.utc7);
      expect(months, [
        (1, false),
        (2, false),
        (2, true),
        for (var m = 3; m <= 12; m++) (m, false),
      ]);
    });

    test('AC#2 năm 2021, 2024, 2025 (UTC+7) không có tháng nhuận hoặc theo đúng Tết đã biết', () {
      // 2021 không nhuận (TC09 thuyết minh). 2024: Tết 10/02/2024 -> Tết 2025 = 29/01/2025 cách 354 ngày = 12 tháng.
      expect(_monthSeq(2021, CalendarTz.utc7).where((m) => m.$2), isEmpty);
      expect(_monthSeq(2024, CalendarTz.utc7).where((m) => m.$2), isEmpty);
      final d = _dt(const SolarDate(2025, 1, 29))
          .difference(_dt(const SolarDate(2024, 2, 10)))
          .inDays;
      expect(d, 354);
    });

    test('AC#2 tháng nhuận 2020 nằm giữa tháng 4 thường và tháng 5, ngày nhuận đổi khứ hồi được', () {
      final l = const LunarDate(2020, 4, 15, isLeap: true);
      final s = (toSolar(l, CalendarTz.utc7) as Ok<SolarDate>).value;
      expect(toLunar(s, CalendarTz.utc7), l);
      final apr = (toSolar(
        const LunarDate(2020, 4, 15),
        CalendarTz.utc7,
      ) as Ok<SolarDate>).value;
      final may = (toSolar(
        const LunarDate(2020, 5, 15),
        CalendarTz.utc7,
      ) as Ok<SolarDate>).value;
      expect(s.compareTo(apr), greaterThan(0));
      expect(s.compareTo(may), lessThan(0));
    });

    test('AC#2 UTC+7 và UTC+8 khác nhau ở một số ngày nhưng không phải mọi ngày (điểm sóc sát nửa đêm)', () {
      var diff = 0;
      var total = 0;
      for (final d in _allDays()) {
        total++;
        if (toLunar(d, CalendarTz.utc7) != toLunar(d, CalendarTz.utc8)) diff++;
      }
      expect(diff, greaterThan(0));
      expect(diff, lessThan(total ~/ 5));
    }, timeout: _longTimeout);

    test('AC#2 Tết 2020/2023/2024/2025 theo UTC+7: ngày liền trước là 29 hoặc 30 tháng Chạp năm trước', () {
      for (final (s, y) in const [
        (SolarDate(2020, 1, 24), 2019),
        (SolarDate(2023, 1, 21), 2022),
        (SolarDate(2024, 2, 9), 2023),
        (SolarDate(2025, 1, 28), 2024),
      ]) {
        final l = toLunar(s, CalendarTz.utc7);
        expect(l.year, y, reason: '$s');
        expect(l.month, 12, reason: '$s');
        expect(l.isLeap, isFalse);
        expect(l.day, anyOf(29, 30), reason: '$s');
      }
    });
  });

  group('AC#4 Ghi công và ràng buộc lõi Dart thuần', () {
    test('AC#4 README.md của calendar ghi công Hồ Ngọc Đức và Meeus', () {
      final f = File('lib/src/calendar/README.md');
      expect(
        f.existsSync(),
        isTrue,
        reason: 'thiếu lib/src/calendar/README.md',
      );
      final text = f.readAsStringSync();
      expect(text, contains('Hồ Ngọc Đức'));
      expect(text, contains('Meeus'));
    });

    test('AC#4 ADR-002: astro.dart và lunar_converter.dart không import Flutter, dart:io, Firebase, drift', () {
      for (final name in ['astro.dart', 'lunar_converter.dart']) {
        final f = File('lib/src/calendar/$name');
        expect(f.existsSync(), isTrue, reason: 'thiếu $name');
        final imports = f
            .readAsLinesSync()
            .where((l) => RegExp(r'''^\s*(import|export)\s''').hasMatch(l))
            .join('\n');
        for (final bad in [
          'dart:io',
          'package:flutter',
          'firebase',
          'drift',
          'dart:ui',
        ]) {
          expect(imports, isNot(contains(bad)), reason: '$name import $bad');
        }
      }
    });
  });
}

/// Dãy (tháng, nhuận) theo thứ tự xuất hiện của một năm âm, quét từ 01/01 đến 31/12 dương lịch
/// của năm [y] và năm kế, giữ các ngày thuộc năm âm [y].
List<(int, bool)> _monthSeq(int y, CalendarTz tz) {
  final out = <(int, bool)>[];
  for (final l in _lunarRange(SolarDate(y, 1, 1), SolarDate(y + 2, 1, 1), tz)) {
    if (l.year != y) continue;
    final k = (l.month, l.isLeap);
    if (out.isEmpty || out.last != k) out.add(k);
  }
  return out;
}
