import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/services/backup_service.dart';

import '../controller/backup_controller.dart';
import 'strings_vi.dart';

const _big = Size.fromHeight(56);

class BackupScreen extends ConsumerWidget {
  const BackupScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(backupControllerProvider);
    final c = ref.read(backupControllerProvider.notifier);
    final backups = s.backups;
    return Scaffold(
      key: const Key('stub-backup'),
      appBar: AppBar(title: const Text(BackupStrings.title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(BackupStrings.intro),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  const Icon(Icons.info_outline),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      BackupStrings.noMedia,
                      key: Key('backup-no-media'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (s.error case final e?)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                backupMessage(e),
                key: const Key('backup-error'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          if (s.notice case final n?)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(n, key: const Key('backup-notice')),
            ),
          if (s.busy) const LinearProgressIndicator(),
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const Key('backup-now'),
            style: FilledButton.styleFrom(minimumSize: _big),
            onPressed: s.busy
                ? null
                : () => c.backupNow(BackupStrings.backupDone),
            icon: const Icon(Icons.cloud_upload_outlined),
            label: const Text(BackupStrings.backupNow),
          ),
          if (backups == null && s.error != null && !s.busy)
            TextButton(
              key: const Key('backup-retry'),
              onPressed: c.refresh,
              child: const Text(BackupStrings.retry),
            ),
          if (backups != null) ...[
            const SizedBox(height: 24),
            Text(
              BackupStrings.list,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (backups.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text(BackupStrings.empty, key: Key('backup-empty')),
              ),
            for (final b in backups)
              Card(
                key: Key('backup-item-${b.id}'),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(BackupStrings.item(b)),
                      OutlinedButton(
                        key: Key('backup-restore-${b.id}'),
                        onPressed: s.busy
                            ? null
                            : () => _restore(context, ref, b),
                        child: const Text(BackupStrings.restore),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Future<void> _restore(
    BuildContext context,
    WidgetRef ref,
    BackupInfo b,
  ) async {
    final controller = ref.read(backupControllerProvider.notifier);
    final plan = await controller.prepareRestore(b);
    if (plan == null || !context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text(BackupStrings.restoreTitle),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(BackupStrings.restoreBody),
              const SizedBox(height: 12),
              Text(
                BackupStrings.restoreKept(plan.keptRecordings, plan.keptPhotos),
              ),
              const SizedBox(height: 12),
              Text(
                BackupStrings.restoreAtRisk(
                  plan.atRiskRecordings,
                  plan.atRiskPhotos,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text(BackupStrings.cancel),
          ),
          if (!plan.wouldLoseLinks)
            FilledButton(
              key: const Key('backup-restore-confirm'),
              onPressed: () => Navigator.pop(d, true),
              child: const Text(BackupStrings.restoreConfirm),
            ),
        ],
      ),
    );
    if (ok != true) return;
    await controller.applyRestore(plan, BackupStrings.restoreDone);
  }
}
