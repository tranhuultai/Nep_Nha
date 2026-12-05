import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/failure_messages.dart';
import 'package:nepnha_core/nepnha_core.dart';

import '../../../app/paths.dart';
import '../../reminders/controller/reminders_controller.dart';
import '../controller/today_controller.dart';
import 'strings_vi.dart';

/// Màn Hôm nay (story 3.2): ngày dương, âm, năm can chi, lối tắt, giỗ và
/// lễ tết sắp tới, việc cần xem.
class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Mở app vào Hôm nay: đặt lại toàn bộ nhắc (story 3.3 AC2).
    ref.listen(reminderSyncProvider, (_, _) {});
    final data = ref.watch(todayControllerProvider);
    return Scaffold(
      key: const Key('stub-today'),
      appBar: AppBar(
        title: const Text(TodayStrings.title),
        actions: [
          PopupMenuButton<String>(
            key: const Key('today-menu'),
            tooltip: TodayStrings.more,
            onSelected: (path) => context.push(path),
            itemBuilder: (_) => [
              for (final (key, path, label) in const [
                ('reminders', AppPaths.reminders, TodayStrings.menuReminders),
                ('kinship', AppPaths.kinship, TodayStrings.menuKinship),
                ('ritual', AppPaths.ritual, TodayStrings.menuRitual),
                ('export', AppPaths.export, TodayStrings.menuExport),
                ('account', AppPaths.account, TodayStrings.menuAccount),
              ])
                PopupMenuItem(
                  key: Key('today-menu-$key'),
                  value: path,
                  child: Text(label),
                ),
            ],
          ),
        ],
      ),
      body: switch (data) {
        AsyncValue(:final value?) => _TodayList(view: value),
        AsyncError(:final error) => Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              failureMessage(error is NepNhaFailure ? error : Unknown(error)),
            ),
          ),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _TodayList extends StatelessWidget {
  const _TodayList({required this.view});

  final TodayView view;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                TodayStrings.solar(view.today),
                key: const Key('today-solar'),
                style: text.headlineSmall,
              ),
              Text(
                TodayStrings.lunar(view.lunar),
                key: const Key('today-lunar'),
                style: text.titleLarge,
              ),
              Text(
                TodayStrings.canChi(view.canChiYear),
                key: const Key('today-can-chi'),
                style: text.titleMedium,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.tonal(
                    key: const Key('today-add-person'),
                    onPressed: () => context.push(AppPaths.person),
                    child: const Text(TodayStrings.addPerson),
                  ),
                  FilledButton.tonal(
                    key: const Key('today-record'),
                    onPressed: () => context.push(AppPaths.recording),
                    child: const Text(TodayStrings.record),
                  ),
                  FilledButton.tonal(
                    key: const Key('today-open-calendar'),
                    onPressed: () => context.go(AppPaths.calendar),
                    child: const Text(TodayStrings.openCalendar),
                  ),
                ],
              ),
            ],
          ),
        ),
        const _Heading(TodayStrings.gioHeading),
        if (view.gio.isEmpty)
          const ListTile(
            key: Key('today-gio-empty'),
            title: Text(TodayStrings.gioEmpty),
          ),
        for (final u in view.gio)
          ListTile(
            key: Key('today-gio-${u.gio.personId}-${u.gio.solarDate}'),
            title: Text(TodayStrings.gio(u.name)),
            subtitle: Text(
              TodayStrings.gioDates(
                u.gio.solarDate,
                u.gio.lunarDate,
                u.tienThuong,
              ),
            ),
          ),
        const _Heading(TodayStrings.holidayHeading),
        if (view.holidays.isEmpty)
          const ListTile(
            key: Key('today-holiday-empty'),
            title: Text(TodayStrings.holidayEmpty),
          ),
        for (final h in view.holidays)
          ListTile(
            key: Key('today-holiday-${h.id}-${h.solarDate}'),
            title: Text(TodayStrings.holiday(h.id)),
            subtitle: Text(TodayStrings.dmy(h.solarDate)),
          ),
        const _Heading(TodayStrings.reviewHeading),
        if (view.review.isEmpty)
          const ListTile(
            key: Key('today-review-empty'),
            title: Text(TodayStrings.reviewEmpty),
          ),
        for (final r in view.review)
          switch (r.kind) {
            ReviewKind.confirmDate => ListTile(
              key: Key('today-review-date-${r.personId}'),
              title: Text(TodayStrings.confirmDate(r.name)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () =>
                  context.push('${AppPaths.deathDate}?id=${r.personId}'),
            ),
            ReviewKind.personInfo => ListTile(
              key: Key('today-review-person-${r.personId}'),
              title: Text(TodayStrings.personInfo(r.name)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('${AppPaths.person}?id=${r.personId}'),
            ),
            ReviewKind.familyRule => ListTile(
              key: Key('today-review-familyRule-${r.personId}'),
              title: Text(TodayStrings.familyRule(r.name)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.go(AppPaths.calendar),
            ),
            ReviewKind.notificationsOff => ListTile(
              key: const Key('today-review-notifications'),
              title: const Text(TodayStrings.notificationsOff),
              subtitle: const Text(TodayStrings.notificationsOffHint),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push(AppPaths.reminders),
            ),
          },
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );
}
