// Story 1.3 · CP2-B (RED) · AC#1 · TypeConverter của schema drift `family.db`.
//
// Nguồn spec: PKG-D1-CP2-drift-plan.md §5 (quy ước: SolarDate -> TEXT 'YYYY-MM-DD'; DateTime -> TEXT ISO-8601 UTC;
// List<String> -> TEXT JSON array; enum -> TEXT theo `name`), §5.2 (giá trị lưu không hợp lệ -> lỗi được bắt,
// không crash không kiểm soát), TV2-CP2-PREP.md §3 (CP2-B, `converters_test.dart`).
//
// ============================================================================================================
// API mà tv2-data-backend PHẢI cung cấp trong `lib/infrastructure/database/tables/converters.dart`
// (import: `package:nepnha/infrastructure/database/tables/converters.dart`). Tất cả là `TypeConverter<D, String>`
// của `package:drift/drift.dart`; constructor không tham số (const hoặc không đều được) trừ EnumNameConverter.
//
//   class SolarDateConverter     extends TypeConverter<SolarDate, String>      // SolarDate của nepnha_core
//   class UtcDateTimeConverter   extends TypeConverter<DateTime, String>
//   class StringListJsonConverter extends TypeConverter<List<String>, String>
//   class EnumNameConverter<T extends Enum> extends TypeConverter<T, String> {
//     EnumNameConverter(List<T> values);   // vd. EnumNameConverter<Gender>(Gender.values)
//   }
//
// Hợp đồng lỗi: `toSql` không ném với đầu vào hợp lệ; `fromSql` với chuỗi lưu hỏng ném `FormatException`
// (lỗi được bắt, repository/store map thành `Err(Unknown)` khi nạp — không ném qua ranh giới).
//
// Chi tiết hành vi (test dưới đây khóa các điều này):
//  - SolarDate  : toSql = 'YYYY-MM-DD' (năm 4 chữ số đệm 0, tháng/ngày 2 chữ số). fromSql chỉ nhận đúng khuôn
//                 `^\d{4}-\d{2}-\d{2}$`, tháng 1..12, ngày 1..31 (không bắt buộc kiểm lịch thật như 30/02 —
//                 việc đó thuộc bộ đổi lịch, story 2.1).
//  - DateTime   : toSql = `value.toUtc().toIso8601String()` (luôn kết thúc 'Z'). fromSql trả DateTime `isUtc`;
//                 chuỗi có offset (+07:00) được quy về UTC đúng thời điểm; chuỗi KHÔNG có múi giờ (naive/chỉ ngày)
//                 bị từ chối vì không phải UTC.
//  - List<String>: toSql = JSON array gọn (`jsonEncode`); fromSql từ chối: không phải JSON, không phải array,
//                 phần tử không phải string (số, null, mảng lồng), `null`.
//  - Enum       : toSql = `value.name`; fromSql khớp CHÍNH XÁC theo name (phân biệt hoa thường) trong `values`
//                 truyền vào, không phụ thuộc thứ tự enum; tên lạ -> FormatException.
//
// RED hợp lệ: `converters.dart` chưa tồn tại => tệp không biên dịch được (lỗi "Target of URI doesn't exist")
// cho tới khi tv2-data-backend viết xong.
import 'package:drift/drift.dart' show TypeConverter;
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/domain/entities/stored_reminder.dart';
import 'package:nepnha/infrastructure/database/tables/converters.dart';
import 'package:nepnha_core/nepnha_core.dart';

void main() {
  group('AC#1 SolarDateConverter · TEXT YYYY-MM-DD', () {
    final converter = SolarDateConverter();

    test('AC#1 là TypeConverter<SolarDate, String> của drift', () {
      expect(converter, isA<TypeConverter<SolarDate, String>>());
    });

    test('AC#1 toSql đệm 0: năm 4 chữ số, tháng/ngày 2 chữ số', () {
      expect(converter.toSql(const SolarDate(2026, 12, 5)), '2026-12-05');
      expect(converter.toSql(const SolarDate(2024, 2, 29)), '2024-02-29');
      expect(converter.toSql(const SolarDate(5, 1, 2)), '0005-01-02');
      expect(converter.toSql(const SolarDate(1900, 1, 1)), '1900-01-01');
    });

    test('AC#1 fromSql đọc đúng khuôn YYYY-MM-DD', () {
      expect(converter.fromSql('2026-12-05'), const SolarDate(2026, 12, 5));
      expect(converter.fromSql('2024-02-29'), const SolarDate(2024, 2, 29));
      expect(converter.fromSql('0005-01-02'), const SolarDate(5, 1, 2));
    });

    test('AC#1 round-trip nhiều ngày biên (năm nhuận, đầu/cuối năm, cuối tháng)', () {
      const dates = [
        SolarDate(2000, 2, 29),
        SolarDate(2024, 2, 29),
        SolarDate(1900, 1, 1),
        SolarDate(2100, 12, 31),
        SolarDate(2026, 1, 31),
        SolarDate(2026, 4, 30),
        SolarDate(1, 1, 1),
        SolarDate(9999, 12, 31),
      ];
      for (final d in dates) {
        expect(converter.fromSql(converter.toSql(d)), d, reason: '$d');
      }
    });

    test('AC#1 giá trị lưu hỏng -> FormatException (không crash không kiểm soát)', () {
      const corrupt = [
        '',
        ' ',
        'abc',
        '2026-1-5', // không đệm 0
        '2026/12/05',
        '20261205',
        ' 2026-12-05',
        '2026-12-05 ',
        '2026-12-05T00:00:00Z', // là thời điểm, không phải ngày
        '2026-13-01', // tháng 13
        '2026-00-10', // tháng 0
        '2026-01-32', // ngày 32
        '2026-01-00', // ngày 0
        '26-12-05',
        '2026-12',
        '٢٠٢٦-١٢-٠٥', // chữ số không phải ASCII
      ];
      for (final s in corrupt) {
        expect(() => converter.fromSql(s), throwsFormatException, reason: "'$s'");
      }
    });
  });

  group('AC#1 UtcDateTimeConverter · TEXT ISO-8601 UTC', () {
    final converter = UtcDateTimeConverter();

    test('AC#1 là TypeConverter<DateTime, String> của drift', () {
      expect(converter, isA<TypeConverter<DateTime, String>>());
    });

    test('AC#1 toSql của DateTime UTC = ISO-8601 kết thúc Z', () {
      expect(
        converter.toSql(DateTime.utc(2026, 12, 5, 1, 2, 3)),
        '2026-12-05T01:02:03.000Z',
      );
      expect(
        converter.toSql(DateTime.utc(2026, 1, 2, 3, 4, 5, 6, 7)),
        '2026-01-02T03:04:05.006007Z',
      );
    });

    test('AC#1 toSql của DateTime local quy về UTC (giống toUtc), luôn kết thúc Z', () {
      final local = DateTime(2026, 12, 5, 8, 30, 15);
      final sql = converter.toSql(local);

      expect(sql, endsWith('Z'));
      expect(sql, converter.toSql(local.toUtc()));
      expect(converter.fromSql(sql), local.toUtc());
    });

    test('AC#1 fromSql trả DateTime isUtc đúng thời điểm', () {
      final v = converter.fromSql('2026-12-05T01:02:03.000Z');

      expect(v.isUtc, isTrue);
      expect(v, DateTime.utc(2026, 12, 5, 1, 2, 3));
    });

    test('AC#1 round-trip giữ nguyên thời điểm tới microsecond, kết quả isUtc', () {
      final values = [
        DateTime.utc(2026, 12, 5, 1, 2, 3),
        DateTime.utc(2026, 1, 2, 3, 4, 5, 6, 7),
        DateTime.utc(2024, 2, 29, 23, 59, 59, 999, 999), // ngày nhuận, sát nửa đêm
        DateTime.utc(1970, 1, 1),
        DateTime.utc(2100, 12, 31, 23, 59, 59),
      ];
      for (final v in values) {
        final back = converter.fromSql(converter.toSql(v));

        expect(back.isUtc, isTrue, reason: '$v');
        expect(back, v, reason: '$v');
        expect(back.microsecondsSinceEpoch, v.microsecondsSinceEpoch, reason: '$v');
      }
    });

    test('AC#1 fromSql chuỗi có offset +07:00 quy về UTC đúng thời điểm', () {
      final v = converter.fromSql('2026-12-05T08:02:03+07:00');

      expect(v.isUtc, isTrue);
      expect(v, DateTime.utc(2026, 12, 5, 1, 2, 3));
    });

    test('AC#1 giá trị lưu hỏng hoặc không có múi giờ -> FormatException', () {
      const corrupt = [
        '',
        ' ',
        'không phải ngày',
        'null',
        '2026-12-05', // chỉ ngày, không múi giờ
        '2026-12-05T01:02:03', // naive, không phải UTC
        '2026-13-45T00:00:00Z',
        '2026-12-05T25:61:61Z',
        '12345',
      ];
      for (final s in corrupt) {
        expect(() => converter.fromSql(s), throwsFormatException, reason: "'$s'");
      }
    });
  });

  group('AC#1 StringListJsonConverter · TEXT JSON array', () {
    final converter = StringListJsonConverter();

    test('AC#1 là TypeConverter<List<String>, String> của drift', () {
      expect(converter, isA<TypeConverter<List<String>, String>>());
    });

    test('AC#1 toSql là JSON array gọn', () {
      expect(converter.toSql(<String>[]), '[]');
      expect(converter.toSql(['a', 'b']), '["a","b"]');
      expect(converter.toSql(['gio-to']), '["gio-to"]');
    });

    test('AC#1 fromSql đọc đúng, giữ thứ tự và trùng lặp', () {
      expect(converter.fromSql('[]'), <String>[]);
      expect(converter.fromSql('["b","a","b"]'), ['b', 'a', 'b']);
    });

    test('AC#1 round-trip với ký tự đặc biệt, tiếng Việt, xuống dòng, trích dẫn', () {
      const lists = [
        <String>[],
        ['Giỗ Tổ Hùng Vương', 'Tết Nguyên Đán', 'Rằm tháng Giêng'],
        ['có "dấu nháy"', 'dấu, phẩy', 'xuống\ndòng', r'gạch\ngược', '', ' '],
        ['😀', '[x]', '{"k":1}'],
      ];
      for (final l in lists) {
        final back = converter.fromSql(converter.toSql(l));

        expect(back, l, reason: '$l');
        expect(back, isA<List<String>>(), reason: '$l');
      }
    });

    test('AC#1 giá trị lưu hỏng -> FormatException', () {
      const corrupt = [
        '',
        'không phải json',
        'null',
        '{"a":1}',
        '"chuỗi"',
        '123',
        '[1,2]',
        '["a",null]',
        '[["a"]]',
        '[true]',
        '["a"', // JSON cụt
        '["a",]',
      ];
      for (final s in corrupt) {
        expect(() => converter.fromSql(s), throwsFormatException, reason: "'$s'");
      }
    });
  });

  group('AC#1 EnumNameConverter · TEXT theo name', () {
    test('AC#1 là TypeConverter<T, String> của drift', () {
      expect(EnumNameConverter<Gender>(Gender.values), isA<TypeConverter<Gender, String>>());
    });

    test('AC#1 toSql = name với mọi enum của schema', () {
      expect(EnumNameConverter<Gender>(Gender.values).toSql(Gender.female), 'female');
      expect(EnumNameConverter<Region>(Region.values).toSql(Region.north), 'north');
      expect(EnumNameConverter<CalendarTz>(CalendarTz.values).toSql(CalendarTz.utc7), 'utc7');
      expect(
        EnumNameConverter<DateStatus>(DateStatus.values).toSql(DateStatus.needsConfirmation),
        'needsConfirmation',
      );
      expect(
        EnumNameConverter<DateSourceKind>(DateSourceKind.values).toSql(DateSourceKind.tombstone),
        'tombstone',
      );
      expect(
        EnumNameConverter<Day30Rule>(Day30Rule.values).toSql(Day30Rule.lastDayOfMonth),
        'lastDayOfMonth',
      );
      expect(
        EnumNameConverter<LeapMonthRule>(LeapMonthRule.values).toSql(LeapMonthRule.leapMonthWhenPresent),
        'leapMonthWhenPresent',
      );
      expect(EnumNameConverter<ReminderKind>(ReminderKind.values).toSql(ReminderKind.gio), 'gio');
    });

    void roundTripAll<T extends Enum>(String label, List<T> values) {
      test('AC#1 round-trip mọi giá trị của $label', () {
        final converter = EnumNameConverter<T>(values);
        for (final v in values) {
          expect(converter.fromSql(converter.toSql(v)), v, reason: '$v');
        }
      });
    }

    roundTripAll('Gender', Gender.values);
    roundTripAll('Region', Region.values);
    roundTripAll('CalendarTz', CalendarTz.values);
    roundTripAll('DateStatus', DateStatus.values);
    roundTripAll('DateSourceKind', DateSourceKind.values);
    roundTripAll('Day30Rule', Day30Rule.values);
    roundTripAll('LeapMonthRule', LeapMonthRule.values);
    roundTripAll('ReminderKind', ReminderKind.values);

    test('AC#1 bền khi đổi thứ tự enum: ánh xạ theo name, không theo index', () {
      final reversed = EnumNameConverter<DateStatus>(DateStatus.values.reversed.toList());
      final natural = EnumNameConverter<DateStatus>(DateStatus.values);

      for (final v in DateStatus.values) {
        expect(reversed.toSql(v), natural.toSql(v), reason: '$v');
        expect(reversed.fromSql(natural.toSql(v)), v, reason: '$v');
      }
    });

    test('AC#1 tên lạ hoặc sai hoa thường -> FormatException', () {
      final converter = EnumNameConverter<Gender>(Gender.values);
      const corrupt = ['', ' ', 'Male', 'FEMALE', ' male', 'male ', '0', '1', 'other', 'null'];
      for (final s in corrupt) {
        expect(() => converter.fromSql(s), throwsFormatException, reason: "'$s'");
      }
    });

    test('AC#1 tên của enum khác -> FormatException (không ép kiểu nhầm)', () {
      final converter = EnumNameConverter<Region>(Region.values);

      expect(() => converter.fromSql('male'), throwsFormatException);
      expect(() => converter.fromSql('utc7'), throwsFormatException);
    });
  });
}
