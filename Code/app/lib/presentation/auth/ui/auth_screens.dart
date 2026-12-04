import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/paths.dart';

import '../controller/auth_providers.dart';
import 'strings_vi.dart';

const _big = Size(48, 56);

/// Màn Khởi động: logo, Bắt đầu, Tạo tài khoản mới (Hình 4.9).
class StartScreen extends StatelessWidget {
  const StartScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                AuthStrings.appName,
                key: const Key('stub-auth-start'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.displaySmall,
              ),
              const SizedBox(height: 8),
              const Text(AuthStrings.tagline, textAlign: TextAlign.center),
              const SizedBox(height: 32),
              FilledButton(
                key: const Key('auth-go-sign-in'),
                style: FilledButton.styleFrom(minimumSize: _big),
                onPressed: () => context.push(AppPaths.signIn),
                child: const Text(AuthStrings.start),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                key: const Key('auth-go-sign-up'),
                style: OutlinedButton.styleFrom(minimumSize: _big),
                onPressed: () => context.push(AppPaths.signUp),
                child: const Text(AuthStrings.createAccount),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Widget _status(BuildContext context, AuthFormState s) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    if (s.error != null)
      Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Text(
          authMessage(s.error!),
          key: const Key('auth-error'),
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      ),
    if (s.notice != null)
      Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Text(s.notice!, key: const Key('auth-notice')),
      ),
  ],
);

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Màn trước (đăng nhập ↔ tạo tài khoản) có thể còn để lại lỗi cũ.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.invalidate(authControllerProvider);
    });
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(authControllerProvider);
    final c = ref.read(authControllerProvider.notifier);
    return Scaffold(
      key: const Key('stub-auth-sign-in'),
      appBar: AppBar(title: const Text(AuthStrings.signInTitle)),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            TextFormField(
              key: const Key('auth-email'),
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(labelText: AuthStrings.email),
              validator: (v) => AuthStrings.validEmail(v ?? '')
                  ? null
                  : AuthStrings.emailInvalid,
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('auth-password'),
              controller: _password,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: AuthStrings.password,
              ),
              validator: (v) =>
                  (v ?? '').isEmpty ? AuthStrings.passwordShort : null,
            ),
            _status(context, s),
            const SizedBox(height: 24),
            FilledButton(
              key: const Key('auth-sign-in'),
              style: FilledButton.styleFrom(minimumSize: _big),
              onPressed: s.busy
                  ? null
                  : () async {
                      if (!_form.currentState!.validate()) return;
                      final ok = await c.signIn(_email.text, _password.text);
                      if (ok && context.mounted) context.go(AppPaths.today);
                    },
              child: const Text(AuthStrings.signIn),
            ),
            TextButton(
              key: const Key('auth-forgot'),
              onPressed: s.busy ? null : () => _forgot(context),
              child: const Text(AuthStrings.forgot),
            ),
            TextButton(
              onPressed: () => context.pushReplacement(AppPaths.signUp),
              child: const Text(AuthStrings.noAccount),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _forgot(BuildContext context) async {
    final email = await showDialog<String>(
      context: context,
      builder: (_) => _ResetDialog(initial: _email.text),
    );
    if (email == null) return;
    if (!AuthStrings.validEmail(email)) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text(AuthStrings.emailInvalid)));
      }
      return;
    }
    await ref
        .read(authControllerProvider.notifier)
        .resetPassword(email, AuthStrings.resetSent);
  }
}

/// Hộp nhập email đặt lại mật khẩu; tự giữ controller để không bị hủy khi hộp còn đang đóng.
class _ResetDialog extends StatefulWidget {
  const _ResetDialog({required this.initial});

  final String initial;

  @override
  State<_ResetDialog> createState() => _ResetDialogState();
}

class _ResetDialogState extends State<_ResetDialog> {
  late final _ctl = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text(AuthStrings.forgotTitle),
    content: TextField(
      key: const Key('auth-reset-email'),
      controller: _ctl,
      keyboardType: TextInputType.emailAddress,
      decoration: const InputDecoration(labelText: AuthStrings.email),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text(AuthStrings.cancel),
      ),
      FilledButton(
        key: const Key('auth-reset-send'),
        onPressed: () => Navigator.pop(context, _ctl.text),
        child: const Text(AuthStrings.send),
      ),
    ],
  );
}

class SignUpScreen extends ConsumerStatefulWidget {
  const SignUpScreen({super.key});

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends ConsumerState<SignUpScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _agree = false;
  bool _agreeError = false;

  @override
  void initState() {
    super.initState();
    // Màn trước (đăng nhập ↔ tạo tài khoản) có thể còn để lại lỗi cũ.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.invalidate(authControllerProvider);
    });
  }

  @override
  void dispose() {
    for (final c in [_name, _email, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(authControllerProvider);
    return Scaffold(
      key: const Key('stub-auth-sign-up'),
      appBar: AppBar(title: const Text(AuthStrings.signUpTitle)),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            TextFormField(
              key: const Key('auth-name'),
              controller: _name,
              decoration: const InputDecoration(labelText: AuthStrings.name),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? AuthStrings.nameRequired : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('auth-email'),
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: AuthStrings.email),
              validator: (v) => AuthStrings.validEmail(v ?? '')
                  ? null
                  : AuthStrings.emailInvalid,
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('auth-password'),
              controller: _password,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: AuthStrings.password,
              ),
              validator: (v) =>
                  (v ?? '').length < 8 ? AuthStrings.passwordShort : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('auth-confirm'),
              controller: _confirm,
              obscureText: true,
              decoration: const InputDecoration(labelText: AuthStrings.confirm),
              validator: (v) =>
                  v != _password.text ? AuthStrings.confirmMismatch : null,
            ),
            CheckboxListTile(
              key: const Key('auth-agree'),
              value: _agree,
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              title: const Text(AuthStrings.agree),
              subtitle: _agreeError ? const Text(AuthStrings.mustAgree) : null,
              onChanged: (v) => setState(() {
                _agree = v ?? false;
                _agreeError = false;
              }),
            ),
            _status(context, s),
            const SizedBox(height: 24),
            FilledButton(
              key: const Key('auth-sign-up'),
              style: FilledButton.styleFrom(minimumSize: _big),
              onPressed: s.busy ? null : () => _submit(context),
              child: const Text(AuthStrings.signUp),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submit(BuildContext context) async {
    final valid = _form.currentState!.validate();
    setState(() => _agreeError = !_agree);
    if (!valid || !_agree) return;
    final ok = await ref
        .read(authControllerProvider.notifier)
        .signUp(_name.text, _email.text, _password.text);
    if (!ok || !context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text(AuthStrings.verifySent)));
    context.go(AppPaths.today);
  }
}
