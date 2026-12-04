import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/failure_messages.dart';
import 'package:nepnha_core/nepnha_core.dart';

import '../../family_rules/controller/family_rules_controller.dart';
import '../../family_rules/ui/family_rule_dialog.dart';
import '../../today/ui/strings_vi.dart';
import '../controller/calendar_controller.dart';
import 'strings_vi.dart';

/// Màn Lịch tháng (story 3.2): ngày âm dưới ngày dương, dấu hôm nay, giỗ,
/// lễ tết; hỏi quy tắc nhà lần đầu gặp năm cần chọn (3.4 AC2).
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  // Mỗi loại quy tắc hỏi tối đa một lần mỗi lần dựng màn (Để sau thì không hỏi
  // lại); hỏi lần lượt từng loại còn thiếu, không mở hai hộp cùng lúc.
  final _askedKinds = <FamilyRuleKind>{};
  bool _asking = false;

  @override
  void initState() {
    super.initState();
    ref.listenManual(
      familyScheduleProvider,
      (_, next) => _askNext(next.value?.needs),
      fireImmediately: true,
    );
  }

  void _askNext(List<FamilyRuleNeed>? needs) {
    if (_asking || needs == null) return;
    final need = needs
        .map((n) => n.need)
        .where((n) => !_askedKinds.contains(n.kind))
        .firstOrNull;
    if (need == null) return;
    _asking = true;
    _askedKinds.add(need.kind);
    WidgetsBinding.instance
      ..addPostFrameCallback((_) async {
        try {
          await _ask(need);
        } finally {
          _asking = false;
          if (mounted) _askNext(ref.read(familyScheduleProvider).value?.needs);
        }
      })
      ..scheduleFrame();
  }

  Future<void> _ask(NeedsFamilyRule need) async {
    if (!mounted) return;
    final FamilyRules current;
    try {
      current = (await ref.read(familyRulesSnapshotProvider.future))
          .familyRules;
    } catch (e) {
      // Đọc nếp nhà lỗi: không hỏi, báo tiếng Việt, không ném ra zone.
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failureMessage(Unknown(e)))));
      }
      return;
    }
    if (!mounted) return;
    final chosen = await askFamilyRule(context, need, current);
    if (chosen == null || !mounted) return;
    final result = await ref
        .read(familyRulesControllerProvider.notifier)
        .updateRules(
          (r) => switch (need.kind) {
            FamilyRuleKind.day30 => r.copyWith(day30Rule: chosen.day30Rule),
            FamilyRuleKind.leapMonth => r.copyWith(
              leapMonthRule: chosen.leapMonthRule,
            ),
          },
        );
    if (result case Err(:final failure) when mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(failureMessage(failure))));
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(familyRulesControllerProvider); // giữ controller sống khi lưu
    final ym = ref.watch(calendarControllerProvider);
    final ctrl = ref.read(calendarControllerProvider.notifier);
    final data = ref.watch(calendarMonthProvider);
    return Scaffold(
      key: const Key('stub-calendar'),
      appBar: AppBar(title: const Text(CalendarStrings.title)),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        children: [
          Row(
            children: [
              IconButton(
                key: const Key('calendar-prev'),
                tooltip: CalendarStrings.previous,
                icon: const Icon(Icons.chevron_left),
                onPressed: ctrl.canGoBack ? ctrl.previous : null,
              ),
              Expanded(
                child: Text(
                  CalendarStrings.month(ym.year, ym.month),
                  key: const Key('calendar-title'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton(
                key: const Key('calendar-next'),
                tooltip: CalendarStrings.next,
                icon: const Icon(Icons.chevron_right),
                onPressed: ctrl.canGoForward ? ctrl.next : null,
              ),
            ],
          ),
          Row(
            children: [
              for (final w in CalendarStrings.weekdays)
                Expanded(
                  child: Center(
                    child: FittedBox(fit: BoxFit.scaleDown, child: Text(w)),
                  ),
                ),
            ],
          ),
          ...switch (data) {
            AsyncValue(:final value?) => _month(context, value),
            AsyncError(:final error) => [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(failureMessage(Unknown(error))),
              ),
            ],
            _ => [const Center(child: CircularProgressIndicator())],
          },
        ],
      ),
    );
  }

  List<Widget> _month(BuildContext context, CalendarMonth m) {
    final blanks = DateTime.utc(m.year, m.month, 1).weekday - 1;
    final cells = <Widget>[
      for (var i = 0; i < blanks; i++) const SizedBox.shrink(),
      for (final d in m.days) _DayCell(day: d, names: m.names),
    ];
    while (cells.length % 7 != 0) {
      cells.add(const SizedBox.shrink());
    }
    final events = [
      for (final d in m.days) ...[
        for (final g in d.gio)
          ListTile(
            key: Key('calendar-event-${g.kind.name}-${g.personId}-${d.solar}'),
            title: Text(CalendarStrings.event(d.solar, _gioLabel(g, m.names))),
          ),
        for (final h in d.holidays)
          ListTile(
            key: Key('calendar-event-holiday-${h.id}-${d.solar}'),
            title: Text(
              CalendarStrings.event(d.solar, TodayStrings.holiday(h.id)),
            ),
          ),
      ],
    ];
    return [
      for (var r = 0; r < cells.length; r += 7)
        Row(
          children: [
            for (final c in cells.sublist(r, r + 7)) Expanded(child: c),
          ],
        ),
      const SizedBox(height: 16),
      if (events.isEmpty)
        const ListTile(
          key: Key('calendar-events-empty'),
          title: Text(CalendarStrings.eventsEmpty),
        ),
      ...events,
    ];
  }
}

String _gioLabel(GioOccurrence g, Map<String, String> names) {
  final name = names[g.personId] ?? TodayStrings.unknownName;
  return switch (g.kind) {
    GioKind.gio => CalendarStrings.gio(name),
    GioKind.tienThuong => CalendarStrings.tienThuong(name),
  };
}

class _DayCell extends StatelessWidget {
  const _DayCell({required this.day, required this.names});

  final CalendarDay day;
  final Map<String, String> names;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final date = day.solar.toString();
    final hasGio = day.gio.any((g) => g.kind == GioKind.gio);
    final hasHoliday = day.holidays.isNotEmpty;
    Widget dot(String key, Color color) => Container(
      key: Key(key),
      width: 8,
      height: 8,
      margin: const EdgeInsets.symmetric(horizontal: 1),
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );

    final content = FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${day.solar.day}',
            key: Key('calendar-solar-$date'),
            style: text.titleMedium,
          ),
          Text(
            CalendarStrings.lunarCell(day.lunar),
            key: Key('calendar-lunar-$date'),
            style: text.bodySmall,
          ),
          SizedBox(
            height: 10,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (hasGio) dot('calendar-gio-$date', scheme.primary),
                if (hasHoliday) dot('calendar-holiday-$date', scheme.tertiary),
              ],
            ),
          ),
        ],
      ),
    );

    return Semantics(
      key: Key('calendar-day-$date'),
      label: CalendarStrings.cellLabel(day.solar, day.lunar, [
        if (day.isToday) CalendarStrings.today,
        for (final g in day.gio) _gioLabel(g, names),
        for (final h in day.holidays) TodayStrings.holiday(h.id),
      ]),
      excludeSemantics: true,
      child: SizedBox(
        height: 64,
        child: day.isToday
            ? DecoratedBox(
                key: const Key('calendar-today'),
                decoration: BoxDecoration(
                  border: Border.all(color: scheme.primary, width: 2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: content,
                ),
              )
            : Padding(padding: const EdgeInsets.all(4), child: content),
      ),
    );
  }
}
