// Story 6.1 AC#5: TextNormalizer.plain() = bỏ dấu, chữ thường, gộp khoảng trắng.
// Ví dụ "Bàn thờ" -> "ban tho" lấy từ mục Testing của story 6.1.
//
// API cần cài (RED): packages/nepnha_core/lib/src/qa/text_normalizer.dart
//   abstract final class TextNormalizer { static String plain(String input); }
// và export từ package:nepnha_core/nepnha_core.dart (lib/nepnha_core.dart là file của 1.2:
// dev phối hợp qua Tech Lead; test này import đường dẫn src để không phụ thuộc việc đó).
import 'package:nepnha_core/src/qa/text_normalizer.dart';
import 'package:test/test.dart';

void main() {
  group('TextNormalizer.plain', () {
    test('AC#5 "Bàn thờ" -> "ban tho" (ví dụ của story)', () {
      expect(TextNormalizer.plain('Bàn thờ'), 'ban tho');
    });

    test('AC#5 chữ thường: chữ hoa có dấu', () {
      expect(TextNormalizer.plain('ĐÔNG CHÍ'), 'dong chi');
    });

    test('AC#5 đ và Đ đổi thành d (đ không phân rã thành d + dấu)', () {
      expect(TextNormalizer.plain('đ'), 'd');
      expect(TextNormalizer.plain('Đám giỗ'), 'dam gio');
    });

    test('AC#5 đủ sáu thanh và các nguyên âm có mũ, móc', () {
      expect(
        TextNormalizer.plain('à á ả ã ạ ă â ê ô ơ ư ị ụ ỹ ỷ'),
        'a a a a a a a e o o u i u y y',
      );
    });

    test('AC#5 gộp khoảng trắng liên tiếp, tab, xuống dòng và cắt hai đầu', () {
      expect(
        TextNormalizer.plain('  Bàn \t thờ\n\n tổ   tiên  '),
        'ban tho to tien',
      );
    });

    test('AC#5 chuỗi rỗng và chỉ có khoảng trắng', () {
      expect(TextNormalizer.plain(''), '');
      expect(TextNormalizer.plain(' \t\n '), '');
    });

    test('AC#5 chữ không dấu giữ nguyên, số giữ nguyên', () {
      expect(TextNormalizer.plain('Mam 5 qua'), 'mam 5 qua');
    });

    test('AC#5 đầu vào dạng NFD (dấu tách rời) cho kết quả như dạng NFC', () {
      const nfd = 'Bàn thờ'; // "Bàn thờ" gõ bằng ký tự tổ hợp
      expect(TextNormalizer.plain(nfd), 'ban tho');
    });

    test('AC#5 idempotent: plain(plain(x)) == plain(x)', () {
      const input = '  Cúng Giỗ  Ông Bà ';
      final once = TextNormalizer.plain(input);
      expect(TextNormalizer.plain(once), once);
    });
  });
}
