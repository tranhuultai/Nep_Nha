import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/failure_messages.dart';
import 'package:nepnha/app/paths.dart';
import 'package:nepnha/presentation/recording/ui/recording_tile.dart';
import 'package:nepnha/presentation/recording/ui/strings_vi.dart';
import 'package:nepnha_core/nepnha_core.dart';

import '../controller/family_rules_controller.dart';
import 'family_rule_dialog.dart';
import 'strings_vi.dart';

/// Màn Nếp nhà (story 3.4): tiên thường, quy tắc ngày 30 và tháng nhuận,
/// lễ tết nhà làm, giờ nhắc, quy tắc riêng.
class FamilyRulesScreen extends ConsumerWidget {
  const FamilyRulesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(familyRulesSnapshotProvider);
    return Scaffold(
      key: const Key('stub-family-rules'),
      appBar: AppBar(title: const Text(FamilyRulesStrings.title)),
      body: switch (data) {
        AsyncValue(:final value?) => _RulesList(snapshot: value),
        AsyncError(:final error) => Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(failureMessage(Unknown(error))),
          ),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _RulesList extends ConsumerWidget {
  const _RulesList({required this.snapshot});

  final FamilySnapshot snapshot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rules = snapshot.familyRules;
    ref.watch(familyRulesControllerProvider); // giữ controller sống khi màn mở
    final controller = ref.read(familyRulesControllerProvider.notifier);

    Future<void> save(Future<Result<void>> pending) async {
      final result = await pending;
      if (result case Err(:final failure) when context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failureMessage(failure))));
      }
    }

    Future<void> choose(FamilyRuleKind kind) async {
      final next = await chooseFamilyRule(context, kind, rules);
      if (next == null) return;
      await save(
        controller.updateRules(
          (r) => switch (kind) {
            FamilyRuleKind.day30 => r.copyWith(day30Rule: next.day30Rule),
            FamilyRuleKind.leapMonth => r.copyWith(
              leapMonthRule: next.leapMonthRule,
            ),
          },
        ),
      );
    }

    Future<void> pickHour() async {
      final h = await showDialog<int>(
        context: context,
        builder: (context) => SimpleDialog(
          title: const Text(FamilyRulesStrings.reminderHour),
          children: [
            for (var h = 0; h < 24; h++)
              SimpleDialogOption(
                key: Key('reminder-hour-$h'),
                onPressed: () => Navigator.of(context).pop(h),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(FamilyRulesStrings.hour(h)),
                ),
              ),
          ],
        ),
      );
      if (h == null) return;
      await save(controller.updateRules((r) => r.copyWith(reminderHour: h)));
    }

    Future<void> addCustom() async {
      final r = await showDialog<(String, String)>(
        context: context,
        builder: (_) => const _CustomRuleDialog(),
      );
      if (r == null) return;
      await save(
        controller.saveCustomRule(
          householdId: rules.householdId,
          title: r.$1,
          body: r.$2,
        ),
      );
    }

    return ListView(
      children: [
        SwitchListTile(
          key: const Key('rules-tien-thuong'),
          title: const Text(FamilyRulesStrings.tienThuong),
          value: rules.tienThuongEnabled,
          onChanged: (v) => save(
            controller.updateRules((r) => r.copyWith(tienThuongEnabled: v)),
          ),
        ),
        ListTile(
          key: const Key('rules-day30'),
          title: const Text(FamilyRulesStrings.day30),
          subtitle: Text(switch (rules.day30Rule) {
            null => FamilyRulesStrings.notChosen,
            Day30Rule.lastDayOfMonth => FamilyRulesStrings.lastDayOfMonth,
            Day30Rule.firstDayOfNextMonth =>
              FamilyRulesStrings.firstDayOfNextMonth,
          }),
          onTap: () => choose(FamilyRuleKind.day30),
        ),
        ListTile(
          key: const Key('rules-leap-month'),
          title: const Text(FamilyRulesStrings.leapMonth),
          subtitle: Text(switch (rules.leapMonthRule) {
            null => FamilyRulesStrings.notChosen,
            LeapMonthRule.regularMonth => FamilyRulesStrings.regularMonth,
            LeapMonthRule.leapMonthWhenPresent =>
              FamilyRulesStrings.leapMonthWhenPresent,
          }),
          onTap: () => choose(FamilyRuleKind.leapMonth),
        ),
        const _Heading(FamilyRulesStrings.holidaysHeading),
        for (final (id, label) in FamilyRulesStrings.holidays)
          CheckboxListTile(
            key: Key('rules-holiday-$id'),
            title: Text(label),
            value: rules.holidaysEnabled.contains(id),
            onChanged: (on) => save(
              controller.updateRules(
                (r) => r.copyWith(
                  holidaysEnabled: [
                    for (final e in r.holidaysEnabled)
                      if (e != id) e,
                    if (on ?? false) id,
                  ],
                ),
              ),
            ),
          ),
        ListTile(
          key: const Key('rules-reminder-hour'),
          title: const Text(FamilyRulesStrings.reminderHour),
          subtitle: Text(FamilyRulesStrings.hour(rules.reminderHour)),
          onTap: pickHour,
        ),
        const _Heading(FamilyRulesStrings.customHeading),
        for (final c in snapshot.customRules)
          ListTile(
            key: Key('custom-rule-${c.id}'),
            title: Text(c.title),
            subtitle: c.body.isEmpty ? null : Text(c.body),
            trailing: IconButton(
              key: Key('custom-rule-delete-${c.id}'),
              tooltip: FamilyRulesStrings.delete,
              icon: const Icon(Icons.delete_outline),
              onPressed: () => save(controller.deleteCustomRule(c.id)),
            ),
          ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: OutlinedButton.icon(
            key: const Key('custom-rule-add'),
            onPressed: addCustom,
            icon: const Icon(Icons.add),
            label: const Text(FamilyRulesStrings.customAdd),
          ),
        ),
        // 5.2 AC5: lời kể đã ghi.
        const _Heading(RecordingStrings.recorded),
        if (snapshot.recordings.isEmpty)
          const ListTile(title: Text(RecordingStrings.noneRecorded)),
        for (final r in [
          ...snapshot.recordings,
        ]..sort((a, b) => b.createdAt.compareTo(a.createdAt)))
          RecordingTile(recording: r, snapshot: snapshot),
        Padding(
          padding: const EdgeInsets.all(16),
          child: OutlinedButton.icon(
            key: const Key('rules-record'),
            onPressed: () => context.push(AppPaths.recording),
            icon: const Icon(Icons.mic_none),
            label: const Text(RecordingStrings.title),
          ),
        ),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );
}

/// Hộp nhập quy tắc riêng; trả (tiêu đề, nội dung) khi tiêu đề không rỗng.
class _CustomRuleDialog extends StatefulWidget {
  const _CustomRuleDialog();

  @override
  State<_CustomRuleDialog> createState() => _CustomRuleDialogState();
}

class _CustomRuleDialogState extends State<_CustomRuleDialog> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  bool _missingTitle = false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text(FamilyRulesStrings.customAdd),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          key: const Key('custom-rule-title'),
          controller: _title,
          decoration: InputDecoration(
            labelText: FamilyRulesStrings.customTitle,
            errorText: _missingTitle
                ? FamilyRulesStrings.customTitleRequired
                : null,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('custom-rule-body'),
          controller: _body,
          minLines: 2,
          maxLines: 5,
          decoration: const InputDecoration(
            labelText: FamilyRulesStrings.customBody,
          ),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text(FamilyRulesStrings.cancel),
      ),
      FilledButton(
        key: const Key('custom-rule-save'),
        onPressed: () {
          if (_title.text.trim().isEmpty) {
            setState(() => _missingTitle = true);
            return;
          }
          Navigator.of(context).pop((_title.text, _body.text));
        },
        child: const Text(FamilyRulesStrings.save),
      ),
    ],
  );
}
