import 'package:nepnha_core/nepnha_core.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/content_repository.dart';

part 'customs_controller.g.dart';

class CustomsState {
  const CustomsState({required this.query, this.topic, required this.cards});

  final String query;

  /// Slug chủ đề; null là Tất cả.
  final String? topic;
  final List<Card> cards;
}

@riverpod
class CustomsController extends _$CustomsController {
  @override
  Future<CustomsState> build() async {
    final repo = await ref.watch(contentReaderProvider.future);
    return CustomsState(query: '', cards: repo.browse());
  }

  void setQuery(String query) => _apply(query, state.requireValue.topic);

  void setTopic(String? topic) => _apply(state.requireValue.query, topic);

  void _apply(String query, String? topic) {
    final repo = ref.read(contentReaderProvider).requireValue;
    state = AsyncData(
      CustomsState(
        query: query,
        topic: topic,
        cards: repo.browse(query: query, topic: topic),
      ),
    );
  }
}
