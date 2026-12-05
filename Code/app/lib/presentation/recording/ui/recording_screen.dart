import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/failure_messages.dart';
import 'package:nepnha_core/nepnha_core.dart' hide Card;

import '../controller/recording_controller.dart';
import 'recording_tile.dart';
import 'strings_vi.dart';

/// Màn Ghi lời kể (story 5.2): chọn người kể, người được kể, ghi theo từng câu gợi ý.
class RecordingScreen extends ConsumerStatefulWidget {
  const RecordingScreen({super.key, this.subjectId});

  final String? subjectId;

  @override
  ConsumerState<RecordingScreen> createState() => _RecordingScreenState();
}

class _RecordingScreenState extends ConsumerState<RecordingScreen>
    with WidgetsBindingObserver {
  String? _teller;
  late String? _subject = widget.subjectId;

  /// Câu đang ghi; '' là ghi không theo câu nào. null: không ghi.
  String? _recordingPrompt;
  final _watch = Stopwatch();

  /// Người kể này đã có một bản ghi mở đầu bằng lời đồng ý trong lần mở màn này.
  bool _consentDone = false;
  bool _consentThis = false;
  bool _busy = false;
  late final RecordingActions _actions;
  ScaffoldMessengerState? _messenger;

  @override
  void initState() {
    super.initState();
    _actions = ref.read(recordingActionsProvider);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _messenger = ScaffoldMessenger.maybeOf(context);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // Màn bị thay mà không qua nút quay lại (đổi thẻ, router.pop) giữa lúc ghi:
    // vẫn lưu phần đã ghi; lưu lỗi thì bản ghi được giữ để lưu lại, và báo ở màn kế tiếp.
    if (_recordingPrompt != null) {
      final messenger = _messenger;
      unawaited(
        _finish().then((r) {
          if (r is Err) {
            messenger?.showSnackBar(SnackBar(content: Text(_failText())));
          }
        }),
      );
    }
    super.dispose();
  }

  /// Dừng ghi và lưu; null khi không có gì được ghi. Không đụng tới giao diện.
  Future<Result<void>?> _finish() async {
    final prompt = _recordingPrompt!;
    final teller = _teller!;
    final subject = _subject!;
    final consent = _consentThis;
    _watch.stop();
    final seconds = _watch.elapsed.inSeconds;
    final String? path;
    switch (await _actions.stop()) {
      case Ok(:final value):
        path = value;
      case Err(:final failure):
        return Err(failure);
    }
    if (path == null) return null;
    return _actions.save(
      tellerId: teller,
      subjectId: subject,
      promptId: prompt.isEmpty ? null : prompt,
      tempPath: path,
      consentRecorded: consent,
      durationSeconds: seconds,
    );
  }

  /// Có cuộc gọi hay rời ứng dụng giữa lúc ghi: dừng và giữ phần đã ghi.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_recordingPrompt != null &&
        (state == AppLifecycleState.paused ||
            state == AppLifecycleState.hidden)) {
      _stop(interrupted: true);
    }
  }

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _record(String promptId, String tellerName) async {
    if (!_consentDone) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          key: const Key('rec-consent'),
          title: const Text(RecordingStrings.consentTitle),
          content: Text(RecordingStrings.consentBody(tellerName)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text(RecordingStrings.cancel),
            ),
            FilledButton(
              key: const Key('rec-consent-ok'),
              onPressed: () => Navigator.pop(c, true),
              child: const Text(RecordingStrings.consentOk),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    setState(() => _busy = true);
    final started = await _actions.start();
    if (!mounted) return;
    setState(() => _busy = false);
    switch (started) {
      case Ok(value: true):
        setState(() {
          _recordingPrompt = promptId;
          _consentThis = !_consentDone;
          _watch
            ..reset()
            ..start();
        });
      case Ok(value: false):
        _say(RecordingStrings.micDenied);
      case Err(:final failure):
        _say(failureMessage(failure));
    }
  }

  /// Dừng và lưu; true khi không còn gì phải giữ lại (đã lưu hoặc không ghi được gì).
  Future<bool> _stop({bool interrupted = false}) async {
    if (_recordingPrompt == null) return true;
    final pending = _finish();
    setState(() {
      _recordingPrompt = null;
      _busy = true;
    });
    final saved = await pending;
    if (!mounted) return saved is! Err;
    setState(() => _busy = false);
    switch (saved) {
      case null:
        _say(RecordingStrings.nothingRecorded);
      case Ok():
        if (_consentThis) setState(() => _consentDone = true);
        _say(
          interrupted ? RecordingStrings.interrupted : RecordingStrings.saved,
        );
      case Err():
        _say(_failText());
    }
    return saved is! Err;
  }

  /// Lưu lỗi mà còn giữ tệp tạm thì mời lưu lại; dừng ghi lỗi thì không còn gì để giữ.
  String _failText() => _actions.hasUnsaved
      ? RecordingStrings.notSaved
      : RecordingStrings.stopFailed;

  Future<void> _retryUnsaved() async {
    setState(() => _busy = true);
    final r = await _actions.retryUnsaved();
    if (!mounted) return;
    setState(() => _busy = false);
    _say(r is Err ? RecordingStrings.notSaved : RecordingStrings.saved);
  }

  Future<void> _discardUnsaved() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text(RecordingStrings.discardTitle),
        content: const Text(RecordingStrings.discardBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text(RecordingStrings.cancel),
          ),
          FilledButton(
            key: const Key('rec-unsaved-discard-ok'),
            onPressed: () => Navigator.pop(c, true),
            child: const Text(RecordingStrings.discard),
          ),
        ],
      ),
    );
    if (ok == true) await _actions.discardUnsaved();
  }

  @override
  Widget build(BuildContext context) {
    final family = ref.watch(recordingFamilyProvider);
    // Bấm quay lại giữa lúc ghi: chờ dừng và lưu xong mới rời màn; lưu lỗi thì ở lại báo lỗi.
    return PopScope(
      canPop: _recordingPrompt == null && !_busy,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || _recordingPrompt == null) return;
        if (await _stop() && context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        key: const Key('stub-recording'),
        appBar: AppBar(title: const Text(RecordingStrings.title)),
        body: switch (family) {
          AsyncValue(:final value?) => _body(value),
          AsyncError(:final error) => Center(
            child: Text(failureMessage(Unknown(error))),
          ),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ),
    );
  }

  Widget _body(FamilySnapshot s) {
    final living = s.persons.where((p) => p.isLiving).toList();
    if (living.isEmpty) {
      return const Center(child: Text(RecordingStrings.noTeller));
    }
    final teller = s.personById(_teller ?? '');
    final subject = s.personById(_subject ?? '');
    final unsaved = ref.watch(unsavedRecordingHolderProvider);
    // Còn bản ghi chưa lưu thì xử lý xong mới ghi tiếp, để không bản nào bị quên.
    final locked = _recordingPrompt != null || _busy || unsaved != null;
    final done = [
      for (final r in s.recordings)
        if (r.tellerId == teller?.id && r.subjectId == subject?.id) r,
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (unsaved != null)
          Card(
            key: const Key('rec-unsaved'),
            color: Theme.of(context).colorScheme.errorContainer,
            child: Column(
              children: [
                const ListTile(
                  leading: Icon(Icons.warning_amber),
                  title: Text(RecordingStrings.unsaved),
                ),
                OverflowBar(
                  alignment: MainAxisAlignment.end,
                  spacing: 8,
                  children: [
                    TextButton(
                      key: const Key('rec-unsaved-discard'),
                      onPressed: _busy ? null : _discardUnsaved,
                      child: const Text(RecordingStrings.discard),
                    ),
                    FilledButton(
                      key: const Key('rec-unsaved-retry'),
                      onPressed: _busy ? null : _retryUnsaved,
                      child: const Text(RecordingStrings.retry),
                    ),
                  ],
                ),
              ],
            ),
          ),
        DropdownButtonFormField<String>(
          key: const Key('rec-teller'),
          initialValue: teller?.id,
          decoration: const InputDecoration(labelText: RecordingStrings.teller),
          items: [
            for (final p in living)
              DropdownMenuItem(value: p.id, child: Text(p.fullName)),
          ],
          onChanged: locked
              ? null
              : (v) => setState(() {
                  _teller = v;
                  _consentDone = false; // người kể mới phải nói lời đồng ý
                }),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          key: const Key('rec-subject'),
          initialValue: subject?.id,
          decoration: const InputDecoration(
            labelText: RecordingStrings.subject,
          ),
          items: [
            for (final p in s.persons)
              DropdownMenuItem(value: p.id, child: Text(p.fullName)),
          ],
          onChanged: locked ? null : (v) => setState(() => _subject = v),
        ),
        const SizedBox(height: 16),
        if (teller == null || subject == null)
          const Text(RecordingStrings.pickBoth)
        else ...[
          if (_recordingPrompt != null)
            Card(
              key: const Key('rec-active'),
              color: Theme.of(context).colorScheme.errorContainer,
              child: const ListTile(
                leading: Icon(Icons.mic),
                title: Text(RecordingStrings.recordingNow),
              ),
            ),
          ..._prompts(s, teller, subject, locked),
          const SizedBox(height: 16),
          Text(
            RecordingStrings.recorded,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (done.isEmpty) const Text(RecordingStrings.noneRecorded),
          for (final r in done) RecordingTile(recording: r, snapshot: s),
        ],
      ],
    );
  }

  List<Widget> _prompts(
    FamilySnapshot s,
    Person teller,
    Person subject,
    bool locked,
  ) {
    final prompts = ref.watch(recordingPromptsProvider(teller.id, subject.id));
    return switch (prompts) {
      null => [const Center(child: CircularProgressIndicator())],
      Err(:final failure) => [Text(failureMessage(failure))],
      Ok(value: []) => [const Text(RecordingStrings.noPrompts)],
      Ok(:final value) => [
        for (final p in value)
          Card(
            key: Key('rec-prompt-${p.id}'),
            child: ListTile(
              title: Text(p.text),
              subtitle: _promptNote(s, teller, subject, p),
              trailing: _recordingPrompt == p.id
                  ? FilledButton.icon(
                      key: const Key('rec-stop'),
                      onPressed: _busy ? null : _stop,
                      icon: const Icon(Icons.stop),
                      label: const Text(RecordingStrings.stop),
                    )
                  : OutlinedButton.icon(
                      key: Key('rec-record-${p.id}'),
                      onPressed: locked
                          ? null
                          : () => _record(p.id, teller.fullName),
                      icon: const Icon(Icons.mic_none),
                      label: const Text(RecordingStrings.record),
                    ),
            ),
          ),
      ],
    };
  }

  Widget? _promptNote(
    FamilySnapshot s,
    Person teller,
    Person subject,
    PromptSuggestion p,
  ) {
    final n = s.recordings
        .where(
          (r) =>
              r.tellerId == teller.id &&
              r.subjectId == subject.id &&
              r.promptId == p.id,
        )
        .length;
    final notes = [
      if (p.fillsMissing) RecordingStrings.missing,
      if (n > 0) RecordingStrings.recordedTimes(n),
    ];
    return notes.isEmpty ? null : Text(notes.join(' · '));
  }
}
