import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/failure_messages.dart';
import 'package:nepnha_core/nepnha_core.dart';

import '../../family_rules/controller/family_rules_controller.dart';
import '../../today/ui/strings_vi.dart';
import '../controller/reminders_controller.dart';
import 'strings_vi.dart';

/// Màn Nhắc giỗ (story 3.3): bật nhắc, hướng dẫn pin, thêm giỗ vào lịch, gửi lời mời.
class RemindersScreen extends ConsumerWidget {
  const RemindersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(reminderSyncProvider, (_, _) {}); // đặt lại nhắc khi mở màn
    ref.watch(
      remindersControllerProvider,
    ); // giữ controller sống khi chờ chia sẻ
    final enabled = ref.watch(notificationsEnabledProvider);
    final gio = ref.watch(upcomingGioProvider);
    final hour = ref
        .watch(familyRulesSnapshotProvider)
        .value
        ?.familyRules
        .reminderHour;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      key: const Key('stub-reminders'),
      appBar: AppBar(title: const Text(RemindersStrings.title)),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (enabled.value ?? true) ...[
                  Text(
                    RemindersStrings.on,
                    key: const Key('reminders-on'),
                    style: text.titleLarge,
                  ),
                  if (hour != null) Text(RemindersStrings.onDetail(hour)),
                ] else ...[
                  Text(
                    RemindersStrings.off,
                    key: const Key('reminders-off'),
                    style: text.titleLarge,
                  ),
                  const Text(RemindersStrings.offDetail),
                  const SizedBox(height: 8),
                  FilledButton(
                    key: const Key('reminders-enable'),
                    onPressed: () => _enable(context, ref),
                    child: const Text(RemindersStrings.enable),
                  ),
                ],
                const SizedBox(height: 12),
                const Text(
                  RemindersStrings.battery,
                  key: Key('reminders-battery'),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
            child: Text(RemindersStrings.gioHeading, style: text.titleMedium),
          ),
          ...switch (gio) {
            AsyncValue(:final value?) when value.isEmpty => [
              const ListTile(
                key: Key('reminders-gio-empty'),
                title: Text(RemindersStrings.gioEmpty),
              ),
            ],
            AsyncValue(:final value?) => [
              for (final g in value) _GioTile(g: g),
            ],
            AsyncError(:final error) => [
              ListTile(title: Text(failureMessage(Unknown(error)))),
            ],
            _ => [const Center(child: CircularProgressIndicator())],
          },
        ],
      ),
    );
  }

  Future<void> _enable(BuildContext context, WidgetRef ref) async {
    final res = await ref.read(remindersControllerProvider.notifier).enable();
    if (!context.mounted) return;
    final msg = switch (res) {
      Ok(value: true) => null,
      Ok() => RemindersStrings.denied,
      Err(:final failure) => failureMessage(failure),
    };
    if (msg != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }
}

class _GioTile extends ConsumerWidget {
  const _GioTile({required this.g});

  final ReminderGio g;

  String get _id => '${g.gio.personId}-${g.gio.lunarYear}';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.read(remindersControllerProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          key: Key('reminders-gio-$_id'),
          title: Text(RemindersStrings.gioEvent(g.name)),
          subtitle: Text(
            TodayStrings.gioDates(g.gio.solarDate, g.gio.lunarDate, null),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Wrap(
            spacing: 8,
            children: [
              TextButton.icon(
                key: Key('reminders-ics-$_id'),
                icon: const Icon(Icons.event),
                label: const Text(RemindersStrings.addToCalendar),
                onPressed: () async {
                  final res = await ctrl.addToCalendar(g);
                  if (context.mounted) _report(context, res);
                },
              ),
              TextButton.icon(
                key: Key('reminders-invite-$_id'),
                icon: const Icon(Icons.send),
                label: const Text(RemindersStrings.invite),
                onPressed: () => _invite(context, ref),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _invite(BuildContext context, WidgetRef ref) async {
    final p = g.person;
    final known = p != null && !p.isUnknownName && p.fullName.isNotEmpty;
    final answer = await showDialog<({String name, String place})>(
      context: context,
      builder: (_) => _InviteDialog(name: known ? p.fullName : ''),
    );
    if (answer == null || !context.mounted) return;
    final res = await ref
        .read(remindersControllerProvider.notifier)
        .invite(g, name: answer.name, place: answer.place);
    if (context.mounted) _report(context, res);
  }

  void _report(BuildContext context, Result<void> res) {
    if (res case Err(:final failure)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(failureMessage(failure))));
    }
  }
}

/// Hỏi tên người được giỗ (điền sẵn nếu đã biết) và nơi làm giỗ; cả hai bắt
/// buộc (lời mời phải đủ người được giỗ và nơi, AC5).
class _InviteDialog extends StatefulWidget {
  const _InviteDialog({required this.name});

  final String name;

  @override
  State<_InviteDialog> createState() => _InviteDialogState();
}

class _InviteDialogState extends State<_InviteDialog> {
  late final _name = TextEditingController(text: widget.name);
  final _place = TextEditingController();
  String? _nameError;
  String? _placeError;

  @override
  void dispose() {
    _name.dispose();
    _place.dispose();
    super.dispose();
  }

  void _send() {
    final n = _name.text.trim();
    final p = _place.text.trim();
    setState(() {
      _nameError = n.isEmpty ? RemindersStrings.nameRequired : null;
      _placeError = p.isEmpty ? RemindersStrings.placeRequired : null;
    });
    if (n.isEmpty || p.isEmpty) return;
    Navigator.of(context).pop((name: n, place: p));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    key: const Key('reminders-invite-dialog'),
    title: const Text(RemindersStrings.inviteTitle),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const Key('reminders-invite-name'),
            controller: _name,
            decoration: InputDecoration(
              labelText: RemindersStrings.inviteName,
              errorText: _nameError,
            ),
          ),
          TextField(
            key: const Key('reminders-invite-place'),
            controller: _place,
            autofocus: widget.name.isNotEmpty,
            decoration: InputDecoration(
              labelText: RemindersStrings.place,
              errorText: _placeError,
            ),
            onSubmitted: (_) => _send(),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text(RemindersStrings.cancel),
      ),
      FilledButton(
        key: const Key('reminders-invite-send'),
        onPressed: _send,
        child: const Text(RemindersStrings.send),
      ),
    ],
  );
}
