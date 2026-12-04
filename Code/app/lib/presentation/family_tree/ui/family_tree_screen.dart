import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/failure_messages.dart';
import 'package:nepnha/app/paths.dart';
import 'package:nepnha_core/nepnha_core.dart' hide Card;

import '../../person/ui/quick_add_sheet.dart';
import '../controller/family_tree_controller.dart';
import 'strings_vi.dart';

/// Màn Gia phả (story 2.6): danh sách lồng theo đời hoặc theo nhánh.
class FamilyTreeScreen extends ConsumerWidget {
  const FamilyTreeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(familyTreeDataProvider);
    final mode = ref.watch(familyTreeModeProvider);
    return Scaffold(
      key: const Key('stub-family-tree'),
      appBar: AppBar(title: const Text(FamilyTreeStrings.title)),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('tree-add'),
        onPressed: () => showQuickAddSheet(context),
        icon: const Icon(Icons.person_add),
        label: const Text(FamilyTreeStrings.addMember),
      ),
      body: switch (data) {
        AsyncData(:final value) => _body(context, ref, value, mode),
        AsyncError(:final error) => Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            failureMessage(error is NepNhaFailure ? error : Unknown(error)),
            key: const Key('tree-error'),
          ),
        ),
        _ => const Padding(
          padding: EdgeInsets.all(16),
          child: Text(FamilyTreeStrings.loading, key: Key('tree-loading')),
        ),
      },
    );
  }

  Widget _body(BuildContext context, WidgetRef ref, TreeData d, TreeMode mode) {
    final s = d.snapshot;
    String name(Person? p) => p == null
        ? FamilyTreeStrings.unknownName
        : p.isUnknownName || p.fullName.trim().isEmpty
        ? FamilyTreeStrings.unknownName
        : p.fullName;
    final groups = groupTree(d.graph, mode);
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
      children: [
        SegmentedButton<TreeMode>(
          key: const Key('tree-mode'),
          segments: const [
            ButtonSegment(
              value: TreeMode.generation,
              label: Text(FamilyTreeStrings.byGeneration),
            ),
            ButtonSegment(
              value: TreeMode.branch,
              label: Text(FamilyTreeStrings.byBranch),
            ),
          ],
          selected: {mode},
          onSelectionChanged: (v) =>
              ref.read(familyTreeModeProvider.notifier).set(v.first),
        ),
        const SizedBox(height: 8),
        if (s.persons.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(FamilyTreeStrings.empty, key: Key('tree-empty')),
          ),
        for (final g in groups)
          Card(
            key: Key('tree-group-${g.key}'),
            child: ExpansionTile(
              initiallyExpanded: true,
              title: Text(
                g.branch != null
                    ? FamilyTreeStrings.branch(name(s.personById(g.branch!)))
                    : g.generation == null
                    ? FamilyTreeStrings.unknownGeneration
                    : FamilyTreeStrings.generation(g.generation!),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              children: [
                for (final n in g.nodes)
                  _PersonTile(
                    node: n,
                    title: name(n.person),
                    spouses: [
                      for (final sp in spousesOf(s, n.person.id)) name(sp),
                    ],
                    parents: [
                      if (n.person.fatherId != null)
                        name(s.personById(n.person.fatherId!)),
                      if (n.person.motherId != null)
                        name(s.personById(n.person.motherId!)),
                    ],
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _PersonTile extends StatelessWidget {
  const _PersonTile({
    required this.node,
    required this.title,
    required this.spouses,
    required this.parents,
  });

  final FamilyNode node;
  final String title;
  final List<String> spouses;
  final List<String> parents;

  @override
  Widget build(BuildContext context) {
    final p = node.person;
    return ListTile(
      key: Key('tree-person-${p.id}'),
      minVerticalPadding: 12,
      title: Text(p.isSelf ? '$title (${FamilyTreeStrings.self})' : title),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (spouses.isNotEmpty)
            Text('${FamilyTreeStrings.spouse}: ${spouses.join(', ')}'),
          if (parents.isNotEmpty)
            Text('${FamilyTreeStrings.parents}: ${parents.join(' và ')}'),
          if (node.needsInfo)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Chip(
                key: Key('tree-needs-info-${p.id}'),
                label: const Text(FamilyTreeStrings.needsInfo),
                visualDensity: VisualDensity.compact,
              ),
            ),
        ],
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => context.push('${AppPaths.person}?id=${p.id}'),
    );
  }
}
