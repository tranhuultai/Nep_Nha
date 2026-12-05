import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/failure_messages.dart';
import 'package:nepnha_core/nepnha_core.dart';

import '../controller/kinship_controller.dart';
import 'strings_vi.dart';

/// Màn Xưng hô (story 4.3). [from], [to] lấy từ `/kinship?from=&to=`; id lạ coi như chưa chọn.
class KinshipScreen extends ConsumerStatefulWidget {
  const KinshipScreen({super.key, this.from, this.to});

  final String? from;
  final String? to;

  @override
  ConsumerState<KinshipScreen> createState() => _KinshipScreenState();
}

class _KinshipScreenState extends ConsumerState<KinshipScreen> {
  late String? _from = widget.from;
  late String? _to = widget.to;
  Region? _region;

  String _name(Person p) => p.isUnknownName || p.fullName.trim().isEmpty
      ? KinshipStrings.unknownName
      : p.fullName;

  @override
  Widget build(BuildContext context) {
    final family = ref.watch(kinshipFamilyProvider);
    return Scaffold(
      key: const Key('stub-kinship'),
      appBar: AppBar(title: const Text(KinshipStrings.title)),
      body: switch (family) {
        AsyncData(:final value) => _body(context, value),
        AsyncError(:final error) => _message(
          'kinship-error',
          failureMessage(error is NepNhaFailure ? error : Unknown(error)),
        ),
        _ => _message('kinship-loading', KinshipStrings.loading),
      },
    );
  }

  Widget _message(String key, String text) => Padding(
    padding: const EdgeInsets.all(16),
    child: Text(text, key: Key(key)),
  );

  Widget _body(BuildContext context, FamilySnapshot snapshot) {
    if (snapshot.persons.isEmpty) {
      return _message('kinship-empty', KinshipStrings.empty);
    }
    final text = Theme.of(context).textTheme;
    final people = [...snapshot.persons]
      ..sort((a, b) => _name(a).compareTo(_name(b)));
    final from = snapshot.personById(_from ?? '') == null ? null : _from;
    final to = snapshot.personById(_to ?? '') == null ? null : _to;
    final region = _region ?? snapshot.household.regionDefault;

    Widget picker(
      String key,
      String label,
      String? value,
      void Function(String?) set,
    ) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: text.titleMedium),
        DropdownButton<String>(
          key: Key(key),
          isExpanded: true,
          value: value,
          hint: const Text(KinshipStrings.pick),
          items: [
            for (final p in people)
              DropdownMenuItem(
                key: Key('kinship-person-${p.id}'),
                value: p.id,
                child: Text(_name(p), overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (id) => setState(() => set(id)),
        ),
      ],
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(KinshipStrings.regionLabel, style: text.titleMedium),
          Wrap(
            spacing: 8,
            children: [
              for (final (r, key, label) in [
                (Region.north, 'kinship-region-north', KinshipStrings.north),
                (Region.south, 'kinship-region-south', KinshipStrings.south),
              ])
                ChoiceChip(
                  key: Key(key),
                  label: Text(label),
                  selected: region == r,
                  onSelected: (_) => setState(() => _region = r),
                ),
            ],
          ),
          const SizedBox(height: 16),
          picker(
            'kinship-from',
            KinshipStrings.fromLabel,
            from,
            (id) => _from = id,
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const Key('kinship-swap'),
              onPressed: () => setState(() {
                final t = _from;
                _from = _to;
                _to = t;
              }),
              icon: const Icon(Icons.swap_vert),
              label: const Text(KinshipStrings.swap),
            ),
          ),
          picker('kinship-to', KinshipStrings.toLabel, to, (id) => _to = id),
          const SizedBox(height: 24),
          _result(snapshot, from, to, region, text),
          const SizedBox(height: 24),
          Text(
            region == Region.north
                ? KinshipStrings.noteNorth
                : KinshipStrings.noteSouth,
            key: const Key('kinship-note'),
            style: text.bodyMedium,
          ),
        ],
      ),
    );
  }

  Widget _result(
    FamilySnapshot snapshot,
    String? from,
    String? to,
    Region region,
    TextTheme text,
  ) {
    if (from == null || to == null) {
      return const Text(KinshipStrings.pickBoth, key: Key('kinship-pick-both'));
    }
    if (from == to) {
      return const Text(
        KinshipStrings.samePerson,
        key: Key('kinship-same-person'),
      );
    }
    final a = _name(snapshot.personById(from)!);
    final b = _name(snapshot.personById(to)!);
    return switch (ref.watch(
      kinshipResultProvider(fromId: from, toId: to, region: region),
    )) {
      Ok(:final value) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            KinshipStrings.calls(a, b, value.fromCallsTo),
            key: const Key('kinship-from-calls-to'),
            style: text.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            KinshipStrings.calls(b, a, value.toCallsFrom),
            key: const Key('kinship-to-calls-from'),
            style: text.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            KinshipStrings.relation(b, a, value.explanation),
            key: const Key('kinship-explanation'),
            style: text.bodyLarge,
          ),
        ],
      ),
      _ => const Text(
        KinshipStrings.unsupported,
        key: Key('kinship-unsupported'),
      ),
    };
  }
}
