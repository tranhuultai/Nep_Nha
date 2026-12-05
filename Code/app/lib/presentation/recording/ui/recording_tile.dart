import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/failure_messages.dart';
import 'package:nepnha_core/nepnha_core.dart';

import '../controller/recording_controller.dart';
import 'strings_vi.dart';

/// Một lời kể đã ghi, có nút nghe lại (5.2 AC3, AC5).
class RecordingTile extends ConsumerWidget {
  const RecordingTile({
    super.key,
    required this.recording,
    required this.snapshot,
  });

  final Recording recording;
  final FamilySnapshot snapshot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = recording;
    String name(String id) => snapshot.personById(id)?.fullName ?? '—';
    return ListTile(
      key: Key('recording-${r.id}'),
      leading: const Icon(Icons.record_voice_over_outlined),
      title: Text(RecordingStrings.tile(name(r.tellerId), name(r.subjectId))),
      subtitle: Text(
        RecordingStrings.details(
          r.createdAt,
          r.durationSeconds,
          r.consentRecorded,
        ),
      ),
      trailing: IconButton(
        key: Key('recording-play-${r.id}'),
        tooltip: RecordingStrings.play,
        icon: const Icon(Icons.play_arrow),
        onPressed: () async {
          final res = await ref.read(recordingActionsProvider).play(r);
          final error = switch (res) {
            Ok(value: true) => null,
            Ok(value: false) => RecordingStrings.fileMissing,
            Err(:final failure) => failureMessage(failure),
          };
          if (error != null && context.mounted) {
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(error)));
          }
        },
      ),
    );
  }
}
