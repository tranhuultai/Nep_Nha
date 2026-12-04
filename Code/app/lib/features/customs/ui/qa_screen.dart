import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' hide Card;
import 'package:nepnha/app/failure_messages.dart';
import 'package:nepnha_core/nepnha_core.dart';

import '../controller/qa_controller.dart';
import 'card_detail_screen.dart';
import 'strings_vi.dart';

class QaScreen extends ConsumerStatefulWidget {
  const QaScreen({super.key});

  @override
  ConsumerState<QaScreen> createState() => _QaScreenState();
}

class _QaScreenState extends ConsumerState<QaScreen> {
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _ask(String q) {
    _input.text = q;
    ref.read(qaControllerProvider.notifier).ask(q);
  }

  void _open(Card card) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => CardDetailScreen(card: card)));

  @override
  Widget build(BuildContext context) {
    final outcome = ref.watch(qaControllerProvider);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text(CustomsStrings.qaTitle)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const Key('qa-input'),
              controller: _input,
              textInputAction: TextInputAction.send,
              onSubmitted: _ask,
              decoration: const InputDecoration(
                hintText: CustomsStrings.qaInputHint,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('qa-submit'),
              onPressed: () => _ask(_input.text),
              child: const Text(CustomsStrings.qaSubmit),
            ),
            const SizedBox(height: 16),
            if (outcome != null)
              switch (outcome.result) {
                Ok(value: Answer(:final card)) => Material(
                  key: const Key('qa-answer'),
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _open(card),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(card.title, style: text.titleMedium),
                          Text(card.answer, style: text.bodyLarge),
                          Text(
                            CustomsStrings.qaWithSource,
                            style: text.labelMedium,
                          ),
                          for (final c in card.citations)
                            Text(c.source.title, style: text.bodyMedium),
                        ],
                      ),
                    ),
                  ),
                ),
                Ok(value: Suggestions(:final questions)) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      CustomsStrings.qaSuggestionsHeading,
                      style: text.titleMedium,
                    ),
                    for (var i = 0; i < questions.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: OutlinedButton(
                          key: Key('qa-suggestion-$i'),
                          onPressed: () => _ask(questions[i]),
                          child: Text(questions[i]),
                        ),
                      ),
                  ],
                ),
                Ok(value: Refused()) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Column(
                      key: const Key('qa-refused'),
                      children: [
                        Text(
                          failureMessage(const RefusedTopic()),
                          style: text.bodyLarge,
                        ),
                      ],
                    ),
                    if (outcome.boundaryCard != null)
                      TextButton(
                        key: const Key('qa-refused-open-card'),
                        onPressed: () => _open(outcome.boundaryCard!),
                        child: const Text(CustomsStrings.qaOpenBoundaryCard),
                      ),
                  ],
                ),
                Err(:final failure) => Padding(
                  key: Key(
                    failure is NoSourcedAnswer ? 'qa-no-source' : 'qa-error',
                  ),
                  padding: EdgeInsets.zero,
                  child: Text(failureMessage(failure), style: text.bodyLarge),
                ),
              },
          ],
        ),
      ),
    );
  }
}
