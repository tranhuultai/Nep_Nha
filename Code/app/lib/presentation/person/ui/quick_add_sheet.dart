import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/failure_messages.dart';
import 'package:nepnha_core/nepnha_core.dart';

import '../controller/person_controller.dart';
import 'strings_vi.dart';

/// Mở hộp thêm nhanh (2.7 AC2); mặc định quan hệ với người "Tôi".
Future<void> showQuickAddSheet(BuildContext context, {String? fromId}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: QuickAddSheet(fromId: fromId),
      ),
    );

class QuickAddSheet extends ConsumerStatefulWidget {
  const QuickAddSheet({super.key, this.fromId});

  final String? fromId;

  @override
  ConsumerState<QuickAddSheet> createState() => _QuickAddSheetState();
}

class _QuickAddSheetState extends ConsumerState<QuickAddSheet> {
  String? _from;
  QuickRelation _rel = QuickRelation.father;
  final _name = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String _label(Person p) => p.isUnknownName || p.fullName.trim().isEmpty
      ? PersonStrings.unknownName
      : p.fullName;

  @override
  Widget build(BuildContext context) {
    final family = ref.watch(personFamilyProvider).value;
    if (family == null) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Text(PersonStrings.loading),
      );
    }
    final self = family.persons.where((p) => p.isSelf).firstOrNull;
    _from ??= widget.fromId ?? self?.id ?? family.persons.firstOrNull?.id;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          key: const Key('quick-add'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              PersonStrings.quickAddTitle,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: const Key('quick-from'),
              initialValue: _from,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: PersonStrings.quickFrom,
              ),
              items: [
                for (final p in family.persons)
                  DropdownMenuItem(value: p.id, child: Text(_label(p))),
              ],
              onChanged: (v) => setState(() => _from = v),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<QuickRelation>(
              key: const Key('quick-relation'),
              initialValue: _rel,
              decoration: const InputDecoration(
                labelText: PersonStrings.quickRelation,
              ),
              items: [
                for (final r in QuickRelation.values)
                  DropdownMenuItem(
                    key: Key('quick-rel-${r.name}'),
                    value: r,
                    child: Text(r.label),
                  ),
              ],
              onChanged: (v) => setState(() => _rel = v ?? _rel),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('quick-name'),
              controller: _name,
              decoration: const InputDecoration(
                labelText: PersonStrings.quickName,
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error!,
                  key: const Key('quick-error'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('quick-submit'),
              style: FilledButton.styleFrom(minimumSize: const Size(48, 56)),
              onPressed: _busy || _from == null ? null : _submit,
              child: const Text(PersonStrings.quickAdd),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    final r = await ref
        .read(personActionsProvider)
        .quickAdd(_from!, _rel, name: _name.text);
    if (!mounted) return;
    switch (r) {
      case Ok():
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text(PersonStrings.quickAdded)));
        Navigator.of(context).pop();
      case Err(:final failure):
        setState(() {
          _busy = false;
          _error = failureMessage(failure);
        });
    }
  }
}
