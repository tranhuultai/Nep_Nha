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
}
