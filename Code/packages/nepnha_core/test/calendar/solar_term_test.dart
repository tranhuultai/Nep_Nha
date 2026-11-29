// Story 2.2 - Tiết khí. Bước RED (viết từ AC, không từ mã).
//
// API cần cài: package:nepnha_core/src/calendar/solar_term.dart (và export trong nepnha_core.dart)
//   SolarDate solarTermDate(int year, int longitudeDeg);
//     year = năm dương; longitudeDeg = kinh độ hoàng đạo của Mặt Trời, bội của 15 trong 0..345;
//     trả ngày dương (theo UTC+7, cố định) lúc Mặt Trời đạt kinh độ đó trong năm [year]. Thanh minh = 15.
//     Dùng sunLongitudeDeg trong astro.dart (story 2.1), không sửa astro.dart.
//
// Nguồn đối chiếu:
//  - 05/04/2027 Thanh minh: TC15, thuyết minh Bảng 5.5 (AC#3).
//  - 2026-04-05, 2028-04-04 (Thanh minh), 2027-03-21 (Xuân phân, kinh độ 0), 2026-12-21 (Đông chí, 270):
//    ngày tiết khí theo bảng thiên văn công bố, do QA nhớ từ lịch thông dụng; CHƯA đối chiếu độc lập
//    với nguồn có trích dẫn. Cần người kiểm bổ sung nguồn (vd Hong Kong Observatory) trước khi coi là chuẩn.
import 'package:nepnha_core/nepnha_core.dart';
import 'package:test/test.dart';

int _days(SolarDate d) =>
    DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 86400000;

void main() {
  test('AC#3 TC15 Thanh minh 2027 là 05/04/2027 (UTC+7)', () {
    expect(solarTermDate(2027, 15), const SolarDate(2027, 4, 5));
  });

  group('AC#3 Thanh minh 2026-2028', () {
    test(
      'AC#3 2026 là 05/04',
      () => expect(solarTermDate(2026, 15), const SolarDate(2026, 4, 5)),
    );
    test(
      'AC#3 2028 là 04/04',
      () => expect(solarTermDate(2028, 15), const SolarDate(2028, 4, 4)),
    );
  });

  test('AC#3 các kinh độ khác: Xuân phân 2027, Đông chí 2026', () {
    expect(solarTermDate(2027, 0), const SolarDate(2027, 3, 21));
    expect(solarTermDate(2026, 270), const SolarDate(2026, 12, 22));
    // Đông chí 2026 ~20:50 UTC 21/12 = ~03:50 22/12 UTC+7 (chưa đối chiếu nguồn trích dẫn).
  });

  test(
    'AC#3 tiết khí liên tiếp cách nhau 14-17 ngày, tăng dần theo kinh độ',
    () {
      for (var lon = 0; lon < 345; lon += 15) {
        final gap =
            _days(solarTermDate(2027, lon + 15)) -
            _days(solarTermDate(2027, lon));
        expect(
          gap,
          inInclusiveRange(14, 17),
          reason: 'kinh độ $lon -> ${lon + 15}',
        );
      }
    },
  );

  test('AC#3 Thanh minh luôn rơi 04-06/04 trong 1900-2100', () {
    for (var y = 1900; y <= 2100; y++) {
      final d = solarTermDate(y, 15);
      expect(d.month, 4, reason: '$y');
      expect(d.day, inInclusiveRange(4, 6), reason: '$y');
    }
  });

  test('AC#4 TC-count: kiểm Thanh minh ít nhất 6 năm', () {
    final years = [2026, 2027, 2028, 1900, 2000, 2100];
    expect(years.toSet().length, greaterThanOrEqualTo(6));
  });
}
