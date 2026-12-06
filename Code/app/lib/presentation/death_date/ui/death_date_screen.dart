import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha_core/nepnha_core.dart';

import '../../../app/failure_messages.dart';
import '../controller/death_date_controller.dart';
import 'strings_vi.dart';

enum _Where { north, south, unknown }

/// Story 2.8: nhập ngày mất theo dương, âm hoặc chỉ năm; chọn phương án khi
/// hai lịch lệch (TC08); báo ngày không tồn tại (TC09); ghi nguồn và trạng thái.
class DeathDateScreen extends ConsumerStatefulWidget {
  const DeathDateScreen({super.key, this.id});

  final String? id;

  @override
  ConsumerState<DeathDateScreen> createState() => _DeathDateScreenState();
}

class _DeathDateScreenState extends ConsumerState<DeathDateScreen> {
  String? _personId;
  String? _loadedFor;
  DeathInput _input = DeathInput.lunar;
  final _day = TextEditingController();
  final _month = TextEditingController();
  final _year = TextEditingController();
  final _note = TextEditingController();
  bool _leap = false;
  _Where _where = _Where.unknown;
  int? _chosen;
  DateSourceKind? _source;
  String? _confirmer;
  bool _variant = false;
  bool _saving = false;

  /// Đã sửa ngày từ lần nạp hoặc lần lưu gần nhất: nguồn đã ghi không còn
  /// làm chứng cho ngày mới.
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _personId = widget.id;
  }

  @override
  void dispose() {
    for (final c in [_day, _month, _year, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  int? _int(TextEditingController c) => int.tryParse(c.text.trim());

  Region? get _region => switch (_where) {
    _Where.north => Region.north,
    _Where.south => Region.south,
    _Where.unknown => null,
  };

  /// Nạp ngày mất đã có một lần cho mỗi người.
  void _load(DeathDate? d) {
    if (_loadedFor == _personId) return;
    _loadedFor = _personId;
    _dirty = false;
    _chosen = null;
    _source = null;
    _variant = d?.status == DateStatus.variant;
    _leap = false;
    _where = switch (d?.region) {
      Region.north => _Where.north,
      Region.south => _Where.south,
      null => _Where.unknown,
    };
    void set(int? day, int? month, int? year) {
      _day.text = day?.toString() ?? '';
      _month.text = month?.toString() ?? '';
      _year.text = year?.toString() ?? '';
    }

    if (d == null) {
      set(null, null, null);
    } else if (d.lunarDate case final l?) {
      _input = DeathInput.lunar;
      _leap = l.isLeap;
      set(l.day, l.month, l.year);
    } else if (d.solarDate case final s?) {
      _input = DeathInput.solar;
      set(s.day, s.month, s.year);
    } else {
      _input = DeathInput.year;
      set(null, null, d.estimatedYear);
    }
  }

  void _changed() => setState(() {
    _chosen = null;
    _dirty = true;
  });

  @override
  Widget build(BuildContext context) {
    final family = ref.watch(deathDateFamilyProvider);
    return Scaffold(
      key: const Key('stub-death-date'),
      appBar: AppBar(title: const Text(DeathDateStrings.title)),
      body: switch (family) {
        AsyncData(:final value) => _body(context, value),
        AsyncError(:final error) => Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            failureMessage(error is NepNhaFailure ? error : Unknown(error)),
          ),
        ),
        _ => const Padding(
          padding: EdgeInsets.all(16),
          child: Text(DeathDateStrings.loading),
        ),
      },
    );
  }

  Widget _body(BuildContext context, FamilySnapshot s) {
    final deceased = s.persons.where((p) => !p.isLiving).toList();
    if (widget.id != null && s.personById(widget.id!) == null) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Text(DeathDateStrings.notFound, key: Key('death-not-found')),
      );
    }
    if (_personId == null && deceased.isNotEmpty) {
      // Mặc định: người đầu tiên còn cần xác nhận, không có thì người đầu danh sách.
      _personId = deceased
          .firstWhere(
            (p) =>
                s.deathDates
                    .where((d) => d.personId == p.id)
                    .firstOrNull
                    ?.status !=
                DateStatus.confirmed,
            orElse: () => deceased.first,
          )
          .id;
    }
    if (_personId == null) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Text(DeathDateStrings.noDeceased, key: Key('death-empty')),
      );
    }
    final existing = s.deathDates
        .where((d) => d.personId == _personId)
        .firstOrNull;
    _load(existing);
    _confirmer ??= s.persons.where((p) => p.isSelf).firstOrNull?.id;
    final theme = Theme.of(context);
    final year = _int(_year);
    final check = checkDeathDate(
      input: _input,
      day: _int(_day),
      month: _int(_month),
      year: year,
      leap: _leap,
      region: _region,
    );
    final outcome = check.outcome;
    final chosen = outcome != null && _chosen != null
        ? outcome.options[_chosen!]
        : null;
    final sources =
        ref.watch(deathDateSourcesProvider(_personId!)).value ??
        const <DateSource>[];
    // Ngày Đã xác nhận mà chưa sửa thì lưu lại vẫn giữ Đã xác nhận. Ngày Có dị
    // bản chỉ được tính là đã có nguồn khi thật sự còn dòng nguồn đã ghi.
    final sourceOnFile =
        !_dirty &&
        (existing?.status == DateStatus.confirmed ||
            (existing?.status == DateStatus.variant && sources.isNotEmpty));
    // Ngày Đã xác nhận chưa sửa: lưu lại không là xác nhận mới, giữ người và lúc cũ.
    final keepConfirmation =
        sourceOnFile && existing?.status == DateStatus.confirmed
        ? existing
        : null;

    Widget num(String key, String label, TextEditingController c) => Expanded(
      child: TextField(
        key: Key(key),
        controller: c,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(labelText: label),
        onChanged: (_) => _changed(),
      ),
    );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (widget.id == null)
          DropdownButtonFormField<String>(
            key: const Key('death-person'),
            initialValue: _personId,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: DeathDateStrings.person,
            ),
            items: [
              for (final p in deceased)
                DropdownMenuItem(value: p.id, child: Text(p.fullName)),
            ],
            onChanged: (v) => setState(() => _personId = v),
          )
        else
          Text(
            s.personById(_personId!)!.fullName,
            style: theme.textTheme.titleLarge,
          ),
        const SizedBox(height: 8),
        Text(
          key: const Key('death-current'),
          '${DeathDateStrings.current}: ${DeathDateStrings.status(existing?.status ?? DateStatus.none)}'
          '${existing?.solarDate == null ? '' : ' · ${DeathDateStrings.solarDate(existing!.solarDate!)}'}'
          '${existing?.lunarDate == null ? '' : ' · ${DeathDateStrings.lunarDate(existing!.lunarDate!)}'}'
          '${existing?.confirmedBy == null || existing?.confirmedAt == null ? '' : '\n${DeathDateStrings.confirmedBy(s.personById(existing!.confirmedBy!)?.fullName ?? existing.confirmedBy!, existing.confirmedAt!)}'}',
        ),
        const SizedBox(height: 16),
        SegmentedButton<DeathInput>(
          key: const Key('death-input'),
          segments: const [
            ButtonSegment(
              value: DeathInput.solar,
              label: Text(DeathDateStrings.solar),
            ),
            ButtonSegment(
              value: DeathInput.lunar,
              label: Text(DeathDateStrings.lunar),
            ),
            ButtonSegment(
              value: DeathInput.year,
              label: Text(DeathDateStrings.yearOnly),
            ),
          ],
          selected: {_input},
          onSelectionChanged: (v) => setState(() {
            _input = v.first;
            _chosen = null;
            _dirty = true;
          }),
        ),
        const SizedBox(height: 8),
        Row(
          spacing: 12,
          children: [
            if (_input != DeathInput.year) ...[
              num('death-day', DeathDateStrings.day, _day),
              num('death-month', DeathDateStrings.month, _month),
            ],
            num('death-year', DeathDateStrings.year, _year),
          ],
        ),
        if (_input == DeathInput.lunar)
          CheckboxListTile(
            key: const Key('death-leap'),
            contentPadding: EdgeInsets.zero,
            title: const Text(DeathDateStrings.leap),
            value: _leap,
            onChanged: (v) => setState(() {
              _leap = v ?? false;
              _chosen = null;
              _dirty = true;
            }),
          ),
        if (needsRegion(_input, year)) ...[
          const SizedBox(height: 8),
          const Text(DeathDateStrings.regionQuestion),
          const SizedBox(height: 4),
          SegmentedButton<_Where>(
            key: const Key('death-region'),
            segments: const [
              ButtonSegment(
                value: _Where.north,
                label: Text(DeathDateStrings.north),
              ),
              ButtonSegment(
                value: _Where.south,
                label: Text(DeathDateStrings.south),
              ),
              ButtonSegment(
                value: _Where.unknown,
                label: Text(DeathDateStrings.unknownRegion),
              ),
            ],
            selected: {_where},
            onSelectionChanged: (v) => setState(() {
              _where = v.first;
              _chosen = null;
              _dirty = true;
            }),
          ),
        ],
        const SizedBox(height: 16),
        if (check.problem case final p? when p != DeathInputProblem.missing)
          Text(
            key: const Key('death-error'),
            DeathDateStrings.problem(
              p,
              day: _int(_day),
              month: _int(_month),
              year: year,
              leap: _leap,
            ),
            style: TextStyle(color: theme.colorScheme.error),
          ),
        if (outcome != null) ..._result(theme, outcome),
        if (outcome != null && !outcome.estimated) ...[
          const SizedBox(height: 16),
          Text(
            DeathDateStrings.sourceHeading,
            style: theme.textTheme.titleMedium,
          ),
          DropdownButtonFormField<DateSourceKind?>(
            key: const Key('death-source'),
            initialValue: _source,
            isExpanded: true,
            items: [
              const DropdownMenuItem(
                value: null,
                child: Text(DeathDateStrings.sourceNone),
              ),
              for (final k in DateSourceKind.values)
                DropdownMenuItem(
                  value: k,
                  child: Text(DeathDateStrings.source(k)),
                ),
            ],
            onChanged: (v) => setState(() => _source = v),
          ),
          TextField(
            key: const Key('death-note'),
            controller: _note,
            decoration: const InputDecoration(labelText: DeathDateStrings.note),
          ),
          CheckboxListTile(
            key: const Key('death-variant'),
            contentPadding: EdgeInsets.zero,
            title: const Text(DeathDateStrings.variant),
            value: _variant,
            onChanged: (v) => setState(() => _variant = v ?? false),
          ),
          DropdownButtonFormField<String>(
            key: const Key('death-confirmer'),
            initialValue: _confirmer,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: DeathDateStrings.confirmer,
            ),
            items: [
              for (final p in s.persons.where((p) => p.isLiving))
                DropdownMenuItem(value: p.id, child: Text(p.fullName)),
            ],
            onChanged: (v) => setState(() => _confirmer = v),
          ),
        ],
        if (outcome != null) ...[
          const SizedBox(height: 8),
          Text(
            key: const Key('death-status-preview'),
            '${DeathDateStrings.statusOnSave}: ${DeathDateStrings.status(statusFor(outcome: outcome, chosen: chosen, source: _source, sourceOnFile: sourceOnFile, variant: _variant))}',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('death-save'),
            onPressed: _saving
                ? null
                : () => _save(
                    outcome,
                    chosen,
                    year!,
                    sourceOnFile,
                    keepConfirmation,
                  ),
            child: const Text(DeathDateStrings.save),
          ),
        ],
        if (sources.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(DeathDateStrings.sources, style: theme.textTheme.titleMedium),
          for (final src in sources)
            ListTile(
              key: Key('death-source-${src.id}'),
              contentPadding: EdgeInsets.zero,
              title: Text(DeathDateStrings.source(src.kind)),
              subtitle: src.note == null ? null : Text(src.note!),
            ),
        ],
      ],
    );
  }

  List<Widget> _result(ThemeData theme, ConversionOutcome o) {
    if (o.estimated) {
      return [
        const Text(DeathDateStrings.estimated, key: Key('death-estimated')),
      ];
    }
    final many = o.options.length > 1;
    return [
      Text(DeathDateStrings.result, style: theme.textTheme.titleMedium),
      if (!o.verified)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Chip(
            key: const Key('death-unverified'),
            label: const Text(DeathDateStrings.unverified),
            backgroundColor: theme.colorScheme.tertiaryContainer,
          ),
        ),
      if (many)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 4),
          child: Text(DeathDateStrings.chooseOption, key: Key('death-choose')),
        ),
      for (final (i, opt) in o.options.indexed)
        ListTile(
          key: Key('death-option-$i'),
          contentPadding: EdgeInsets.zero,
          leading: many
              ? Icon(
                  _chosen == i
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                )
              : const Icon(Icons.event),
          title: Text(DeathDateStrings.option(i, opt, many: many)),
          onTap: many ? () => setState(() => _chosen = i) : null,
        ),
    ];
  }

  Future<void> _save(
    ConversionOutcome outcome,
    ConversionOption? chosen,
    int year,
    bool sourceOnFile,
    DeathDate? keepConfirmation,
  ) async {
    setState(() => _saving = true);
    final r = await ref
        .read(deathDateActionsProvider)
        .save(
          personId: _personId!,
          input: _input,
          outcome: outcome,
          day: _int(_day),
          month: _int(_month),
          year: year,
          leap: _leap,
          region: _region,
          chosen: chosen,
          // Ngày ước lượng không kèm nguồn: ô nguồn đã ẩn, đừng ghi nguồn ẩn.
          source: outcome.estimated ? null : _source,
          sourceOnFile: sourceOnFile,
          note: _note.text,
          confirmerId: _confirmer,
          keepConfirmedBy: keepConfirmation?.confirmedBy,
          keepConfirmedAt: keepConfirmation?.confirmedAt,
          variant: _variant,
        );
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (r is Ok) {
        _source = null; // đã ghi; lần lưu sau dựa vào nguồn đã có
        _note.clear();
        _dirty = false;
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(switch (r) {
          Ok(:final value) =>
            '${DeathDateStrings.saved}: ${DeathDateStrings.status(value)}',
          Err(:final failure) => failureMessage(failure),
        }),
      ),
    );
  }
}
