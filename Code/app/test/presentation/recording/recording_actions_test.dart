// Story 5.2, review PR #67: dọn tệp tạm và tệp media ở mọi nhánh lỗi của RecordingActions.save.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/app/dependency_injection/media_storage_providers.dart';
import 'package:nepnha/app/dependency_injection/recording_providers.dart';
import 'package:nepnha/domain/repositories/media_storage.dart';
import 'package:nepnha/domain/repositories/recording_repository.dart';
import 'package:nepnha/features/family_rules/controller/family_rules_controller.dart';
import 'package:nepnha/infrastructure/storage/in_memory_media_storage.dart';
import 'package:nepnha/presentation/recording/controller/recording_controller.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import '../../features/today/today_harness.dart';

const _boom = Unknown('hỏng');

final class _Device implements AudioDevice {
  final discarded = <String>[];
  Completer<String?>? stopResult;

  @override
  Future<void> discard(String tempPath) async => discarded.add(tempPath);

  @override
  Future<void> play(String path) async {}

  @override
  Future<bool> start() async => true;

  @override
  Future<String?> stop() async => stopResult?.future;
}

/// Kho media trong bộ nhớ, xóa có thể lỗi.
final class _Media implements MediaStorage {
  final inner = InMemoryMediaStorage();
  bool failDelete = false;

  @override
  Future<Result<void>> delete(String p) async =>
      failDelete ? const Err(_boom) : inner.delete(p);

  @override
  Future<Result<String>> importFile(String p) => inner.importFile(p);

  @override
  Future<Result<String>> saveBytes(List<int> b, {required String extension}) =>
      inner.saveBytes(b, extension: extension);

  @override
  Future<Result<String>> absolutePath(String p) => inner.absolutePath(p);

  @override
  Future<bool> exists(String p) => inner.exists(p);
}

final class _FailingRecordings implements RecordingRepository {
  @override
  Future<Result<void>> save(Recording r) async => const Err(_boom);

  @override
  Future<Result<Recording?>> byId(String id) async => const Ok(null);

  @override
  Stream<List<Recording>> watchAll() => const Stream.empty();

  @override
  Stream<List<Recording>> watchBySubject(String subjectId) =>
      const Stream.empty();

  @override
  Future<Result<void>> delete(String id) async => const Ok(null);
}

void main() {
  late _Device device;
  late _Media media;

  ProviderContainer open({bool failingRepo = false}) {
    device = _Device();
    media = _Media();
    final c = ProviderContainer(
      overrides: [
        storeOverride(sampleFamily()),
        familyClockProvider.overrideWithValue(defaultClock()),
        audioDeviceProvider.overrideWithValue(device),
        mediaStorageProvider.overrideWithValue(media),
        if (failingRepo)
          recordingRepositoryProvider.overrideWithValue(_FailingRecordings()),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  Future<Result<void>> save(ProviderContainer c, String temp) => c
      .read(recordingActionsProvider)
      .save(
        tellerId: khangId,
        subjectId: khangId,
        tempPath: temp,
        consentRecorded: true,
        durationSeconds: 3,
      );

  UnsavedRecording? unsaved(ProviderContainer c) =>
      c.read(unsavedRecordingHolderProvider);

  test('Chép vào kho lỗi: giữ tệp tạm, lưu lại được sau', () async {
    final c = open();
    final r = await save(c, '/tmp/a.m4a'); // chưa seed → importFile Err
    expect(r, isA<Err<void>>());
    expect(device.discarded, isEmpty, reason: 'tệp tạm là bản duy nhất');
    expect(unsaved(c)?.tempPath, '/tmp/a.m4a');

    media.inner.seedSource('/tmp/a.m4a', [1, 2, 3]);
    expect(
      await c.read(recordingActionsProvider).retryUnsaved(),
      isA<Ok<void>>(),
    );
    expect(device.discarded, ['/tmp/a.m4a']);
    expect(unsaved(c), isNull);
    expect(media.inner.files, hasLength(1));
  });

  test('Lưu bản ghi lỗi: xóa tệp media vừa chép, giữ tệp tạm', () async {
    final c = open(failingRepo: true);
    media.inner.seedSource('/tmp/a.m4a', [1, 2, 3]);
    expect(await save(c, '/tmp/a.m4a'), const Err<void>(_boom));
    expect(device.discarded, isEmpty);
    expect(media.inner.files, isEmpty);
    expect(unsaved(c)?.durationSeconds, 3);
  });

  test('Lần lưu xong muộn không gỡ bản chờ của một lần lưu lỗi khác', () async {
    final c = open();
    await save(c, '/tmp/a.m4a'); // lỗi: giữ a
    media.inner.seedSource('/tmp/b.m4a', [1]);
    expect(await save(c, '/tmp/b.m4a'), isA<Ok<void>>());
    expect(unsaved(c)?.tempPath, '/tmp/a.m4a');
  });

  test('Khóa dùng chung bật suốt lúc dừng và lưu, tắt khi xong', () async {
    final c = open();
    device.stopResult = Completer();
    final done = c
        .read(recordingActionsProvider)
        .stopAndSave(
          tellerId: khangId,
          subjectId: khangId,
          consentRecorded: true,
          durationSeconds: 3,
        );
    expect(c.read(recordingSavingProvider), isTrue);
    media.inner.seedSource('/tmp/c.m4a', [1]);
    device.stopResult!.complete('/tmp/c.m4a');
    expect(await done, isA<Ok<void>>());
    expect(c.read(recordingSavingProvider), isFalse);
  });

  test('Bỏ bản ghi chưa lưu: xóa tệp tạm, không còn gì giữ', () async {
    final c = open();
    await save(c, '/tmp/a.m4a');
    await c.read(recordingActionsProvider).discardUnsaved();
    expect(device.discarded, ['/tmp/a.m4a']);
    expect(unsaved(c), isNull);
  });

  test(
    'Lưu bản ghi lỗi và xóa media cũng lỗi: báo kèm đường dẫn tệp thừa',
    () async {
      final c = open(failingRepo: true);
      media
        ..failDelete = true
        ..inner.seedSource('/tmp/a.m4a', [1, 2, 3]);
      final r = await save(c, '/tmp/a.m4a');
      final cause =
          ((r as Err).failure as Unknown).cause!
              as ({
                NepNhaFailure save,
                String orphanMedia,
                NepNhaFailure cleanup,
              });
      expect(cause.save, _boom);
      expect(cause.cleanup, _boom);
      expect(media.inner.files.keys, [cause.orphanMedia]);
    },
  );
}
