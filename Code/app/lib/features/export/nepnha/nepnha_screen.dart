import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/failure_messages.dart';
import 'package:nepnha_core/nepnha_core.dart';

import '../../../services/nepnha_archive_service.dart';
import 'nepnha_controller.dart';
import 'strings_vi.dart';

/// Màn Xuất, nhập tệp `.nepnha` hai chế độ (story 8.3).
class NepnhaScreen extends ConsumerStatefulWidget {
  const NepnhaScreen({super.key});

  @override
  ConsumerState<NepnhaScreen> createState() => _NepnhaScreenState();
}

class _NepnhaScreenState extends ConsumerState<NepnhaScreen> {
  bool _livingMedia = false;

  NepnhaController get _ctrl => ref.read(nepnhaControllerProvider.notifier);

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(nepnhaControllerProvider);
    const big = TextStyle(fontSize: 18);
    Widget button(String key, String label, VoidCallback onPressed) =>
        FilledButton(
          key: Key(key),
          style: FilledButton.styleFrom(minimumSize: const Size(48, 56)),
          onPressed: busy ? null : onPressed,
          child: Text(busy ? NepnhaStrings.busy : label, style: big),
        );
    final heading = Theme.of(context).textTheme.titleLarge;
    return Scaffold(
      appBar: AppBar(title: const Text(NepnhaStrings.title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(NepnhaStrings.backupHeading, style: heading),
          const SizedBox(height: 8),
          const Text(NepnhaStrings.backupIntro, style: big),
          const SizedBox(height: 12),
          button('nepnha-backup', NepnhaStrings.backupButton, _backup),
          const SizedBox(height: 32),
          Text(NepnhaStrings.relativesHeading, style: heading),
          const SizedBox(height: 8),
          const Text(NepnhaStrings.relativesIntro, style: big),
          SwitchListTile(
            key: const Key('nepnha-living-media'),
            contentPadding: EdgeInsets.zero,
            title: const Text(NepnhaStrings.livingMedia, style: big),
            value: _livingMedia,
            onChanged: busy ? null : (v) => setState(() => _livingMedia = v),
          ),
          button('nepnha-relatives', NepnhaStrings.relativesButton, _relatives),
          const SizedBox(height: 32),
          Text(NepnhaStrings.importHeading, style: heading),
          const SizedBox(height: 8),
          const Text(NepnhaStrings.importIntro, style: big),
          const SizedBox(height: 12),
          button('nepnha-import', NepnhaStrings.importButton, _import),
        ],
      ),
    );
  }

  Future<void> _backup() async {
    final pw = await _askPassword(NepnhaStrings.passwordTitle, required: true);
    if (pw == null) return;
    _report(await _ctrl.export(NepnhaMode.full, password: pw));
  }

  Future<void> _relatives() async {
    final pw = await _askPassword(
      NepnhaStrings.passwordOptionalTitle,
      required: false,
    );
    if (pw == null) return;
    _report(
      await _ctrl.export(
        NepnhaMode.relatives,
        password: pw,
        includeLivingMedia: _livingMedia,
      ),
    );
  }

  Future<void> _import() async {
    final Uint8List bytes;
    switch (await _ctrl.pick()) {
      case Ok(value: final b?):
        bytes = b;
      case Ok():
        return;
      case Err(:final failure):
        return _report(Err(failure));
    }
    String? pw;
    if (NepnhaArchiveService.isEncrypted(bytes)) {
      pw = await _askPassword(NepnhaStrings.openPasswordTitle, confirm: false);
      if (pw == null) return;
    }
    final NepnhaContent content;
    switch (await _ctrl.open(bytes, password: pw)) {
      case Ok(:final value):
        content = value;
      case Err(failure: Unknown(cause: NepnhaCorrupt())):
        return _snack(NepnhaStrings.wrongFile);
      case Err(:final failure):
        return _report(Err(failure));
    }
    if (!mounted) return;
    var sameAs = const <String, String>{};
    if (content.mode == NepnhaMode.full) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          key: const Key('nepnha-replace-dialog'),
          title: const Text(NepnhaStrings.replaceTitle),
          content: const Text(NepnhaStrings.replaceBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text(NepnhaStrings.cancel),
            ),
            FilledButton(
              key: const Key('nepnha-replace'),
              onPressed: () => Navigator.pop(c, true),
              child: const Text(NepnhaStrings.replace),
            ),
          ],
        ),
      );
      if (ok != true) return;
    } else {
      final found = await _ctrl.candidates(content);
      if (found.isNotEmpty) {
        if (!mounted) return;
        final chosen = await showDialog<Map<String, String>>(
          context: context,
          builder: (_) => _MergeDialog(candidates: found),
        );
        if (chosen == null) return;
        sameAs = chosen;
      }
    }
    final res = await _ctrl.import(content, sameAs: sameAs);
    if (res case Ok(:final value)) return _snack(NepnhaStrings.imported(value));
    _report(res);
  }

  void _report(Result<void> res) => _snack(switch (res) {
    Ok() => NepnhaStrings.shared,
    Err(failure: Unknown(cause: NepnhaPasswordRequired())) =>
      NepnhaStrings.passwordEmpty,
    Err(:final failure) => failureMessage(failure),
  });

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  /// Trả mật khẩu (có thể rỗng khi không bắt buộc); hủy → null.
  Future<String?> _askPassword(
    String title, {
    bool required = true,
    bool confirm = true,
  }) => showDialog<String>(
    context: context,
    builder: (_) =>
        _PasswordDialog(title: title, required: required, confirm: confirm),
  );
}

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog({
    required this.title,
    required this.required,
    required this.confirm,
  });

  final String title;
  final bool required;

  /// Đặt mật khẩu mới thì hỏi hai lần; mở tệp thì một lần.
  final bool confirm;

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _pw = TextEditingController();
  final _again = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _pw.dispose();
    _again.dispose();
    super.dispose();
  }

  void _submit() {
    final pw = _pw.text;
    final error = pw.isEmpty
        ? (widget.required ? NepnhaStrings.passwordEmpty : null)
        : widget.confirm && pw.length < 6
        ? NepnhaStrings.passwordShort
        : widget.confirm && pw != _again.text
        ? NepnhaStrings.passwordMismatch
        : null;
    if (error != null) return setState(() => _error = error);
    Navigator.pop(context, pw);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    key: const Key('nepnha-password-dialog'),
    title: Text(widget.title),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const Key('nepnha-password'),
            controller: _pw,
            obscureText: true,
            autofocus: true,
            decoration: InputDecoration(
              labelText: NepnhaStrings.password,
              errorText: widget.confirm ? null : _error,
            ),
            onSubmitted: widget.confirm ? null : (_) => _submit(),
          ),
          if (widget.confirm)
            TextField(
              key: const Key('nepnha-password-again'),
              controller: _again,
              obscureText: true,
              decoration: InputDecoration(
                labelText: NepnhaStrings.passwordAgain,
                errorText: _error,
              ),
              onSubmitted: (_) => _submit(),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text(NepnhaStrings.cancel),
      ),
      FilledButton(
        key: const Key('nepnha-password-ok'),
        onPressed: _submit,
        child: const Text(NepnhaStrings.ok),
      ),
    ],
  );
}

/// Hỏi gộp người nghi trùng (AC4); mặc định chọn sẵn các cặp cùng id.
class _MergeDialog extends StatefulWidget {
  const _MergeDialog({required this.candidates});

  final List<MergeCandidate> candidates;

  @override
  State<_MergeDialog> createState() => _MergeDialogState();
}

class _MergeDialogState extends State<_MergeDialog> {
  late final _on = [
    for (final c in widget.candidates) c.confidence == MergeConfidence.sameId,
  ];

  @override
  Widget build(BuildContext context) => AlertDialog(
    key: const Key('nepnha-merge-dialog'),
    title: const Text(NepnhaStrings.mergeTitle),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(NepnhaStrings.mergeBody),
          for (var i = 0; i < widget.candidates.length; i++)
            CheckboxListTile(
              key: Key('nepnha-merge-$i'),
              contentPadding: EdgeInsets.zero,
              value: _on[i],
              onChanged: (v) => setState(() => _on[i] = v ?? false),
              title: Text(
                NepnhaStrings.mergePair(
                  widget.candidates[i].incoming.fullName,
                  widget.candidates[i].local.fullName,
                ),
              ),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text(NepnhaStrings.cancel),
      ),
      FilledButton(
        key: const Key('nepnha-merge-ok'),
        onPressed: () => Navigator.pop(context, {
          for (var i = 0; i < widget.candidates.length; i++)
            if (_on[i])
              widget.candidates[i].incoming.id: widget.candidates[i].local.id,
        }),
        child: const Text(NepnhaStrings.merge),
      ),
    ],
  );
}
