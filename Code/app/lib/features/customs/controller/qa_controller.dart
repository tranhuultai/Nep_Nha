import 'package:nepnha_core/nepnha_core.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/content_repository.dart';

part 'qa_controller.g.dart';

class QaOutcome {
  const QaOutcome(this.result, {this.boundaryCard});

  final Result<QaReply> result;

  /// Thẻ ranh giới, chỉ có khi có trong DB.
  final Card? boundaryCard;
}

@riverpod
class QaController extends _$QaController {
  /// null: chưa hỏi.
  @override
  QaOutcome? build() => null;

  Future<void> ask(String question) async {
    try {
      final repo = await ref.read(contentReaderProvider.future);
      final result = QaService(
        repo,
        RefusalFilter(repo.refusalTerms()),
      ).ask(question);
      state = QaOutcome(
        result,
        boundaryCard: repo.findCard(RefusalFilter.boundaryCardId),
      );
    } catch (e) {
      state = QaOutcome(Err(Unknown(e)));
    }
  }
}
