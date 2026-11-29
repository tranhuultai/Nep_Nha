import '../models/content.dart';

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
abstract final class PublishGate {
  static bool isPublishable(Card card) => rejections(card).isEmpty;

  /// Rỗng khi thẻ đạt cổng.
  static List<PublishRejection> rejections(Card card) {
    final reviewer = card.reviewedBy;
    final texts = [
      card.title,
      card.answer,
      ...card.sampleQuestions,
      ?card.regionalNotes,
      for (final c in card.citations) c.locator,
    ];
    return [
      if (!card.citations.any(
        (c) => c.source.tier == SourceTier.a || c.source.tier == SourceTier.b,
      ))
        PublishRejection.noQualifiedSource,
      if (reviewer == null || reviewer.trim().isEmpty)
        PublishRejection.noReviewer
      else if (reviewer == card.author)
        PublishRejection.selfReviewed,
      if (texts.any((t) => t.contains('TODO(')))
        PublishRejection.unresolvedTodo,
    ];
  }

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
