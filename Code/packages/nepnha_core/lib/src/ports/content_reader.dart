import 'package:equatable/equatable.dart';

import '../models/content.dart';

/// Một dòng khớp FTS5 trên câu hỏi mẫu của thẻ (ADR-010).
final class FtsHit extends Equatable {
  const FtsHit({
    required this.cardId,
    required this.question,
    required this.score,
  });

  final String cardId;
  final String question;

  /// Độ khớp 0..1 do adapter chuẩn hóa; QaService so với ngưỡng 0,34 và 0,6.
  final double score;

  @override
  List<Object?> get props => [cardId, question, score];
}

/// Lõi đọc content.db (chỉ đọc) qua port này (architecture.md §6.1).
abstract interface class ContentReader {
  List<FtsHit> search(String plain, String accented, {int limit = 20});

  /// [id] lấy từ [FtsHit.cardId] nên luôn có trong content.db.
  Card card(String id);
}
