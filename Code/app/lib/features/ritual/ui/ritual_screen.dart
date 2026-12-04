import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/failure_messages.dart';
import 'package:nepnha_core/nepnha_core.dart';

import '../controller/ritual_controller.dart';
import 'strings_vi.dart';

final _slot = RegExp(r'\{\{(\w+)\}\}');

/// Màn Văn khấn (story 7.3): chọn mẫu, người khấn, người được cúng; ô tự điền tô màu, sửa tay được.
class RitualScreen extends ConsumerStatefulWidget {
  const RitualScreen({super.key});

  @override
  ConsumerState<RitualScreen> createState() => _RitualScreenState();
}

class _RitualScreenState extends ConsumerState<RitualScreen> {
  String? _template;
  String? _worshipper;
  String? _deceased;

  String _name(Person p) => p.isUnknownName || p.fullName.trim().isEmpty
      ? RitualStrings.unknownName
      : p.fullName;

  Widget _message(String key, String text) => Padding(
    padding: const EdgeInsets.all(16),
    child: Text(text, key: Key(key)),
  );

  Widget _error(Object e) => _message(
    'ritual-error',
    failureMessage(e is NepNhaFailure ? e : Unknown(e)),
  );

  @override
  Widget build(BuildContext context) {
    final templates = ref.watch(ritualTemplatesProvider);
    final family = ref.watch(ritualFamilyProvider);
    return Scaffold(
      key: const Key('stub-ritual'),
      appBar: AppBar(title: const Text(RitualStrings.title)),
      body: switch ((templates, family)) {
        (AsyncError(:final error), _) ||
        (_, AsyncError(:final error)) => _error(error),
        (AsyncData(value: final ts), _) when ts.isEmpty => _message(
          'ritual-none',
          RitualStrings.none,
        ),
        (AsyncData(value: final ts), AsyncData(value: final snap)) => _body(
          context,
          ts,
          snap,
        ),
        _ => _message('ritual-loading', RitualStrings.loading),
      },
    );
  }

  Widget _body(
    BuildContext context,
    List<RitualTemplate> templates,
    FamilySnapshot snapshot,
  ) {
    final text = Theme.of(context).textTheme;
    final people = [...snapshot.persons]
      ..sort((a, b) => _name(a).compareTo(_name(b)));
    final living = [
      for (final p in people)
        if (p.isLiving) p,
    ];
    final dead = [
      for (final p in people)
        if (!p.isLiving) p,
    ];
    final template = templates.any((t) => t.id == _template) ? _template : null;
    final worshipper = living.any((p) => p.id == _worshipper)
        ? _worshipper
        : null;
    final deceased = dead.any((p) => p.id == _deceased) ? _deceased : null;

    Widget picker(
      String key,
      String label,
      List<Person> list,
      String empty,
      String? value,
      void Function(String?) set,
    ) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: text.titleMedium),
        if (list.isEmpty)
          Text(empty, key: Key('$key-empty'))
        else
          DropdownButton<String>(
            key: Key(key),
            isExpanded: true,
            value: value,
            hint: const Text(RitualStrings.pick),
            items: [
              for (final p in list)
                DropdownMenuItem(
                  key: Key('ritual-person-${p.id}'),
                  value: p.id,
                  child: Text(_name(p), overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (id) => setState(() => set(id)),
          ),
      ],
    );

    final fill = ref.watch(
      ritualFillProvider(
        templateId: template,
        worshipperId: worshipper,
        deceasedId: deceased,
      ),
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(RitualStrings.templateLabel, style: text.titleMedium),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in templates)
                ChoiceChip(
                  key: Key('ritual-template-${t.id}'),
                  label: Text(t.title),
                  selected: template == t.id,
                  onSelected: (_) => setState(() => _template = t.id),
                ),
            ],
          ),
          const SizedBox(height: 16),
          picker(
            'ritual-worshipper',
            RitualStrings.worshipperLabel,
            living,
            RitualStrings.noLiving,
            worshipper,
            (id) => _worshipper = id,
          ),
          const SizedBox(height: 12),
          picker(
            'ritual-deceased',
            RitualStrings.deceasedLabel,
            dead,
            RitualStrings.noDeceased,
            deceased,
            (id) => _deceased = id,
          ),
          const SizedBox(height: 24),
          switch (fill) {
            null => const Text(
              RitualStrings.pickAll,
              key: Key('ritual-pick-all'),
            ),
            Ok(:final value) => _RitualEditor(
              key: ValueKey('$template|$worshipper|$deceased'),
              template: templates.firstWhere((t) => t.id == template),
              fill: value,
            ),
            Err(:final failure) => Text(
              failureMessage(failure),
              key: const Key('ritual-fill-error'),
            ),
          },
        ],
      ),
    );
  }
}

/// Văn khấn đã điền; mỗi chỗ trống có một ô sửa. Đổi mẫu hoặc người thì dựng lại từ đầu.
class _RitualEditor extends ConsumerStatefulWidget {
  const _RitualEditor({super.key, required this.template, required this.fill});

  final RitualTemplate template;
  final RitualFill fill;

  @override
  ConsumerState<_RitualEditor> createState() => _RitualEditorState();
}

class _RitualEditorState extends ConsumerState<_RitualEditor> {
  late final List<String> _keys = {
    for (final m in _slot.allMatches(widget.template.body)) m[1]!,
  }.toList();
  late final Map<String, TextEditingController> _edit = {
    for (final k in _keys)
      k: TextEditingController(text: widget.fill.fields[k]?.value ?? '')
        ..addListener(() => setState(() {})),
  };

  @override
  void dispose() {
    for (final c in _edit.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _value(String key) => _edit[key]!.text.trim();

  bool _isAuto(String key) {
    final f = widget.fill.fields[key];
    return f != null && f.autoFilled && _edit[key]!.text == f.value;
  }

  /// Toàn văn để sao chép, chia sẻ: ô trống thay bằng dấu chấm.
  String get _plain => widget.template.body.replaceAllMapped(_slot, (m) {
    final v = _value(m[1]!);
    return v.isEmpty ? RitualStrings.blank : v;
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final body = widget.template.body;
    final spans = <InlineSpan>[];
    var at = 0;
    for (final m in _slot.allMatches(body)) {
      spans.add(TextSpan(text: body.substring(at, m.start)));
      final v = _value(m[1]!);
      final (bg, fg) = v.isEmpty
          ? (scheme.errorContainer, scheme.onErrorContainer)
          : _isAuto(m[1]!)
          ? (scheme.primaryContainer, scheme.onPrimaryContainer)
          : (scheme.tertiaryContainer, scheme.onTertiaryContainer);
      spans.add(
        TextSpan(
          text: v.isEmpty ? RitualStrings.blank : v,
          style: TextStyle(
            backgroundColor: bg,
            color: fg,
            fontWeight: FontWeight.bold,
          ),
        ),
      );
      at = m.end;
    }
    spans.add(TextSpan(text: body.substring(at)));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.template.title, style: text.titleLarge),
        const SizedBox(height: 8),
        Text.rich(
          TextSpan(children: spans, style: text.bodyLarge),
          key: const Key('ritual-text'),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              key: const Key('ritual-copy'),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: _plain));
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text(RitualStrings.copied)),
                );
              },
              icon: const Icon(Icons.copy),
              label: const Text(RitualStrings.copy),
            ),
            OutlinedButton.icon(
              key: const Key('ritual-share'),
              onPressed: () => ref.read(shareTextProvider)(_plain),
              icon: const Icon(Icons.share),
              label: const Text(RitualStrings.share),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Text(RitualStrings.fieldsHeading, style: text.titleMedium),
        for (final k in _keys)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: TextField(
              key: Key('ritual-field-$k'),
              controller: _edit[k],
              decoration: InputDecoration(
                labelText: RitualStrings.fieldLabel(k),
                helperMaxLines: 3,
                helperText:
                    widget.fill.fields[k]?.note ??
                    (_value(k).isEmpty
                        ? RitualStrings.fillMissing
                        : _isAuto(k)
                        ? RitualStrings.autoFilled
                        : null),
              ),
            ),
          ),
        const SizedBox(height: 24),
        Text(RitualStrings.sourceHeading, style: text.titleMedium),
        Text(
          [
            for (final c in widget.template.citations)
              RitualStrings.sourceLine(
                c.source.tier.name.toUpperCase(),
                c.source.title,
                c.source.publisher,
                c.source.year,
                c.locator,
              ),
          ].join('\n'),
          key: const Key('ritual-source'),
          style: text.bodyLarge,
        ),
      ],
    );
  }
}
