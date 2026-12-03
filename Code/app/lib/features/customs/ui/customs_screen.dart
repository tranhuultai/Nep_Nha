import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Card;
import 'package:nepnha/app/failure_messages.dart';
import 'package:nepnha/app/theme.dart';
import 'package:nepnha_core/nepnha_core.dart';

import '../controller/customs_controller.dart';
import 'card_detail_screen.dart';
import 'qa_screen.dart';
import 'strings_vi.dart';

class CustomsScreen extends ConsumerWidget {
  const CustomsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(customsControllerProvider);
    return Scaffold(
      key: const Key('stub-customs'),
      appBar: AppBar(title: const Text(CustomsStrings.title)),
      body: async.when(
        loading: () => const Center(
          child: Text(CustomsStrings.loading, key: Key('customs-loading')),
        ),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              failureMessage(Unknown(e)),
              key: const Key('customs-error'),
            ),
          ),
        ),
        data: (s) => _Body(state: s),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.state});

  final CustomsState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(customsControllerProvider.notifier);
    final text = Theme.of(context).textTheme;

    Widget chip(String? slug, String label) => Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ConstrainedBox(
        key: Key('customs-topic-${slug ?? 'all'}'),
        constraints: const BoxConstraints(minHeight: kMinTouchTarget),
        child: ChoiceChip(
          label: Text(label),
          selected: state.topic == slug,
          onSelected: (_) => controller.setTopic(slug),
        ),
      ),
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            label: CustomsStrings.searchHint,
            child: TextField(
              key: const Key('customs-search'),
              onChanged: controller.setQuery,
              decoration: const InputDecoration(
                hintText: CustomsStrings.searchHint,
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                chip(null, CustomsStrings.allTopics),
                for (final e in CustomsStrings.topics.entries)
                  chip(e.key, e.value),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Material(
            color: Theme.of(context).colorScheme.secondaryContainer,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              key: const Key('customs-qa-entry'),
              borderRadius: BorderRadius.circular(12),
              onTap: () => Navigator.of(
                context,
              ).push(MaterialPageRoute<void>(builder: (_) => const QaScreen())),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: kMinTouchTarget),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        CustomsStrings.qaEntryTitle,
                        style: text.titleMedium,
                      ),
                      Text(
                        CustomsStrings.qaEntrySubtitle,
                        style: text.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (state.cards.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                state.query.isEmpty && state.topic == null
                    ? CustomsStrings.emptyAll
                    : CustomsStrings.emptyNoMatch,
                key: const Key('customs-empty'),
                style: text.bodyLarge,
              ),
            ),
          for (final c in state.cards) _CardTile(card: c),
        ],
      ),
    );
  }
}

class _CardTile extends StatelessWidget {
  const _CardTile({required this.card});

  final Card card;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final first = card.citations.isEmpty ? null : card.citations.first.source;
    // Bậc cao nhất (A trước) trong các nguồn của thẻ.
    final tier = card.citations.isEmpty
        ? null
        : card.citations
              .map((c) => c.source.tier)
              .reduce((a, b) => a.index <= b.index ? a : b);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        key: Key('customs-card-${card.id}'),
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => CardDetailScreen(card: card),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [
                    CustomsStrings.topicLabel(card.topic),
                    if (tier != null)
                      CustomsStrings.sourceTier(tier.name.toUpperCase()),
                  ].join(' · '),
                  style: text.labelMedium,
                ),
                Text(
                  card.title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleMedium,
                ),
                Text(
                  card.answer,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodyMedium,
                ),
                if (first != null)
                  Text(
                    first.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
