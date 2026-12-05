// PKG-D1 CP1 vòng sửa 1 · Story 1.3 AC#2, AC#3 + ADR-006. Viết từ finding Codex D1-05 và hợp đồng
// "Vòng sửa 1" (PKG-D1.cp1.contracts.md) trước khi sửa mã sản phẩm (RED).
// Sau InMemoryFamilyStore.dispose(): mọi ghi → Err, dữ liệu nguyên, không phát, không gọi media delete;
// dispose nhiều lần an toàn; watch sau dispose phát giá trị hiện tại một lần rồi done.
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/data/repositories/store_family_repository.dart';
import 'package:nepnha/data/repositories/store_person_repository.dart';
import 'package:nepnha/data/repositories/store_recording_repository.dart';
import 'package:nepnha/data/repositories/store_reminder_repository.dart';
import 'package:nepnha/data/stores/in_memory_family_store.dart';
import 'package:nepnha/domain/entities/stored_reminder.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import 'data_test_helpers.dart';
import 'fake_media_storage.dart';

final _reminder = StoredReminder(
  id: '3f1e2d4c-5b6a-4789-8abc-def012345678',
  kind: ReminderKind.gio,
  personId: khangId,
  solarDate: const SolarDate(2026, 12, 5),
  offsetDays: 0,
  scheduled: true,
);
final _reminder2 = StoredReminder(
  id: '4a2f3e5d-6c7b-4890-9bcd-ef0123456789',
  kind: ReminderKind.holiday,
  solarDate: const SolarDate(2027, 2, 6),
  offsetDays: -1,
  scheduled: false,
);

final class _Fixture {
  _Fixture()
    : store = InMemoryFamilyStore(initial: sampleFamily(), reminders: [_reminder]),
      media = FakeMediaStorage() {
    family = InMemoryFamilyRepository(store);
    persons = InMemoryPersonRepository(store, media);
    recordings = InMemoryRecordingRepository(store, media);
    reminders = InMemoryReminderRepository(store);
  }

  final InMemoryFamilyStore store;
  final FakeMediaStorage media;
  late final InMemoryFamilyRepository family;
  late final InMemoryPersonRepository persons;
  late final InMemoryRecordingRepository recordings;
  late final InMemoryReminderRepository reminders;
}

/// Ghi lại giá trị, lỗi và sự kiện done của một stream.
final class _DoneRecorder<T> {
  _DoneRecorder(Stream<T> stream) {
    final sub = stream.listen(values.add, onError: errors.add, onDone: () => done = true);
    addTearDown(sub.cancel);
  }

  final List<T> values = <T>[];
  final List<Object> errors = <Object>[];
  bool done = false;
}

void main() {
  final sample = sampleFamily();
  final sampleRec = sample.recordings.single;

  group('D1-05 AC#3 ghi sau dispose → Err, dữ liệu nguyên', () {
    test('D1-05 AC#3 FamilyRepository.replaceAll hợp lệ sau dispose → Err(Unknown), snapshot cũ nguyên', () async {
      final f = _Fixture();
      final rec = Recorder(f.family.watch());
      await flush();
      await f.store.dispose();
      final candidate = sample.copyWith(
        persons: [for (final p in sample.persons) p.id == khangId ? p.copyWith(hometown: 'Huế') : p],
      );

      final result = await f.family.replaceAll(candidate);
      await flush();

      expect(result, isErrUnknown());
      expect(f.family.snapshot(), equals(sample));
      expect(await f.family.exportSnapshot(), equals(sample));
      expect(rec.values, equals([sample]));
      expect(rec.errors, isEmpty);
    });

    test('D1-05 AC#3 PersonRepository.save sau dispose → Err(Unknown), snapshot cũ nguyên', () async {
      final f = _Fixture();
      await f.store.dispose();

      final result = await f.persons.save(const Person(id: newPersonId, fullName: 'Sau dispose', fatherId: minhId));

      expect(result, isErrUnknown());
      expect(f.family.snapshot(), equals(sample));
      expect(okValue(await f.persons.byId(newPersonId)), isNull);
    });

    test('D1-05 AC#3 store.updateReminders sau dispose → Err(Unknown), reminders nguyên', () async {
      final f = _Fixture();
      await f.store.dispose();

      final result = f.store.updateReminders((rs) => [...rs, _reminder2]);

      expect(result, isErrUnknown());
      expect(f.store.reminders, equals([_reminder]));
    });

    test('D1-05 AC#3 ReminderRepository.save sau dispose → Err(Unknown), reminders nguyên', () async {
      final f = _Fixture();
      await f.store.dispose();

      final result = await f.reminders.save(_reminder2);

      expect(result, isErrUnknown());
      expect(okValue(await f.reminders.all()), equals([_reminder]));
    });

    test('D1-05 AC#3 PersonRepository.delete id có thật sau dispose → Err, snapshot nguyên, không gọi media delete',
        () async {
      final f = _Fixture();
      final photo = okValue(await f.media.saveBytes([1, 2], extension: 'jpg'));
      okValue(await f.persons.save(sample.personById(khangId)!.copyWith(photoPath: photo)));
      final before = f.family.snapshot();
      await f.store.dispose();

      final result = await f.persons.delete(khangId);

      expect(result, isA<Err<void>>());
      expect(f.family.snapshot(), equals(before));
      expect(f.media.deleteCalls, isEmpty);
      expect(await f.media.exists(photo), isTrue);
    });

    test('D1-05 AC#3 RecordingRepository.delete id có thật sau dispose → Err, snapshot nguyên, không gọi media delete',
        () async {
      final f = _Fixture();
      await f.store.dispose();

      final result = await f.recordings.delete(sampleRec.id);

      expect(result, isA<Err<void>>());
      expect(f.family.snapshot(), equals(sample));
      expect(f.media.deleteCalls, isEmpty);
    });

    test('D1-05 AC#2 đọc sau dispose vẫn trả dữ liệu cuối', () async {
      final f = _Fixture();
      await f.store.dispose();

      expect(okValue(await f.persons.all()), equals(sample.persons));
      expect(okValue(await f.reminders.all()), equals([_reminder]));
      expect(f.family.snapshot(), equals(sample));
    });
  });

  group('D1-05 AC#2 dispose và stream', () {
    test('D1-05 AC#2 dispose 2 lần không ném', () async {
      final f = _Fixture();

      await f.store.dispose();
      await expectLater(f.store.dispose(), completes);
    });

    test('D1-05 AC#2 người nghe đang mở nhận done khi dispose, không lỗi', () async {
      final f = _Fixture();
      final snap = _DoneRecorder(f.family.watch());
      final rems = _DoneRecorder(f.reminders.watchAll());
      await flush();

      await f.store.dispose();
      await flush();

      expect(snap.values, equals([sample]));
      expect(snap.errors, isEmpty);
      expect(snap.done, isTrue);
      expect(rems.values, equals([[_reminder]]));
      expect(rems.errors, isEmpty);
      expect(rems.done, isTrue);
    });

    test('D1-05 AC#2 watch() sau dispose phát giá trị hiện tại một lần rồi done, không lỗi', () async {
      final f = _Fixture();
      await f.store.dispose();

      final snap = _DoneRecorder(f.family.watch());
      final persons = _DoneRecorder(f.persons.watchAll());
      final rems = _DoneRecorder(f.reminders.watchAll());
      await flush();

      expect(snap.values, equals([sample]));
      expect(snap.errors, isEmpty);
      expect(snap.done, isTrue);
      expect(persons.values, equals([sample.persons]));
      expect(persons.done, isTrue);
      expect(rems.values, equals([[_reminder]]));
      expect(rems.errors, isEmpty);
      expect(rems.done, isTrue);
    });
  });
}
