import 'text_normalizer.dart';

/// Từ chối bói toán, xem ngày, tử vi, giải hạn (BR-10). Danh sách do nơi gọi nạp.
final class RefusalFilter {
  RefusalFilter(Iterable<String> terms)
    : _terms = [
        for (final t in terms)
          if (_words(t).isNotEmpty) _words(t),
      ];

  /// Thẻ ranh giới nội dung (content/cards/ranh-gioi/).
  static const String boundaryCardId = 'ranh-gioi-noi-dung';

  static final _separator = RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true);

  final List<List<String>> _terms;

  static List<String> _words(String s) => [
    for (final w in s.toLowerCase().split(_separator))
      if (w.isNotEmpty) w,
  ];

  // Mỗi dòng: chữ gốc (giữ mũ, móc, trăng) rồi 5 thanh huyền, sắc, hỏi, ngã, nặng.
  static const _toneRows = [
    'aàáảãạ', 'ăằắẳẵặ', 'âầấẩẫậ', 'eèéẻẽẹ', 'êềếểễệ', 'iìíỉĩị', //
    'oòóỏõọ', 'ôồốổỗộ', 'ơờớởỡợ', 'uùúủũụ', 'ưừứửữự', 'yỳýỷỹỵ',
  ];

  static final Map<int, (String, int)> _letters = {
    for (final row in _toneRows)
      for (var i = 0; i < row.length; i++) row.codeUnitAt(i): (row[0], i),
  };

  // Dấu thanh tổ hợp (NFD) -> số thứ tự thanh như trong _toneRows.
  static const _toneMarks = {
    0x0300: 1,
    0x0301: 2,
    0x0309: 3,
    0x0303: 4,
    0x0323: 5,
  };

  // Dấu mũ, trăng, móc tổ hợp (NFD) ghép vào chữ đứng trước.
  static const _shapeMarks = {
    0x0302: {'a': 'â', 'e': 'ê', 'o': 'ô'},
    0x0306: {'a': 'ă'},
    0x031B: {'o': 'ơ', 'u': 'ư'},
  };

  /// (chữ đã bỏ thanh nhưng giữ mũ/móc/đ, các thanh): không phụ thuộc NFC/NFD
  /// hay vị trí đặt dấu thanh ("thuỷ" = "thủy").
  static (String, String) _key(String w) {
    final base = <String>[];
    final tones = <int>[];
    for (final r in w.runes) {
      final tone = _toneMarks[r];
      if (tone != null) {
        tones.add(tone);
        continue;
      }
      final shaped = base.isEmpty ? null : _shapeMarks[r]?[base.last];
      if (shaped != null) {
        base.last = shaped;
        continue;
      }
      final letter = _letters[r];
      if (letter == null) {
        base.add(String.fromCharCode(r));
        continue;
      }
      base.add(letter.$1);
      if (letter.$2 > 0) tones.add(letter.$2);
    }
    return (base.join(), (tones..sort()).join(','));
  }

  /// So từng từ: từ gõ không dấu khớp mọi dạng có dấu, từ có dấu phải đúng dấu
  /// ("xem sổ" khác "xem số", "cậu có" khác "cầu cơ").
  static bool _same(String q, String t) {
    final plain = TextNormalizer.plain(q);
    if (plain != TextNormalizer.plain(t)) return false;
    return plain == q || _key(q) == _key(t);
  }

  bool refuses(String question) {
    final q = _words(question);
    return _terms.any((t) {
      for (var i = 0; i + t.length <= q.length; i++) {
        var j = 0;
        while (j < t.length && _same(q[i + j], t[j])) {
          j++;
        }
        if (j == t.length) return true;
      }
      return false;
    });
  }
}
