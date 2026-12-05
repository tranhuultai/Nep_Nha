import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:just_audio/just_audio.dart';
import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/app/dependency_injection/media_storage_providers.dart';
import 'package:nepnha/app/dependency_injection/recording_providers.dart';
import 'package:nepnha/features/family_rules/controller/family_rules_controller.dart'
    show familyClockProvider;
import 'package:nepnha_core/nepnha_core.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:uuid/uuid.dart';
import 'package:yaml/yaml.dart';

part 'recording_controller.g.dart';

/// Micro và loa. Test thay bằng bản giả (story 5.2: mock recorder).
abstract interface class AudioDevice {
  /// Xin quyền micro (chỉ lúc bấm ghi, 5.2 AC2) rồi bắt đầu ghi; false khi bị từ chối.
  Future<bool> start();

  /// Dừng ghi; trả tệp tạm, null nếu không có gì được ghi.
  Future<String?> stop();

  /// Xóa tệp tạm sau khi đã chép vào kho media.
  Future<void> discard(String tempPath);

  Future<void> play(String path);
}

final class PluginAudioDevice implements AudioDevice {
  final _recorder = AudioRecorder();
  final _player = AudioPlayer();

  @override
  Future<bool> start() async {
    if (!await _recorder.hasPermission()) return false;
    final dir = await getTemporaryDirectory();
    final name = 'loi-ke-${DateTime.now().microsecondsSinceEpoch}.m4a';
    await _recorder.start(const RecordConfig(), path: '${dir.path}/$name');
    return true;
  }

  @override
  Future<String?> stop() => _recorder.stop();

  @override
  Future<void> discard(String tempPath) async {
    final f = File(tempPath);
    if (await f.exists()) await f.delete();
  }

  @override
  Future<void> play(String path) async {
    await _player.setFilePath(path);
    unawaited(_player.play()); // play() chỉ xong khi phát hết
  }

  Future<void> dispose() async {
    await _recorder.dispose();
    await _player.dispose();
  }
}

@Riverpod(keepAlive: true)
AudioDevice audioDevice(Ref ref) {
  final d = PluginAudioDevice();
  ref.onDispose(d.dispose);
  return d;
}

/// Đọc bộ câu hỏi `prompts.yaml` (bản chép của `Code/content/prompts.yaml`).
List<PromptQuestion> parsePrompts(String source) => [
  for (final m in (loadYaml(source) as YamlMap)['questions'] as YamlList)
    switch (PromptQuestion.fromMap(Map<String, Object?>.from(m as YamlMap))) {
      Ok(:final value) => value,
      Err(:final failure) => throw FormatException('prompts.yaml: $failure'),
    },
];

@Riverpod(keepAlive: true)
Future<List<PromptQuestion>> promptQuestions(Ref ref) async =>
    parsePrompts(await rootBundle.loadString('assets/prompts.yaml'));

@riverpod
Stream<FamilySnapshot> recordingFamily(Ref ref) =>
    ref.watch(familyReaderProvider).watch();

/// Câu hỏi theo thứ tự của PromptService (5.2 AC1); null khi còn đang tải.
@riverpod
Result<List<PromptSuggestion>>? recordingPrompts(
  Ref ref,
  String tellerId,
  String subjectId,
) {
  final s = ref.watch(recordingFamilyProvider).value;
  final questions = ref.watch(promptQuestionsProvider).value;
  if (s == null || questions == null) return null;
  return PromptService(
    family: ref.watch(familyReaderProvider),
    questions: questions,
    clock: ref.watch(familyClockProvider),
    addressResolver: KinshipPromptResolver(
      KinshipService(s),
      s.household.regionDefault,
    ),
  ).promptsFor(tellerId, subjectId);
}

@Riverpod(keepAlive: true)
RecordingActions recordingActions(Ref ref) => RecordingActions(ref);

class RecordingActions {
  RecordingActions(this._ref);

  final Ref _ref;
  static const _uuid = Uuid();

  AudioDevice get _device => _ref.read(audioDeviceProvider);

  /// Lỗi plugin không được ném qua lớp (ADR-006).
  Future<Result<bool>> start() async {
    try {
      return Ok(await _device.start());
    } on Object catch (e) {
      return Err(Unknown(e));
    }
  }

  Future<Result<String?>> stop() async {
    try {
      return Ok(await _device.stop());
    } on Object catch (e) {
      return Err(Unknown(e));
    }
  }

  /// Chép tệp tạm vào kho media rồi lưu bản ghi (5.2 AC3).
  Future<Result<void>> save({
    required String tellerId,
    required String subjectId,
    String? promptId,
    required String tempPath,
    required bool consentRecorded,
    required int durationSeconds,
  }) async {
    final media = _ref.read(mediaStorageProvider);
    final stored = await media.importFile(tempPath);
    try {
      await _device.discard(tempPath); // chép được hay không cũng bỏ tệp tạm
    } on Object {
      // Tệp tạm nằm trong thư mục cache, hệ điều hành tự dọn.
    }
    final String path;
    switch (stored) {
      case Ok(:final value):
        path = value;
      case Err(:final failure):
        return Err(failure);
    }
    final saved = await _ref
        .read(recordingRepositoryProvider)
        .save(
          Recording(
            id: _uuid.v4(),
            tellerId: tellerId,
            subjectId: subjectId,
            promptId: promptId,
            filePath: path,
            consentRecorded: consentRecorded,
            durationSeconds: durationSeconds,
            createdAt: _ref.read(familyClockProvider).nowUtc(),
          ),
        );
    if (saved case Err(:final failure)) {
      // Không để tệp mồ côi; xóa cũng lỗi thì báo kèm đường dẫn để dọn sau.
      return switch (await media.delete(path)) {
        Ok() => Err(failure),
        Err(failure: final cleanup) => Err(
          Unknown((save: failure, orphanMedia: path, cleanup: cleanup)),
        ),
      };
    }
    return saved;
  }

  /// `Ok(false)`: tệp không có trên máy này (ví dụ bản ghi mẫu, hoặc khôi phục chưa có media).
  Future<Result<bool>> play(Recording r) async {
    final media = _ref.read(mediaStorageProvider);
    if (!await media.exists(r.filePath)) return const Ok(false);
    final abs = await media.absolutePath(r.filePath);
    if (abs case Err(:final failure)) return Err(failure);
    try {
      await _device.play((abs as Ok<String>).value);
      return const Ok(true);
    } on Object catch (e) {
      return Err(Unknown(e));
    }
  }
}
