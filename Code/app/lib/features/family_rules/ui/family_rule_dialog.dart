import 'package:material_ui/material_ui.dart';
import 'package:nepnha_core/nepnha_core.dart';

import 'strings_vi.dart';

/// Hỏi quy tắc nhà khi lõi trả [NeedsFamilyRule] (lần đầu gặp năm bị ảnh hưởng).
/// Trả nếp nhà mới khi bấm Lưu; Để sau hoặc Back trả `null`.
Future<FamilyRules?> askFamilyRule(
  BuildContext context,
  NeedsFamilyRule need,
  FamilyRules current,
) => switch (need.kind) {
  FamilyRuleKind.day30 => _day30(
    context,
    current,
    FamilyRulesStrings.day30Question(need.lunarYear, need.suggested.month),
    FamilyRulesStrings.day29OfMonth(need.suggested.month),
  ),
  FamilyRuleKind.leapMonth => _leap(
    context,
    current,
    FamilyRulesStrings.leapQuestion(need.lunarYear, need.suggested.month),
  ),
};

/// Chọn quy tắc nhà [kind] từ màn Nếp nhà.
Future<FamilyRules?> chooseFamilyRule(
  BuildContext context,
  FamilyRuleKind kind,
  FamilyRules current,
) => switch (kind) {
  FamilyRuleKind.day30 => _day30(
    context,
    current,
    null,
    FamilyRulesStrings.lastDayOfMonth,
  ),
  FamilyRuleKind.leapMonth => _leap(context, current, null),
};

Future<FamilyRules?> _day30(
  BuildContext context,
  FamilyRules current,
  String? question,
  String lastDayLabel,
) async {
  final v = await _show(
    context,
    title: FamilyRulesStrings.day30,
    question: question,
    initial: current.day30Rule ?? Day30Rule.lastDayOfMonth,
    options: [
      (Day30Rule.lastDayOfMonth, lastDayLabel),
      (Day30Rule.firstDayOfNextMonth, FamilyRulesStrings.firstDayOfNextMonth),
    ],
  );
  return v == null ? null : current.copyWith(day30Rule: v);
}

Future<FamilyRules?> _leap(
  BuildContext context,
  FamilyRules current,
  String? question,
) async {
  final v = await _show(
    context,
    title: FamilyRulesStrings.leapMonth,
    question: question,
    initial: current.leapMonthRule ?? LeapMonthRule.regularMonth,
    options: [
      (LeapMonthRule.regularMonth, FamilyRulesStrings.regularMonth),
      (
        LeapMonthRule.leapMonthWhenPresent,
        FamilyRulesStrings.leapMonthWhenPresent,
      ),
    ],
  );
  return v == null ? null : current.copyWith(leapMonthRule: v);
}

Future<T?> _show<T extends Enum>(
  BuildContext context, {
  required String title,
  required String? question,
  required T initial,
  required List<(T, String)> options,
}) => showDialog<T>(
  context: context,
  builder: (_) => _RuleDialog<T>(
    title: title,
    question: question,
    initial: initial,
    options: options,
  ),
);

class _RuleDialog<T extends Enum> extends StatefulWidget {
  const _RuleDialog({
    required this.title,
    required this.question,
    required this.initial,
    required this.options,
  });

  final String title;
  final String? question;
  final T initial;
  final List<(T, String)> options;

  @override
  State<_RuleDialog<T>> createState() => _RuleDialogState<T>();
}

class _RuleDialogState<T extends Enum> extends State<_RuleDialog<T>> {
  late T _value = widget.initial;

  @override
  Widget build(BuildContext context) => AlertDialog(
    key: const Key('family-rule-dialog'),
    scrollable: true,
    title: Text(widget.title),
    content: RadioGroup<T>(
      groupValue: _value,
      onChanged: (v) => setState(() => _value = v ?? _value),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.question != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(widget.question!),
            ),
          for (final (v, label) in widget.options)
            RadioListTile<T>(
              key: Key('family-rule-option-${v.name}'),
              value: v,
              title: Text(label),
              contentPadding: EdgeInsets.zero,
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        key: const Key('family-rule-cancel'),
        onPressed: () => Navigator.of(context).pop(),
        child: const Text(FamilyRulesStrings.later),
      ),
      FilledButton(
        key: const Key('family-rule-save'),
        onPressed: () => Navigator.of(context).pop(_value),
        child: const Text(FamilyRulesStrings.save),
      ),
    ],
  );
}
