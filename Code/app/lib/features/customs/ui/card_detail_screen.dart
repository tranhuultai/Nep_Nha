import 'package:material_ui/material_ui.dart' hide Card;
import 'package:nepnha_core/nepnha_core.dart';

import 'strings_vi.dart';

class CardDetailScreen extends StatelessWidget {
  const CardDetailScreen({super.key, required this.card});

  final Card card;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    // Mới nhất lên đầu.
    final revisions = [...card.revisions]
      ..sort((a, b) => b.date.compareTo(a.date));
    return Scaffold(
      appBar: AppBar(title: const Text(CustomsStrings.detailTitle)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              card.title,
              key: const Key('card-title'),
              style: text.titleLarge,
            ),
            const SizedBox(height: 12),
            Text(
              card.answer,
              key: const Key('card-answer'),
              style: text.bodyLarge,
            ),
            const SizedBox(height: 24),
            Text(CustomsStrings.sourcesHeading, style: text.titleMedium),
            for (var i = 0; i < card.citations.length; i++)
              _Block(
                key: Key('card-source-$i'),
                lines: [
                  CustomsStrings.sourceTier(
                    card.citations[i].source.tier.name.toUpperCase(),
                  ),
                  card.citations[i].source.title,
                  [
                    card.citations[i].source.publisher,
                    if (card.citations[i].source.year != null)
                      '${card.citations[i].source.year}',
                  ].join(', '),
                  card.citations[i].locator,
                ],
              ),
            if (card.regionalNotes != null) ...[
              const SizedBox(height: 24),
              Text(CustomsStrings.regionalHeading, style: text.titleMedium),
              _Block(
                key: const Key('card-regional'),
                lines: [card.regionalNotes!],
              ),
            ],
            if (revisions.isNotEmpty) ...[
              const SizedBox(height: 24),
              Text(CustomsStrings.revisionsHeading, style: text.titleMedium),
              for (var i = 0; i < revisions.length; i++)
                _Block(
                  key: Key('card-revision-$i'),
                  lines: [
                    '${revisions[i].date.day}/${revisions[i].date.month}/${revisions[i].date.year}',
                    revisions[i].summary,
                    if (revisions[i].by != null)
                      CustomsStrings.revisionBy(revisions[i].by!),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({super.key, required this.lines});

  final List<String> lines;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final l in lines)
          Text(l, style: Theme.of(context).textTheme.bodyMedium),
      ],
    ),
  );
}
