// Story 2.3 - Chọn lịch theo thời kỳ, vùng cho ngày mất. Bước RED (viết từ AC, không từ mã).
//
// API cần cài (AC #1, #2, Dev Notes; nguồn quy tắc: ThuyetMinhChiTiet_2 §2.2.2 Bảng 2.3):
//   package:nepnha_core/src/calendar/era_rules.dart
//     final class EraRuling { final List<CalendarTz> tzs; final bool verified; }
//       - tzs có 1 phần tử = lịch dùng để đổi; 2 phần tử = phải hỏi gia đình, thứ tự [utc7, utc8].
//       - verified = true chỉ khi ngày từ 1/1/1976 (AC #5); mọi ngày trước 1976 là false.
//     abstract final class EraRules {
//       static EraRuling rulingFor(SolarDate date, Region? region);   // region null = chưa rõ miền
//     }
//   package:nepnha_core/src/calendar/lunar_calendar_service.dart  (dùng toLunar/toSolar của 2.1)
//     final class ConversionOutcome {
//       final List<ConversionOption> options;  // ConversionOption(tz, lunarDate) của 1.2; tz là nhãn lịch
//       final bool needsFamilyChoice;          // true khi >= 2 phương án có ngày âm khác nhau
//       final bool verified;                   // AC #5
//       final bool estimated;                  // true khi chỉ biết năm (options rỗng)
//     }
//     Result<ConversionOutcome> convertDeathDate({
//       SolarDate? solar, LunarDate? lunar, int? year, Region? region,
//     });   // đúng một trong solar / lunar / year khác null
//   Lỗi: Err(InvalidLunarDate(reason)) cho đầu vào âm không hợp lệ (ADR-006).
//
// Nguồn đáp án: Bảng 2.3 và Bảng 5.3 (ThuyetMinhChiTiet_2) và TC08/TC09 (Bảng 5.1.1). Bảng 5.3 ghi
// "trước khi dùng làm đáp án độ đúng cần đối chiếu lịch tham chiếu"; test dưới đây chỉ kiểm quy tắc chọn
// lịch (so với toLunar của 2.1), còn ngày âm cụ thể chỉ dùng cho TC08 theo AC #3 và ca 5/5/1975 của Bảng 5.3.
import 'package:nepnha_core/nepnha_core.dart';
import 'package:test/test.dart';

const _n = Region.north;
const _s = Region.south;
const _u7 = CalendarTz.utc7;
const _u8 = CalendarTz.utc8;

List<CalendarTz> _tzs(SolarDate d, Region? r) => EraRules.rulingFor(d, r).tzs;

ConversionOutcome _ok(Result<ConversionOutcome> r) =>
    (r as Ok<ConversionOutcome>).value;

Map<CalendarTz, LunarDate> _byTz(ConversionOutcome o) => {
  for (final e in o.options) e.tz: e.lunarDate,
};

void main() {
  group('AC#1 EraRules - Bảng 2.3, từng dòng và biên', () {
    test(
      'AC#1 trước 1/1/1968, mọi vùng -> UTC+8 (31/12/1967, 2/3/1965, 1900)',
      () {
        for (final r in [null, _n, _s]) {
          expect(_tzs(const SolarDate(1967, 12, 31), r), [_u8]);
          expect(_tzs(const SolarDate(1965, 3, 2), r), [_u8]);
          expect(_tzs(const SolarDate(1900, 1, 1), r), [_u8]);
        }
      },
    );

    test('AC#1 1/1/1968 - 29/4/1975 miền Bắc -> UTC+7', () {
      expect(_tzs(const SolarDate(1968, 1, 1), _n), [_u7]);
      expect(_tzs(const SolarDate(1968, 1, 29), _n), [_u7]);
      expect(_tzs(const SolarDate(1975, 4, 29), _n), [_u7]);
    });

    test('AC#1 1/1/1968 - 29/4/1975 miền Nam -> UTC+8', () {
      expect(_tzs(const SolarDate(1968, 1, 1), _s), [_u8]);
      expect(_tzs(const SolarDate(1968, 1, 29), _s), [_u8]);
      expect(_tzs(const SolarDate(1975, 4, 29), _s), [_u8]);
    });

    test('AC#1 30/4 - 31/12/1975 miền Nam -> hỏi (UTC+7 và UTC+8)', () {
      for (final d in [
        const SolarDate(1975, 4, 30),
        const SolarDate(1975, 5, 5),
        const SolarDate(1975, 12, 31),
      ]) {
        expect(_tzs(d, _s), [_u7, _u8], reason: '$d');
      }
    });

    test(
      'AC#1 1/1/1968 - 31/12/1975 chưa rõ miền (null) -> hỏi, kể cả hai biên',
      () {
        for (final d in [
          const SolarDate(1968, 1, 1),
          const SolarDate(1968, 1, 29),
          const SolarDate(1975, 4, 29),
          const SolarDate(1975, 4, 30),
          const SolarDate(1975, 12, 31),
        ]) {
          expect(_tzs(d, null), [_u7, _u8], reason: '$d');
        }
      },
    );

    test('AC#1 từ 1/1/1976, mọi vùng kể cả null -> UTC+7', () {
      for (final r in [null, _n, _s]) {
        expect(_tzs(const SolarDate(1976, 1, 1), r), [_u7]);
        expect(_tzs(const SolarDate(2007, 2, 17), r), [_u7]);
        expect(_tzs(const SolarDate(2100, 12, 31), r), [_u7]);
      }
    });
  });

  group('AC#2 convertDeathDate', () {
    test(
      'AC#2 một lịch -> một phương án, không cần hỏi, đúng toLunar của 2.1',
      () {
        const d = SolarDate(2007, 2, 17);
        final o = _ok(convertDeathDate(solar: d, region: _s));
        expect(o.needsFamilyChoice, isFalse);
        expect(o.options, [ConversionOption(_u7, toLunar(d, _u7))]);
      },
    );

    test('AC#2 trước 1968 -> một phương án UTC+8 (2/3/1965)', () {
      const d = SolarDate(1965, 3, 2);
      final o = _ok(convertDeathDate(solar: d));
      expect(o.options, [ConversionOption(_u8, toLunar(d, _u8))]);
      expect(o.needsFamilyChoice, isFalse);
    });

    test('AC#2 hai lịch khác ngày -> hai phương án (nhãn UTC+7, UTC+8) và needsFamilyChoice', () {
      const d = SolarDate(1975, 5, 5); // Bảng 5.3: 25 hoặc 24 tháng 3 Ất Mão
      final o = _ok(convertDeathDate(solar: d, region: _s));
      expect(o.needsFamilyChoice, isTrue);
      expect(_byTz(o), {_u7: toLunar(d, _u7), _u8: toLunar(d, _u8)});
      expect(toLunar(d, _u7), isNot(toLunar(d, _u8)));
    });

    test(
      'AC#2 Bảng 5.3 5/5/1975 miền Nam: 25 và 24 tháng 3 năm 1975 (Ất Mão)',
      () {
        final o = _ok(
          convertDeathDate(solar: const SolarDate(1975, 5, 5), region: _s),
        );
        expect(_byTz(o), {
          _u7: const LunarDate(1975, 3, 25),
          _u8: const LunarDate(1975, 3, 24),
        });
      },
    );

    test('AC#2 hai lịch trùng ngày -> chỉ một phương án, không hỏi (quét 1968-1975 chưa rõ miền)', () {
      var same = 0, differ = 0;
      for (
        var d = DateTime.utc(1968, 1, 1);
        d.isBefore(DateTime.utc(1976, 1, 1));
        d = d.add(const Duration(days: 1))
      ) {
        final s = SolarDate(d.year, d.month, d.day);
        final o = _ok(convertDeathDate(solar: s));
        if (toLunar(s, _u7) == toLunar(s, _u8)) {
          same++;
          expect(o.options.length, 1, reason: '$s');
          expect(o.needsFamilyChoice, isFalse, reason: '$s');
        } else {
          differ++;
          expect(o.options.length, 2, reason: '$s');
          expect(o.needsFamilyChoice, isTrue, reason: '$s');
        }
      }
      expect(same, greaterThan(0));
      expect(differ, greaterThan(0));
    });
  });

  group('AC#3 TC08', () {
    test('AC#3 TC08 29/1/1968 chưa rõ miền -> mùng 1 Giêng Mậu Thân (UTC+7) và 30 Chạp Đinh Mùi (UTC+8)', () {
      final o = _ok(convertDeathDate(solar: const SolarDate(1968, 1, 29)));
      expect(o.needsFamilyChoice, isTrue);
      expect(_byTz(o), {
        _u7: const LunarDate(1968, 1, 1),
        _u8: const LunarDate(1967, 12, 30),
      });
    });

    test('AC#3 Bảng 5.3 29/1/1968 có miền: Bắc -> mùng 1 Giêng 1968; Nam -> 30 Chạp 1967', () {
      const d = SolarDate(1968, 1, 29);
      final n = _ok(convertDeathDate(solar: d, region: _n));
      final s = _ok(convertDeathDate(solar: d, region: _s));
      expect(n.options, [const ConversionOption(_u7, LunarDate(1968, 1, 1))]);
      expect(s.options, [const ConversionOption(_u8, LunarDate(1967, 12, 30))]);
      expect(n.needsFamilyChoice || s.needsFamilyChoice, isFalse);
    });
  });

  group('AC#4 đầu vào âm lịch', () {
    test('AC#4 TC09 mùng 1 tháng Giêng nhuận 2021 -> Err InvalidLunarDate có lý do', () {
      final r = convertDeathDate(
        lunar: const LunarDate(2021, 1, 1, isLeap: true),
      );
      expect(r, isA<Err<ConversionOutcome>>());
      final f = (r as Err<ConversionOutcome>).failure;
      expect(f, isA<InvalidLunarDate>());
      expect(
        (f as InvalidLunarDate).reason,
        InvalidLunarDateReason.leapMonthNotInYear,
      );
    });

    test('AC#4 ngày 30 của tháng thiếu -> Err dayNotInMonth (30/1/2021: tháng Giêng 2021 có 29 ngày, Tết 12/2, mùng 1 tháng 2 là 13/3)', () {
      final r = convertDeathDate(lunar: const LunarDate(2021, 1, 30));
      final f = (r as Err<ConversionOutcome>).failure as InvalidLunarDate;
      expect(f.reason, InvalidLunarDateReason.dayNotInMonth);
    });

    test('AC#4 ngày âm hợp lệ (mùng 1 tháng Giêng 2021) -> Ok, một phương án UTC+7, giữ nguyên ngày âm', () {
      final o = _ok(convertDeathDate(lunar: const LunarDate(2021, 1, 1)));
      expect(o.options, [const ConversionOption(_u7, LunarDate(2021, 1, 1))]);
      expect(o.needsFamilyChoice, isFalse);
    });
  });

  group('K15 đầu vào âm 1968–1975 theo miền', () {
    test('Miền Nam → nhãn UTC+8 (lịch miền Nam thời đó)', () {
      final o = _ok(
        convertDeathDate(
          lunar: const LunarDate(1970, 5, 5),
          region: Region.south,
        ),
      );
      expect(o.options.first.tz, _u8);
      expect(o.options.first.lunarDate, const LunarDate(1970, 5, 5));
    });

    test('Miền Bắc → nhãn UTC+7', () {
      final o = _ok(
        convertDeathDate(
          lunar: const LunarDate(1970, 5, 5),
          region: Region.north,
        ),
      );
      expect(o.options.first.tz, _u7);
    });

    test('Chưa rõ miền → giữ nhãn UTC+7 như cũ', () {
      final o = _ok(convertDeathDate(lunar: const LunarDate(1970, 5, 5)));
      expect(o.options.first.tz, _u7);
    });

    test('Từ 1976 miền Nam vẫn UTC+7; trước 1968 vẫn UTC+8', () {
      expect(
        _ok(
          convertDeathDate(
            lunar: const LunarDate(1980, 5, 5),
            region: Region.south,
          ),
        ).options.first.tz,
        _u7,
      );
      expect(
        _ok(
          convertDeathDate(
            lunar: const LunarDate(1960, 5, 5),
            region: Region.north,
          ),
        ).options.first.tz,
        _u8,
      );
    });
  });

  group('QA ca biên bổ sung', () {
    test('AC#2 đầu vào âm 1970 (mọi tháng) -> không hỏi gia đình vì hai phương án cùng ngày âm', () {
      final o = _ok(convertDeathDate(lunar: const LunarDate(1970, 5, 5)));
      expect(
        o.options.map((e) => e.lunarDate).toSet().length,
        o.options.length,
      );
      expect(o.needsFamilyChoice, isFalse);
    });

    test(
      'AC#1 biên 1900-1-1 và 2100-12-31 chuyển được; 1899 và 2101 trả Err',
      () {
        expect(
          convertDeathDate(solar: const SolarDate(1900, 1, 1)),
          isA<Ok<ConversionOutcome>>(),
        );
        expect(
          convertDeathDate(solar: const SolarDate(2100, 12, 31)),
          isA<Ok<ConversionOutcome>>(),
        );
        expect(
          convertDeathDate(solar: const SolarDate(1899, 12, 31)),
          isA<Err<ConversionOutcome>>(),
        );
        expect(
          convertDeathDate(solar: const SolarDate(2101, 1, 1)),
          isA<Err<ConversionOutcome>>(),
        );
      },
    );

    test('AC#2 biên 29/4 và 30/4/1975 miền Nam: 1 phương án UTC+8 rồi hỏi', () {
      final a = _ok(
        convertDeathDate(solar: const SolarDate(1975, 4, 29), region: _s),
      );
      expect(a.options.single.tz, _u8);
      final b = _ok(
        convertDeathDate(solar: const SolarDate(1975, 4, 30), region: _s),
      );
      expect(b.options.map((e) => e.tz), [_u7, _u8]);
    });

    test('Bảng 5.3 17/2/2007, 10/2/1985, 2/3/1965', () {
      expect(
        _ok(convertDeathDate(solar: const SolarDate(2007, 2, 17)))
            .options
            .single
            .lunarDate,
        const LunarDate(2007, 1, 1),
      );
      expect(
        _ok(convertDeathDate(solar: const SolarDate(1985, 2, 10)))
            .options
            .single
            .lunarDate,
        const LunarDate(1985, 1, 21),
      );
      expect(
        _ok(convertDeathDate(solar: const SolarDate(1965, 3, 2)))
            .options
            .single
            .lunarDate,
        const LunarDate(1965, 1, 29),
      );
    });

    test('đầu vào sai số tham số -> ArgumentError', () {
      expect(() => convertDeathDate(), throwsArgumentError);
    });
  });

  group('AC#5 verified và estimated', () {
    test('AC#5 trước 1945 -> verified=false (1/1/1900, 2/3/1944)', () {
      for (final d in [
        const SolarDate(1900, 1, 1),
        const SolarDate(1944, 3, 2),
      ]) {
        expect(_ok(convertDeathDate(solar: d)).verified, isFalse, reason: '$d');
        expect(EraRules.rulingFor(d, null).verified, isFalse);
      }
    });

    test('AC#5 mọi kết quả trước 1976 -> verified=false (kể cả Bắc từ 1968, biên 31/12/1975)', () {
      for (final (d, r) in [
        (const SolarDate(1950, 6, 1), null),
        (const SolarDate(1968, 1, 29), _n),
        (const SolarDate(1975, 4, 29), _s),
        (const SolarDate(1975, 12, 31), _s),
        (const SolarDate(1975, 12, 31), null),
      ]) {
        expect(
          _ok(convertDeathDate(solar: d, region: r)).verified,
          isFalse,
          reason: '$d $r',
        );
        expect(EraRules.rulingFor(d, r).verified, isFalse, reason: '$d $r');
      }
    });

    test('AC#5 từ 1/1/1976 -> verified=true', () {
      expect(
        _ok(convertDeathDate(solar: const SolarDate(1976, 1, 1))).verified,
        isTrue,
      );
      expect(
        _ok(convertDeathDate(solar: const SolarDate(2007, 2, 17))).verified,
        isTrue,
      );
      expect(
        EraRules.rulingFor(const SolarDate(1976, 1, 1), null).verified,
        isTrue,
      );
    });

    test('AC#5 chỉ biết năm -> estimated, không phương án, không hỏi, verified=false', () {
      final o = _ok(convertDeathDate(year: 1960));
      expect(o.estimated, isTrue);
      expect(o.options, isEmpty);
      expect(o.needsFamilyChoice, isFalse);
      expect(o.verified, isFalse);
    });

    test('AC#5 có ngày đầy đủ -> estimated=false', () {
      expect(
        _ok(convertDeathDate(solar: const SolarDate(2007, 2, 17))).estimated,
        isFalse,
      );
    });
  });
}
