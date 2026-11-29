/// Chuẩn hóa văn bản cho tìm kiếm (ADR-010): bỏ dấu, chữ thường, gộp khoảng trắng.
abstract final class TextNormalizer {
  // Nguyên âm (đã là chữ thường) -> mọi dạng có dấu dựng sẵn của nó.
  static const _accented = {
    'a': 'àáảãạăằắẳẵặâầấẩẫậ',
    'e': 'èéẻẽẹêềếểễệ',
    'i': 'ìíỉĩị',
    'o': 'òóỏõọôồốổỗộơờớởỡợ',
    'u': 'ùúủũụưừứửữự',
    'y': 'ỳýỷỹỵ',
    'd': 'đ',
  };

  static final Map<int, String> _fold = {
    for (final e in _accented.entries)
      for (final r in e.value.runes) r: e.key,
  };

  static final _whitespace = RegExp(r'\s+');

  /// "Bàn thờ" -> "ban tho". Xử lý cả dạng dựng sẵn (NFC) lẫn tổ hợp (NFD).
  static String plain(String input) {
    final out = StringBuffer();
    for (final r in input.toLowerCase().runes) {
      // Bỏ dấu tổ hợp rời (U+0300..U+036F) của dạng NFD.
      if (r >= 0x0300 && r <= 0x036F) continue;
      out.write(_fold[r] ?? String.fromCharCode(r));
    }
    return out.toString().replaceAll(_whitespace, ' ').trim();
  }
}
