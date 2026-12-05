import '../models/content.dart';
import 'text_normalizer.dart';

/// Lý do thẻ không được phát hành (BR-08).
enum PublishRejection {
  noQualifiedSource,
  noReviewer,
  selfReviewed,
  unresolvedTodo,
}

final class RejectedCard {
  const RejectedCard(this.card, this.reasons);

  final Card card;
  final List<PublishRejection> reasons;
}

final class PublishReport {
  const PublishReport({required this.published, required this.rejected});

  final List<Card> published;
  final List<RejectedCard> rejected;
}

/// Cổng phát hành: thẻ cần >= 1 nguồn bậc A/B và người duyệt khác người soạn.
/// Nhóm 2 người (decision-log 05/12/2026): người soạn được tự duyệt khi ghi rõ
/// `reviewed_by: <tên> (tự duyệt)`; ghi trùng tên mà không có [selfReviewMark] vẫn bị loại.
abstract final class PublishGate {
  static const selfReviewMark = '(tự duyệt)';

  static bool isPublishable(Card card) => rejections(card).isEmpty;

  // Giống cách bắt TODO của mẫu văn khấn (tools/lib/content_builder.dart).
  static final _todo = RegExp(r'\bTODO\b');

  /// Rỗng khi thẻ đạt cổng.
  static List<PublishRejection> rejections(Card card) {
    final reviewer = card.reviewedBy;
    final texts = [
      card.title,
      card.answer,
      ...card.sampleQuestions,
      ?card.regionalNotes,
      card.author,
      ?reviewer,
      for (final c in card.citations) ...[
        c.locator,
        c.source.title,
        c.source.publisher,
      ],
    ];
    return [
      if (!card.citations.any(
        (c) => c.source.tier == SourceTier.a || c.source.tier == SourceTier.b,
      ))
        PublishRejection.noQualifiedSource,
      if (reviewer == null || reviewer.trim().isEmpty)
        PublishRejection.noReviewer
      else if (samePerson(reviewer, card.author))
        PublishRejection.selfReviewed,
      if (texts.any(_todo.hasMatch)) PublishRejection.unresolvedTodo,
    ];
  }

  /// Cùng một người dù khác hoa thường, dấu, khoảng trắng hay NFC/NFD.
  static bool samePerson(String a, String b) =>
      TextNormalizer.plain(a) == TextNormalizer.plain(b);

  /// Tách thẻ đạt và thẻ bị loại, giữ thứ tự đầu vào.
  static PublishReport partition(Iterable<Card> cards) {
    final published = <Card>[];
    final rejected = <RejectedCard>[];
    for (final c in cards) {
      final r = rejections(c);
      r.isEmpty ? published.add(c) : rejected.add(RejectedCard(c, r));
    }
    return PublishReport(published: published, rejected: rejected);
  }
}
