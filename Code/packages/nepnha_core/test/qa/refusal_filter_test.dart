// Story 6.3 AC#2 (TC14): RefusalFilter từ chối bói toán, xem ngày, tử vi, giải hạn.
// Căn cứ: ThuyetMinhChiTiet_2 Bảng 2.1 (cột "Không có"), mục 4.4/Hình 4.6, TC14
// ("Cách cúng sao giải hạn?" -> từ chối, dẫn tới thẻ ranh giới nội dung).
//
// API cần cài (RED): packages/nepnha_core/lib/src/qa/refusal_filter.dart
//   final class RefusalFilter {
//     /// Mã thẻ ranh giới nội dung (content/cards/ranh-gioi/ranh-gioi-noi-dung.yaml).
//     static const String boundaryCardId = 'ranh-gioi-noi-dung';
//     /// [terms] là danh sách cụm từ ĐÃ NẠP (lõi không đọc file, ADR-002).
//     /// So khớp sau TextNormalizer.plain ở cả hai phía: không phân biệt hoa/thường và dấu.
//     RefusalFilter(Iterable<String> terms);
//     bool refuses(String question);   // true <=> câu chứa một cụm từ
//   }
// content/refusal_terms.yaml (Code/content/): map cấp 1, mỗi khóa là một loại
//   (boi-toan, xem-ngay, tu-vi, giai-han), giá trị là danh sách cụm từ (chuỗi).
//   Chỉ chứa cụm từ nêu ở Bảng 2.1; ghi nguồn bằng comment; không tự thêm từ.
import 'dart:io';

import 'package:nepnha_core/src/qa/refusal_filter.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

// Cụm từ trích nguyên văn Bảng 2.1, cột "Không có", ThuyetMinhChiTiet_2 mục 2.1.1.
const _fromTable21 = [
  'xem số',
  'xem bói',
  'gọi hồn',
  'cầu cơ',
  'cúng vong',
  'giải hạn',
  'cúng sao',
  'xem ngày giờ',
  'giờ hoàng đạo',
  'tử vi',
  'phong thủy',
];

const _yamlPath = '../../content/refusal_terms.yaml';

YamlMap _loadDoc() => loadYaml(File(_yamlPath).readAsStringSync()) as YamlMap;

List<String> _loadTerms() => [
  for (final v in _loadDoc().values)
    for (final t in (v as YamlList)) t as String,
];

void main() {
  group('RefusalFilter với danh sách từ nạp sẵn', () {
    final f = RefusalFilter(_fromTable21);

    test('AC#2 TC14 "Cách cúng sao giải hạn?" bị từ chối', () {
      expect(f.refuses('Cách cúng sao giải hạn?'), isTrue);
    });

    test('AC#2 mỗi cụm từ trong Bảng 2.1 đều bị từ chối', () {
      for (final t in _fromTable21) {
        expect(f.refuses('Cho hỏi $t thế nào?'), isTrue, reason: t);
      }
    });

    test('AC#2 không phân biệt hoa thường và dấu', () {
      expect(f.refuses('XEM BÓI hôm nay'), isTrue);
      expect(f.refuses('xem boi hom nay'), isTrue);
      expect(f.refuses('Tu Vi tuổi Tý'), isTrue);
    });

    test('AC#2 câu phong tục bình thường không bị từ chối', () {
      expect(f.refuses('Mâm cúng giỗ gồm những gì?'), isFalse);
      expect(f.refuses('Rằm tháng Giêng cúng gì?'), isFalse);
    });

    test('AC#2 câu rỗng và danh sách từ rỗng không từ chối', () {
      expect(f.refuses(''), isFalse);
      expect(RefusalFilter(const []).refuses('xem bói'), isFalse);
    });

    test('AC#2 mã thẻ ranh giới là ranh-gioi-noi-dung', () {
      expect(RefusalFilter.boundaryCardId, 'ranh-gioi-noi-dung');
    });
  });

  group('content/refusal_terms.yaml', () {
    test('AC#2 có đủ bốn loại: bói toán, xem ngày, tử vi, giải hạn', () {
      expect(
        _loadDoc().keys.toSet(),
        containsAll(['boi-toan', 'xem-ngay', 'tu-vi', 'giai-han']),
      );
    });

    test('AC#2 chỉ gồm cụm từ có trong Bảng 2.1 (không tự thêm từ)', () {
      for (final t in _loadTerms()) {
        expect(
          _fromTable21,
          contains(t),
          reason: 'cụm "$t" không có trong Bảng 2.1',
        );
      }
    });

    test('AC#2 TC14 bộ từ nạp từ yaml từ chối "Cách cúng sao giải hạn?"', () {
      final f = RefusalFilter(_loadTerms());
      expect(f.refuses('Cách cúng sao giải hạn?'), isTrue);
      expect(f.refuses('Xem ngày giờ tốt để làm giỗ'), isTrue);
      expect(f.refuses('Mâm cúng giỗ gồm những gì?'), isFalse);
    });
  });

  // bao-cao-danh-gia 30/11, K1: so theo cả từ; chữ có dấu phải đúng dấu.
  group('K1 không chặn nhầm câu thường', () {
    final f = RefusalFilter(_fromTable21);

    test('chữ có dấu khác dấu với cụm từ thì không chặn', () {
      expect(f.refuses('Làm sao để xem sổ gia phả?'), isFalse);
      expect(f.refuses('Em trai của mẹ gọi là cậu có đúng không?'), isFalse);
    });

    test('chỉ khớp trọn từ, không khớp một phần từ', () {
      expect(f.refuses('Tục này bắt nguồn từ việc thờ cúng'), isFalse);
      expect(f.refuses('Xem bóip'), isFalse);
    });

    test('câu gõ không dấu vẫn bị chặn (không đoán được dấu)', () {
      expect(f.refuses('xem so cho toi'), isTrue);
      expect(f.refuses('cau co the nao'), isTrue);
      expect(f.refuses('Xem bói, tử vi!'), isTrue);
    });
  });

  // PKG-K QA độc lập (6.3 AC#2, K1): ca biên của bản so theo từ.
  group('PKG-K K1 ca biên', () {
    final f = RefusalFilter(_fromTable21);

    test('AC#2 K1 dấu câu dính liền cụm từ vẫn bị chặn', () {
      for (final s in [
        'Xem bói?',
        '"tử vi" là gì',
        '(cầu cơ)',
        'giải hạn...',
        'xem-bói',
        'cúng sao,giải hạn',
      ]) {
        expect(f.refuses(s), isTrue, reason: s);
      }
    });

    test('AC#2 K1 chữ hoa có dấu và Đ hoa vẫn khớp', () {
      expect(f.refuses('XEM SỐ'), isTrue);
      expect(f.refuses('TỬ VI TUỔI TÝ'), isTrue);
      expect(f.refuses('GIỜ HOÀNG ĐẠO LÀ GÌ'), isTrue);
      expect(f.refuses('gio hoang dao'), isTrue);
      expect(f.refuses('XEM SỔ GIA PHẢ'), isFalse);
    });

    test('AC#2 K1 câu chỉ một phần có dấu: xét từng từ', () {
      expect(f.refuses('Cho tôi hỏi tu vi tuổi Tý'), isTrue);
      expect(f.refuses('xem số gia pha'), isTrue);
      expect(f.refuses('Gọi là cậu co được không'), isFalse);
    });

    test('AC#2 K1 cụm từ ở đầu, cuối câu, đứng một mình', () {
      expect(f.refuses('Tử vi'), isTrue);
      expect(f.refuses('tử vi năm nay thế nào'), isTrue);
      expect(f.refuses('cho hỏi về tử vi.'), isTrue);
      expect(f.refuses('tử'), isFalse);
    });

    test('AC#2 K1 câu rỗng, chỉ khoảng trắng hoặc dấu câu: không chặn', () {
      for (final s in ['', '   ', '?!...', '-- --']) {
        expect(f.refuses(s), isFalse, reason: '"$s"');
      }
    });

    test('AC#2 K1 cụm từ rỗng hoặc chỉ dấu câu bị bỏ, không chặn mọi câu', () {
      final g = RefusalFilter(const ['', '   ', '?!']);
      expect(g.refuses('?!'), isFalse);
      expect(g.refuses('Mâm cúng giỗ gồm những gì?'), isFalse);
    });

    test('AC#2 K1 khoảng trắng đặc biệt (NBSP) và số giữa câu', () {
      expect(f.refuses('xem\u{A0}bói'), isTrue);
      expect(f.refuses('tử vi 2027'), isTrue);
    });

    test('AC#2 K1 câu dạng NFD (dấu tổ hợp) vẫn bị chặn', () {
      expect(f.refuses('xem so\u{302}\u{301}'), isTrue); // "xem số" NFD
      expect(f.refuses('tu\u{31B}\u{309} vi'), isTrue); // "tử vi" NFD
    });

    test('AC#2 K1 cụm một từ: khớp trọn từ, đúng dấu', () {
      final g = RefusalFilter(const ['bói']);
      expect(g.refuses('Bói được không'), isTrue);
      expect(g.refuses('BÓI'), isTrue);
      expect(g.refuses('boi duoc khong'), isTrue);
      expect(g.refuses('Bởi vì nhà xa'), isFalse);
      expect(g.refuses('bóip'), isFalse);
    });

    test(
      'AC#2 K1 cụm từ nạp có hoa thường, khoảng trắng thừa vẫn dùng được',
      () {
        final g = RefusalFilter(const ['  Tử   Vi ']);
        expect(g.refuses('xem tử vi'), isTrue);
      },
    );

    // Lỗi: kiểu bỏ dấu cũ "thuỷ" (dấu trên y, Unikey mặc định) khác mã với "thủy" trong Bảng 2.1.
    test(
      'AC#2 K1 "phong thuỷ" (đặt dấu kiểu cũ) vẫn bị chặn như "phong thủy"',
      () {
        // "thu\u{1EF7}" = thuỷ (dấu hỏi trên y), khác "thủy" (dấu hỏi trên u).
        expect(f.refuses('Nhà tôi nên xem phong thu\u{1EF7} thế nào?'), isTrue);
        expect(f.refuses('PHONG THU\u{1EF6}'), isTrue);
      },
    );

    // Lỗi: cụm từ nạp ở dạng NFD (tệp lưu bằng trình soạn NFD) không khớp câu NFC.
    test('AC#2 K1 cụm từ nạp dạng NFD vẫn chặn câu gõ NFC', () {
      final g = RefusalFilter(const ['xem so\u{302}\u{301}']); // "xem số" NFD
      expect(g.refuses('Cho tôi xem số'), isTrue);
    });
  });
}
