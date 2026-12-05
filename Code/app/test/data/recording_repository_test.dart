// PKG-D1 checkpoint 1 · Story 1.3 AC#2 (CRUD + stream), AC#4 (xóa ghi âm xóa tệp media).
// Viết từ AC + hợp đồng PKG-D1.cp1 trước khi có mã sản phẩm (RED).
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/app/dependency_injection/media_storage_providers.dart';
import 'package:nepnha/app/dependency_injection/recording_providers.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import 'data_test_helpers.dart';

void main() {
  final sample = sampleFamily();
  final sampleRec = sample.recordings.single;

  Recording newRecording({
    String tellerId = minhId,
    String subjectId = khangId,
    String filePath = 'media/ghi-am-moi.m4a',
  }) => Recording(
    id: newPerson2Id,
    tellerId: tellerId,
    subjectId: subjectId,
    promptId: 'ky-niem-tuoi-tho',
    filePath: filePath,
    consentRecorded: true,
    durationSeconds: 95,
    createdAt: DateTime.utc(2026, 12, 1, 8),
  );

  test('AC#2 byId trả ghi âm; id không có → Ok(null)', () async {
    final repo = makeContainer().read(recordingRepositoryProvider);

    expect(okValue(await repo.byId(sampleRec.id)), equals(sampleRec));
    expect(okValue(await repo.byId(missingId)), isNull);
  });

  test('AC#2 save() ghi âm mới → watchAll phát danh sách hiện tại rồi danh sách mới', () async {
    final repo = makeContainer().read(recordingRepositoryProvider);
    final rec = Recorder(repo.watchAll());
    await flush();
    expect(rec.values, equals([sample.recordings]));

    final r = newRecording();
    expect(await repo.save(r), isA<Ok<void>>());
    await flush();

    expect(rec.values, equals([sample.recordings, [...sample.recordings, r]]));
    expect(okValue(await repo.byId(r.id)), equals(r));
  });

  test('AC#2 watchBySubject chỉ phát ghi âm về đúng người và cập nhật khi thêm', () async {
    final repo = makeContainer().read(recordingRepositoryProvider);
    final rec = Recorder(repo.watchBySubject(khangId));
    final other = Recorder(repo.watchBySubject(locId));
    await flush();
    expect(rec.values, equals([[sampleRec]]));
    expect(other.values, equals([<Recording>[]]));

    final r = newRecording();
    okValue(await repo.save(r));
    await flush();

    expect(rec.values.last, equals([sampleRec, r]));
    expect(other.values.last, isEmpty);
  });

  test('AC#2 save() id đã có → cập nhật tại chỗ', () async {
    final repo = makeContainer().read(recordingRepositoryProvider);
    final updated = sampleRec.copyWith(durationSeconds: 400);

    okValue(await repo.save(updated));

    final rec = Recorder(repo.watchAll());
    await flush();
    expect(rec.values, equals([[updated]]));
  });

  test('AC#3 save() tellerId không tồn tại → Err(Unknown), không lưu', () async {
    final container = makeContainer();
    final repo = container.read(recordingRepositoryProvider);

    expect(await repo.save(newRecording(tellerId: missingId)), isErrUnknown());
    expect(okValue(await repo.byId(newPerson2Id)), isNull);
    expect(container.read(familyRepositoryProvider).snapshot(), equals(sampleFamily()));
  });

  test('AC#3 save() subjectId không tồn tại → Err(Unknown), không lưu', () async {
    final container = makeContainer();
    final repo = container.read(recordingRepositoryProvider);

    expect(await repo.save(newRecording(subjectId: missingId)), isErrUnknown());
    expect(container.read(familyRepositoryProvider).snapshot(), equals(sampleFamily()));
  });

  test('AC#4 delete() xóa bản ghi và tệp media qua MediaStorage, watchAll phát mới', () async {
    final container = makeContainer();
    final repo = container.read(recordingRepositoryProvider);
    final media = container.read(mediaStorageProvider);
    final audio = okValue(await media.saveBytes([1, 2, 3, 4], extension: 'm4a'));
    final keep = okValue(await media.saveBytes([5, 6], extension: 'm4a'));
    final r = newRecording(filePath: audio);
    okValue(await repo.save(r));
    okValue(await repo.save(sampleRec.copyWith(filePath: keep)));
    final rec = Recorder(repo.watchAll());
    await flush();

    expect(await repo.delete(r.id), isA<Ok<void>>());
    await flush();

    expect(okValue(await repo.byId(r.id)), isNull);
    expect(await media.exists(audio), isFalse);
    expect(await media.exists(keep), isTrue);
    expect(rec.values, hasLength(2));
    expect(rec.values.last, equals([sampleRec.copyWith(filePath: keep)]));
  });

  test('AC#4 delete() khi tệp media đã mất vẫn Ok và xóa bản ghi', () async {
    final repo = makeContainer().read(recordingRepositoryProvider);

    // filePath mẫu chưa từng được lưu vào MediaStorage.
    expect(await repo.delete(sampleRec.id), isA<Ok<void>>());
    expect(okValue(await repo.byId(sampleRec.id)), isNull);
  });
}
