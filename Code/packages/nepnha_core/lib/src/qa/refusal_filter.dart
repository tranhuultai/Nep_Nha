import 'text_normalizer.dart';

/// Từ chối bói toán, xem ngày, tử vi, giải hạn (BR-10). Danh sách do nơi gọi nạp.
final class RefusalFilter {
  RefusalFilter(Iterable<String> terms)
    : _terms = [
        for (final t in terms)
          if (TextNormalizer.plain(t).isNotEmpty) TextNormalizer.plain(t),
      ];

  /// Thẻ ranh giới nội dung (content/cards/ranh-gioi/).
  static const String boundaryCardId = 'ranh-gioi-noi-dung';

  final List<String> _terms;

  bool refuses(String question) {
    final q = TextNormalizer.plain(question);
    return _terms.any(q.contains);
  }
}
