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

/// Bản ghi đã dừng nhưng chưa lưu được; tệp tạm còn giữ để lưu lại hoặc bỏ.
typedef UnsavedRecording = ({
  String tellerId,
  String subjectId,
  String? promptId,
  String tempPath,
  bool consentRecorded,
  int durationSeconds,
});

/// Giữ bản ghi lưu lỗi qua cả lúc màn ghi bị đóng (review PR #67).
// shortcut: chỉ giữ trong bộ nhớ, tắt hẳn ứng dụng là mất; cần giữ qua lần mở sau thì ghi vào family.db.
@Riverpod(keepAlive: true)
class UnsavedRecordingHolder extends _$UnsavedRecordingHolder {
  @override
  UnsavedRecording? build() => null;

  void set(UnsavedRecording? r) => state = r;
}

/// Đang dừng hoặc lưu một bản ghi. Dùng chung mọi lần mở màn: màn bị đóng ngang
/// rồi mở lại ngay thì chưa ghi tiếp được cho tới khi lần lưu trước xong (review #75).
@Riverpod(keepAlive: true)
class RecordingSaving extends _$RecordingSaving {
  @override
  bool build() => false;

  void set(bool v) => state = v;
}

@Riverpod(keepAlive: true)
RecordingActions recordingActions(Ref ref) => RecordingActions(ref);

class RecordingActions {
  RecordingActions(this._ref);

  final Ref _ref;
  static const _uuid = Uuid();

  AudioDevice get _device => _ref.read(audioDeviceProvider);
  int _active = 0;

  /// Giữ [recordingSavingProvider] bật trong suốt [body].
  Future<T> _locked<T>(Future<T> Function() body) async {
    final lock = _ref.read(recordingSavingProvider.notifier);
    _active++;
    lock.set(true);
    try {
      return await body();
    } finally {
      _active--;
      lock.set(_active > 0);
    }
  }

  /// Dừng micro rồi lưu (5.2 AC3); null khi không có gì được ghi.
  Future<Result<void>?> stopAndSave({
    required String tellerId,
    required String subjectId,
    String? promptId,
    required bool consentRecorded,
    required int durationSeconds,
  }) => _locked(() async {
    final String? path;
    switch (await stop()) {
      case Ok(:final value):
        path = value;
      case Err(:final failure):
        return Err(failure);
    }
    if (path == null) return null;
    return save(
      tellerId: tellerId,
      subjectId: subjectId,
      promptId: promptId,
      tempPath: path,
      consentRecorded: consentRecorded,
      durationSeconds: durationSeconds,
    );
  });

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

  /// Chép tệp tạm vào kho media rồi lưu bản ghi (5.2 AC3). Chỉ bỏ tệp tạm khi
  /// đã lưu xong; lỗi thì giữ tệp tạm trong [unsavedRecordingHolderProvider].
  Future<Result<void>> save({
    required String tellerId,
    required String subjectId,
    String? promptId,
    required String tempPath,
    required bool consentRecorded,
    required int durationSeconds,
  }) async {
    final holder = _ref.read(unsavedRecordingHolderProvider.notifier);
    final r = await _store(
      tellerId: tellerId,
      subjectId: subjectId,
      promptId: promptId,
      tempPath: tempPath,
      consentRecorded: consentRecorded,
      durationSeconds: durationSeconds,
    );
    if (r is Err) {
      holder.set((
        tellerId: tellerId,
        subjectId: subjectId,
        promptId: promptId,
        tempPath: tempPath,
        consentRecorded: consentRecorded,
        durationSeconds: durationSeconds,
      ));
      return r;
    }
    // Chỉ gỡ đúng bản vừa lưu: một lần lưu cũ xong muộn không được xóa bản chờ mới hơn.
    if (_ref.read(unsavedRecordingHolderProvider)?.tempPath == tempPath) {
      holder.set(null);
    }
    try {
      await _device.discard(tempPath);
    } on Object {
      // Tệp tạm nằm trong thư mục cache, hệ điều hành tự dọn.
    }
    return r;
  }

  bool get hasUnsaved => _ref.read(unsavedRecordingHolderProvider) != null;

  /// Lưu lại bản ghi đang giữ; không có gì để lưu thì `Ok`.
  Future<Result<void>> retryUnsaved() => _locked(() async {
    final u = _ref.read(unsavedRecordingHolderProvider);
    if (u == null) return const Ok(null);
    return save(
      tellerId: u.tellerId,
      subjectId: u.subjectId,
      promptId: u.promptId,
      tempPath: u.tempPath,
      consentRecorded: u.consentRecorded,
      durationSeconds: u.durationSeconds,
    );
  });

  /// Người dùng chọn bỏ bản ghi chưa lưu.
  Future<void> discardUnsaved() async {
    final holder = _ref.read(unsavedRecordingHolderProvider.notifier);
    final u = _ref.read(unsavedRecordingHolderProvider);
    holder.set(null);
    if (u == null) return;
    try {
      await _device.discard(u.tempPath);
    } on Object {
      // Như trên: hệ điều hành tự dọn thư mục cache.
    }
  }

  Future<Result<void>> _store({
    required String tellerId,
    required String subjectId,
    String? promptId,
    required String tempPath,
    required bool consentRecorded,
    required int durationSeconds,
  }) async {
    final media = _ref.read(mediaStorageProvider);
    final String path;
    switch (await media.importFile(tempPath)) {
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
