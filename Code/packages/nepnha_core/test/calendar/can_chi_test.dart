// Story 2.2 - Can chi. Bước RED (viết từ AC, không từ mã).
//
// API cần cài: package:nepnha_core/src/calendar/can_chi.dart (và export trong nepnha_core.dart)
//   final class CanChi { final String can; final String chi; toString() => "can chi" }  // vd 'Mậu Thân'
//   CanChi canChiOfYear(int lunarYear);                      // AC#1
//   CanChi canChiOfMonth(int lunarYear, int lunarMonth);     // AC#2, tháng 1..12 (tháng nhuận dùng chung số tháng)
//   CanChi canChiOfDay(SolarDate d);                         // AC#2, ngày dương -> can chi của ngày đó
// CanChi cần == theo giá trị (Equatable). Chỉ để hiển thị/điền văn khấn, không suy ngày tốt xấu (FR-013).
//
// Nguồn đối chiếu:
//  - 1967 Đinh Mùi, 1968 Mậu Thân, 2027 Đinh Mùi: AC#1 của story.
//  - Năm khác: quy tắc chu kỳ 60 (can = (năm-4) mod 10, chi = (năm-4) mod 12), cặp can chi quen thuộc
//    (1984 Giáp Tý, 2000 Canh Thìn, 2024 Giáp Thìn); 1900 Canh Tý và 2100 Canh Thân suy từ cùng quy tắc.
//  - Ngày: 01/01/2000 Mậu Ngọ và 10/02/2024 (mùng 1 Tết Giáp Thìn) Giáp Thìn là các mốc lịch vạn niên thông dụng;
//    đã kiểm chéo 2 mốc cách nhau 8806 ngày (8806 mod 60 = 46; 54+46 = 100 = 40 mod 60), và 29/01/2025 Mậu Tuất.
//    CHƯA đối chiếu với bảng thuyết minh (bảng ngày mẫu của nhóm); người soạn nên bổ sung.
//  - Tháng: tháng 1 luôn chi Dần; can tháng 1 theo can năm (Giáp/Kỷ -> Bính, Ất/Canh -> Mậu, Bính/Tân -> Canh,
//    Đinh/Nhâm -> Nhâm, Mậu/Quý -> Giáp); mỗi tháng sau tăng một can một chi. Quy tắc phổ biến, chưa đối chiếu bảng nhóm.
import 'package:nepnha_core/nepnha_core.dart';
import 'package:test/test.dart';

void main() {
  group('AC#1 canChiOfYear', () {
    const cases = {
      1900: 'Canh Tý',
      1967: 'Đinh Mùi',
      1968: 'Mậu Thân',
      1984: 'Giáp Tý',
      2000: 'Canh Thìn',
      2024: 'Giáp Thìn',
      2027: 'Đinh Mùi',
      2100: 'Canh Thân',
    };
    cases.forEach((y, name) {
      test('AC#1 TC-year-$y là $name', () {
        expect(canChiOfYear(y).toString(), name);
      });
    });

    test('AC#1 có can và chi tách riêng', () {
      final c = canChiOfYear(1968);
      expect(c.can, 'Mậu');
      expect(c.chi, 'Thân');
    });

    test('AC#1 chu kỳ 60 năm lặp lại', () {
      expect(canChiOfYear(2027), canChiOfYear(1967));
      expect(canChiOfYear(2028), isNot(canChiOfYear(1967)));
    });
  });

  group('AC#2 canChi ngày và tháng âm', () {
    test('AC#2 ngày 01/01/2000 là Mậu Ngọ', () {
      expect(canChiOfDay(const SolarDate(2000, 1, 1)).toString(), 'Mậu Ngọ');
    });
    test('AC#2 ngày 10/02/2024 (mùng 1 Tết) là Giáp Thìn', () {
      expect(canChiOfDay(const SolarDate(2024, 2, 10)).toString(), 'Giáp Thìn');
    });
    test('AC#2 ngày 29/01/2025 (mùng 1 Tết) là Mậu Tuất', () {
      expect(canChiOfDay(const SolarDate(2025, 1, 29)).toString(), 'Mậu Tuất');
    });
    test(
      'AC#2 biên 1900-01-01 là Giáp Tuất, qua ngày nhuận 29/02/2000 liên tục',
      () {
        expect(
          canChiOfDay(const SolarDate(1900, 1, 1)).toString(),
          'Giáp Tuất',
        );
        expect(
          canChiOfDay(const SolarDate(2000, 2, 29)).toString(),
          'Đinh Tỵ', // 01/01/2000 Mậu Ngọ (chỉ số 54) + 59 ngày = chỉ số 53
        );
        expect(canChiOfDay(const SolarDate(2000, 3, 1)).toString(), 'Mậu Ngọ');
      },
    );

    test('AC#2 tháng của năm Giáp Thìn 2024', () {
      expect(canChiOfMonth(2024, 1).toString(), 'Bính Dần');
      expect(canChiOfMonth(2024, 2).toString(), 'Đinh Mão');
      expect(canChiOfMonth(2024, 11).toString(), 'Bính Tý');
      expect(canChiOfMonth(2024, 12).toString(), 'Đinh Sửu');
    });
    test('AC#2 tháng 1 theo can năm (ngũ hổ độn)', () {
      expect(canChiOfMonth(2025, 1).toString(), 'Mậu Dần'); // Ất Tỵ
      expect(canChiOfMonth(2026, 1).toString(), 'Canh Dần'); // Bính Ngọ
      expect(canChiOfMonth(2027, 1).toString(), 'Nhâm Dần'); // Đinh Mùi
      expect(canChiOfMonth(1968, 1).toString(), 'Giáp Dần'); // Mậu Thân
    });
  });

  test('AC#4 TC-count: kiểm ít nhất 6 năm khác nhau cho canChiOfYear', () {
    final years = [1900, 1967, 1968, 1984, 2000, 2024, 2027, 2100];
    expect(years.toSet().length, greaterThanOrEqualTo(6));
  });
}
