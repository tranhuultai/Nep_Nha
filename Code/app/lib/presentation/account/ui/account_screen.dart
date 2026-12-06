import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/paths.dart';
import 'package:nepnha/presentation/auth/controller/auth_providers.dart';
import 'package:nepnha/presentation/auth/ui/strings_vi.dart';
import 'package:nepnha_core/nepnha_core.dart';

import '../controller/account_controller.dart';
import 'strings_vi.dart';

const _big = Size.fromHeight(56);

String _message(NepNhaFailure f) =>
    f is NetworkUnavailable ? AccountStrings.needNetwork : authMessage(f);

class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user =
        ref.watch(authUserProvider).value ??
        ref.read(authServiceProvider).currentUser;
    final s = ref.watch(accountControllerProvider);
    final c = ref.read(accountControllerProvider.notifier);
    return Scaffold(
      key: const Key('stub-account'),
      appBar: AppBar(title: const Text(AccountStrings.title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (user != null) ...[
            Text(
              user.displayName,
              key: const Key('account-name'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(user.email, key: const Key('account-email')),
            const SizedBox(height: 8),
            Text(
              user.emailVerified
                  ? AccountStrings.verified
                  : AccountStrings.notVerified,
              key: const Key('account-verified'),
            ),
            if (!user.emailVerified)
              Wrap(
                spacing: 8,
                children: [
                  TextButton(
                    key: const Key('account-resend'),
                    onPressed: s.busy
                        ? null
                        : () => c.resend(AccountStrings.resent),
                    child: const Text(AccountStrings.resend),
                  ),
                  TextButton(
                    key: const Key('account-reload'),
                    onPressed: s.busy ? null : c.reload,
                    child: const Text(AccountStrings.reload),
                  ),
                ],
              ),
          ],
          if (s.error case final e?)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                _message(e),
                key: const Key('account-error'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          if (s.notice case final n?)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(n, key: const Key('account-notice')),
            ),
          if (s.busy) const LinearProgressIndicator(),
          const SizedBox(height: 16),
          FilledButton.tonalIcon(
            key: const Key('account-backup'),
            style: FilledButton.styleFrom(minimumSize: _big),
            onPressed: () => context.push(AppPaths.backup),
            icon: const Icon(Icons.cloud_outlined),
            label: const Text(AccountStrings.backup),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const Key('account-sign-out'),
            style: OutlinedButton.styleFrom(minimumSize: _big),
            onPressed: s.busy ? null : c.signOut,
            icon: const Icon(Icons.logout),
            label: const Text(AccountStrings.signOut),
          ),
          const SizedBox(height: 32),
          TextButton.icon(
            key: const Key('account-delete'),
            style: TextButton.styleFrom(
              minimumSize: _big,
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: s.busy ? null : () => _delete(context, ref),
            icon: const Icon(Icons.delete_forever_outlined),
            label: const Text(AccountStrings.delete),
          ),
        ],
      ),
    );
  }

  /// AC1: xác nhận hai bước, bước hai hỏi lại mật khẩu.
  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    // Lấy trước mọi await: messenger gốc của MaterialApp còn sống sau khi router
    // chuyển sang màn đăng nhập, còn context của màn này thì không.
    final messenger = ScaffoldMessenger.of(context);
    final go = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text(AccountStrings.deleteTitle),
        content: const Text(AccountStrings.deleteWarn),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text(AccountStrings.cancel),
          ),
          FilledButton(
            key: const Key('account-delete-next'),
            onPressed: () => Navigator.pop(d, true),
            child: const Text(AccountStrings.next),
          ),
        ],
      ),
    );
    if (go != true || !context.mounted) return;
    final answer = await showDialog<({String password, bool wipe})>(
      context: context,
      builder: (_) => const _PasswordDialog(),
    );
    if (answer == null) return;
    final outcome = await ref
        .read(accountControllerProvider.notifier)
        .deleteAccount(answer.password, wipeLocal: answer.wipe);
    switch (outcome) {
      case DeleteAccountOutcome.deleted:
        messenger.showSnackBar(
          const SnackBar(content: Text(AccountStrings.deleted)),
        );
      case DeleteAccountOutcome.deletedLocalKept:
        messenger.showSnackBar(
          const SnackBar(
            content: Text(AccountStrings.deletedLocalKept),
            duration: Duration(seconds: 15),
          ),
        );
      case DeleteAccountOutcome.deletedMediaKept:
        messenger.showSnackBar(
          const SnackBar(
            content: Text(AccountStrings.deletedMediaKept),
            duration: Duration(seconds: 15),
          ),
        );
      case DeleteAccountOutcome.failed:
        break;
    }
  }
}

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog();

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _ctl = TextEditingController();
  bool _wipe = false;

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text(AccountStrings.passwordTitle),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          key: const Key('account-delete-password'),
          controller: _ctl,
          obscureText: true,
          decoration: const InputDecoration(labelText: AccountStrings.password),
        ),
        CheckboxListTile(
          key: const Key('account-delete-local'),
          contentPadding: EdgeInsets.zero,
          value: _wipe,
          onChanged: (v) => setState(() => _wipe = v ?? false),
          title: const Text(AccountStrings.wipeLocal),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text(AccountStrings.cancel),
      ),
      FilledButton(
        key: const Key('account-delete-confirm'),
        style: FilledButton.styleFrom(
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
        onPressed: () =>
            Navigator.pop(context, (password: _ctl.text, wipe: _wipe)),
        child: const Text(AccountStrings.confirmDelete),
      ),
    ],
  );
}
