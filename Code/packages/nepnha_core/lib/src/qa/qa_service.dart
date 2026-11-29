import 'package:equatable/equatable.dart';

import '../models/content.dart';
import '../ports/content_reader.dart';
import '../result/failures.dart';
import '../result/result.dart';
import 'refusal_filter.dart';
import 'text_normalizer.dart';

sealed class QaReply extends Equatable {
  const QaReply();
}

/// Độ khớp >= answerThreshold: trả thẻ (kèm nguồn).
final class Answer extends QaReply {
  const Answer(this.card);
  final Card card;
  @override
  List<Object?> get props => [card];
}

/// Độ khớp từ suggestThreshold đến dưới answerThreshold: tối đa 3 câu đã có thẻ.
final class Suggestions extends QaReply {
  const Suggestions(this.questions);
  final List<String> questions;
  @override
  List<Object?> get props => [questions];
}

/// Câu hỏi bói toán/xem ngày...: dẫn tới thẻ ranh giới.
final class Refused extends QaReply {
  const Refused(this.boundaryCardId);
  final String boundaryCardId;
  @override
  List<Object?> get props => [boundaryCardId];
}

final class QaService {
  QaService(this._reader, this._filter);

  /// Hiệu chỉnh trên bộ 6.2 (AC#4); ghi giá trị cuối vào decision-log.
  static const double answerThreshold = 0.6;
  static const double suggestThreshold = 0.34;

  final ContentReader _reader;
  final RefusalFilter _filter;

  Result<QaReply> ask(String question) {
    final q = question.trim();
    if (q.isEmpty) return const Err(NoSourcedAnswer());
    if (_filter.refuses(q)) {
      return const Ok(Refused(RefusalFilter.boundaryCardId));
    }

    final hits = [
      for (final h in _reader.search(TextNormalizer.plain(q), q))
        if (h.score >= suggestThreshold) h,
    ]..sort((a, b) => b.score.compareTo(a.score));
    if (hits.isEmpty) return const Err(NoSourcedAnswer());
    if (hits.first.score >= answerThreshold) {
      return Ok(Answer(_reader.card(hits.first.cardId)));
    }
    return Ok(Suggestions([for (final h in hits.take(3)) h.question]));
  }
}
