import 'package:nepnha_core/nepnha_core.dart';

import '../../../services/pdf_export_service.dart';
import '../../family_rules/controller/family_rules_controller.dart';
import '../../family_rules/ui/strings_vi.dart';
import 'strings_vi.dart';

typedef _S = PdfExportStrings;
typedef _R = FamilyRulesStrings;

String _dmy(int y, int m, int d) =>
    '${d.toString().padLeft(2, '0')}/${m.toString().padLeft(2, '0')}/$y';

String _solar(SolarDate s) => _dmy(s.year, s.month, s.day);

String _lunarDm(LunarDate l) => '${l.day}/${l.month}${l.isLeap ? _S.leap : ''}';

String _deathText(DeathDate? d) {
  if (d?.lunarDate case final l?) return _S.lunar('${_lunarDm(l)}/${l.year}');
  if (d?.solarDate case final s?) return _S.solar(_solar(s));
  if (d?.estimatedYear case final y?) return _S.around(y);
  return _S.unknownDate;
}

String? _text(String? s) => (s == null || s.trim().isEmpty) ? null : s.trim();

List<BookEntry> _orEmpty(List<BookEntry> es, String empty) => es.isEmpty
    ? [
        (heading: '', lines: [empty]),
      ]
    : es;

/// Dựng Sổ gia phả từ [snapshot]. Mọi dữ liệu người lấy từ bản đã qua
/// `ExportPolicy.forRelatives` (TC20); riêng số đời tính trên đồ thị gốc vì
/// chính sách bỏ `isSelf`.
PdfBook buildBook(
  FamilySnapshot snapshot,
  FamilySchedule schedule, {
  required SolarDate today,
}) {
  final shared = ExportPolicy.forRelatives(snapshot);
  final graph = FamilyGraph.build(snapshot);
  final byId = {for (final p in shared.persons) p.id: p};

  String name(String? id) {
    final p = byId[id];
    if (p == null || p.isUnknownName) return _S.unknownName;
    return _text(p.fullName) ?? _S.unknownName;
  }

  bool deceased(String id) => byId[id]?.isLiving == false;

  // Đời N tính từ tổ tiên xa nhất; không rõ đời đứng cuối, cùng đời giữ thứ tự danh sách.
  final gens = {
    for (final p in shared.persons) p.id: ?graph.node(p.id)?.generation,
  };
  final maxGen = gens.values.fold<int?>(
    null,
    (a, b) => a == null || b > a ? b : a,
  );
  int? level(String id) => switch (gens[id]) {
    final g? => maxGen! - g + 1,
    null => null,
  };
  final ordered =
      [for (final (i, p) in shared.persons.indexed) (i, p, level(p.id))]
        ..sort((a, b) {
          final c = (a.$3 ?? 1 << 30).compareTo(b.$3 ?? 1 << 30);
          return c != 0 ? c : a.$1.compareTo(b.$1);
        });

  final tree = <BookEntry>[];
  for (final (_, p, l) in ordered) {
    final heading = l == null ? _S.unknownGeneration : _S.generation(l);
    if (tree.isEmpty || tree.last.heading != heading) {
      tree.add((heading: heading, lines: []));
    }
    tree.last.lines.add(name(p.id));
  }

  final deaths = {for (final d in shared.deathDates) d.personId: d};
  final marriages = [...shared.marriages]
    ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
  final profiles = <BookEntry>[
    for (final (_, p, _) in ordered)
      (
        heading: name(p.id),
        lines: () {
          final relations = [
            if (p.fatherId != null) _S.father(name(p.fatherId)),
            if (p.motherId != null) _S.mother(name(p.motherId)),
            for (final m in marriages)
              if (m.personAId == p.id)
                _S.spouse(name(m.personBId))
              else if (m.personBId == p.id)
                _S.spouse(name(m.personAId)),
          ];
          if (p.isLiving) return relations;
          return [
            if (p.gender == Gender.male) _S.gender(_S.male),
            if (p.gender == Gender.female) _S.gender(_S.female),
            if (p.birthYear case final y?) _S.birthYear(y),
            if (_text(p.hometown) case final h?) _S.hometown(h),
            ...relations,
            _S.deathDate(_deathText(deaths[p.id])),
            if (_text(p.burialPlace) case final b?) _S.burial(b),
            if (_text(p.biography) case final b?) _S.biography(b),
          ];
        }(),
      ),
  ];

  // Lịch: cùng ngày thì giỗ (0), tiên thường (1), lễ tết (2); sort không ổn định nên kèm chỉ số.
  final end = SolarDate(today.year + 1, today.month, today.day);
  bool inWindow(SolarDate d) => d.compareTo(today) >= 0 && d.compareTo(end) < 0;
  final labels = {for (final (id, label) in _R.holidays) id: label};
  final dated = <(SolarDate, int, String)>[
    for (final g in schedule.gio)
      if (deceased(g.personId) && inWindow(g.solarDate))
        switch (g.kind) {
          GioKind.gio => (
            g.solarDate,
            0,
            _S.gio(
              _solar(g.solarDate),
              name(g.personId),
              _lunarDm(g.lunarDate),
            ),
          ),
          GioKind.tienThuong => (
            g.solarDate,
            1,
            _S.tienThuong(_solar(g.solarDate), name(g.personId)),
          ),
        },
    for (final h in schedule.holidays)
      if (labels[h.id] case final label? when inWindow(h.solarDate))
        (h.solarDate, 2, _S.holiday(_solar(h.solarDate), label)),
  ];
  final sorted = [...dated.indexed]
    ..sort((a, b) {
      final c = a.$2.$1.compareTo(b.$2.$1);
      if (c != 0) return c;
      final k = a.$2.$2.compareTo(b.$2.$2);
      return k != 0 ? k : a.$1.compareTo(b.$1);
    });
  final calendarLines = [
    for (final (_, e) in sorted) e.$3,
    for (final n in schedule.needs)
      if (deceased(n.personId)) _S.needsRule(name(n.personId)),
  ];

  final r = shared.familyRules;
  final enabled = [
    for (final (id, label) in _R.holidays)
      if (r.holidaysEnabled.contains(id)) label,
  ];
  final day30 = switch (r.day30Rule) {
    Day30Rule.lastDayOfMonth => _R.lastDayOfMonth,
    Day30Rule.firstDayOfNextMonth => _R.firstDayOfNextMonth,
    null => _R.notChosen,
  };
  final leap = switch (r.leapMonthRule) {
    LeapMonthRule.regularMonth => _R.regularMonth,
    LeapMonthRule.leapMonthWhenPresent => _R.leapMonthWhenPresent,
    null => _R.notChosen,
  };
  final rules = <BookEntry>[
    (
      heading: '',
      lines: [
        '${_R.tienThuong}: ${r.tienThuongEnabled ? _S.yes : _S.no}',
        '${_R.day30}: $day30',
        '${_R.leapMonth}: $leap',
        '${_R.reminderHour}: ${_R.hour(r.reminderHour)}',
        '${_R.holidaysHeading}: '
            '${enabled.isEmpty ? _S.noHolidays : enabled.join(', ')}',
      ],
    ),
    for (final c in shared.customRules)
      (heading: c.title, lines: [if (c.body.isNotEmpty) c.body]),
  ];

  // Lời kể: không in đường dẫn tệp.
  final stories = <BookEntry>[
    for (final rec in shared.recordings)
      if (rec.createdAt.toUtc().add(const Duration(hours: 7)) case final t)
        (
          heading: _S.story(name(rec.tellerId), name(rec.subjectId)),
          lines: [
            _S.storyMeta(
              _dmy(t.year, t.month, t.day),
              rec.durationSeconds ~/ 60,
              rec.durationSeconds % 60,
            ),
          ],
        ),
  ];

  String sourceKind(DateSourceKind k) => switch (k) {
    DateSourceKind.tombstone => _S.tombstone,
    DateSourceKind.document => _S.document,
    DateSourceKind.oral => _S.oral,
  };
  final sources = <BookEntry>[
    for (final d in shared.deathDates)
      if (byId.containsKey(d.personId))
        (
          heading: name(d.personId),
          lines: [
            _S.deathDate(_deathText(d)),
            _S.status(switch (d.status) {
              DateStatus.none => _S.statusNone,
              DateStatus.estimated => _S.statusEstimated,
              DateStatus.needsConfirmation => _S.statusNeedsConfirmation,
              DateStatus.confirmed => _S.statusConfirmed,
              DateStatus.variant => _S.statusVariant,
            }),
            ...switch ([
              for (final s in shared.dateSources)
                if (s.personId == d.personId) s,
            ]) {
              [] => [_S.noSource],
              final own => [
                for (final s in own)
                  _S.source(switch (_text(s.note)) {
                    final n? => '${sourceKind(s.kind)} – $n',
                    null => sourceKind(s.kind),
                  }),
              ],
            },
          ],
        ),
  ];

  return (
    title: _S.bookTitle,
    cover: [
      shared.household.name,
      _S.coverDate(_solar(today)),
      _S.coverPrivacy,
    ],
    sections: [
      (title: _S.tree, entries: _orEmpty(tree, _S.noPeople)),
      (title: _S.profiles, entries: _orEmpty(profiles, _S.noPeople)),
      (
        title: _S.calendar,
        entries: _orEmpty([
          if (calendarLines.isNotEmpty) (heading: '', lines: calendarLines),
        ], _S.noCalendar),
      ),
      (title: _S.rules, entries: rules),
      (title: _S.stories, entries: _orEmpty(stories, _S.noStories)),
      (title: _S.sources, entries: _orEmpty(sources, _S.noDeaths)),
    ],
  );
}
