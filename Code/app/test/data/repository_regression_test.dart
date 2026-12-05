// PKG-D1 CP1 vòng sửa 1 · Story 1.3 AC#2, AC#3, AC#4. Patch test Codex đề xuất trong
// codex-qa-cp1-report.md (hồi quy, có thể xanh ngay trên mã hiện tại).
// - Xóa id vắng → Ok, dữ liệu nguyên, không phát ngoài giá trị đầu.
// - save sai tham chiếu → Err, không phát.
// - MediaStorage: seedSource → importFile thành công; extension không hợp lệ → Err, số tệp giữ nguyên.
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/data/repositories/store_death_date_repository.dart';
import 'package:nepnha/data/repositories/store_family_repository.dart';
import 'package:nepnha/data/repositories/store_family_rules_repository.dart';
import 'package:nepnha/data/repositories/store_person_repository.dart';
import 'package:nepnha/data/repositories/store_recording_repository.dart';
import 'package:nepnha/data/repositories/store_reminder_repository.dart';
import 'package:nepnha/data/stores/in_memory_family_store.dart';
import 'package:nepnha/domain/entities/stored_reminder.dart';
import 'package:nepnha/domain/services/media_path_rules.dart';
import 'package:nepnha/infrastructure/storage/in_memory_media_storage.dart';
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

final class _Fixture {
  _Fixture()
    : store = InMemoryFamilyStore(initial: sampleFamily(), reminders: [_reminder]),
      media = FakeMediaStorage() {
    family = InMemoryFamilyRepository(store);
    persons = InMemoryPersonRepository(store, media);
    deathDates = InMemoryDeathDateRepository(store);
    recordings = InMemoryRecordingRepository(store, media);
    rules = InMemoryFamilyRulesRepository(store);
    reminders = InMemoryReminderRepository(store);
  }

  final InMemoryFamilyStore store;
  final FakeMediaStorage media;
  late final InMemoryFamilyRepository family;
  late final InMemoryPersonRepository persons;
  late final InMemoryDeathDateRepository deathDates;
  late final InMemoryRecordingRepository recordings;
  late final InMemoryFamilyRulesRepository rules;
  late final InMemoryReminderRepository reminders;
}

void main() {
  final sample = sampleFamily();

  group('Hồi quy AC#2 xóa id vắng → Ok, dữ liệu nguyên, không phát', () {
    final deletes = <String, Future<Result<void>> Function(_Fixture f)>{
      'deleteMarriage': (f) => f.persons.deleteMarriage(missingId),
      'DeathDate.delete': (f) => f.deathDates.delete(missingId),
      'deleteSource': (f) => f.deathDates.deleteSource(missingId),
      'Recording.delete': (f) => f.recordings.delete(missingId),
      'deleteCustomRule': (f) => f.rules.deleteCustomRule(missingId),
    };

    deletes.forEach((name, action) {
      test('AC#2 $name(id vắng) → Ok, snapshot nguyên, chỉ có giá trị ban đầu', () async {
        final f = _Fixture();
        final rec = Recorder(f.family.watch());
        await flush();

        expect(await action(f), isA<Ok<void>>());
        await flush();

        expect(f.family.snapshot(), equals(sample));
        expect(rec.values, equals([sample]));
        expect(rec.errors, isEmpty);
        expect(f.media.deleteCalls, isEmpty);
      });
    });

    test('AC#2 Reminder.delete(id vắng) → Ok, reminders nguyên, chỉ có giá trị ban đầu', () async {
      final f = _Fixture();
      final rec = Recorder(f.reminders.watchAll());
      await flush();

      expect(await f.reminders.delete(missingId), isA<Ok<void>>());
      await flush();

      expect(okValue(await f.reminders.all()), equals([_reminder]));
      expect(rec.values, equals([[_reminder]]));
      expect(rec.errors, isEmpty);
    });
  });

  group('Hồi quy AC#3 save sai tham chiếu → Err, không phát', () {
    final saves = <String, Future<Result<void>> Function(_Fixture f)>{
      'Person.save fatherId vắng': (f) =>
          f.persons.save(const Person(id: newPersonId, fullName: 'Không cha', fatherId: missingId)),
      'saveMarriage personBId vắng': (f) => f.persons.saveMarriage(
        const Marriage(id: newPerson2Id, personAId: minhId, personBId: missingId, orderIndex: 2),
      ),
      'DeathDate.save personId vắng': (f) => f.deathDates.save(sample.deathDates.first.copyWith(personId: missingId)),
      'saveSource personId vắng': (f) =>
          f.deathDates.saveSource(sample.dateSources.first.copyWith(id: newPerson2Id, personId: missingId)),
      'Recording.save tellerId vắng': (f) =>
          f.recordings.save(sample.recordings.single.copyWith(id: newPerson2Id, tellerId: missingId)),
      'saveCustomRule householdId lạ': (f) =>
          f.rules.saveCustomRule(sample.customRules.first.copyWith(id: newPerson2Id, householdId: missingId)),
    };

    saves.forEach((name, action) {
      test('AC#3 $name → Err(Unknown), snapshot nguyên, chỉ có giá trị ban đầu', () async {
        final f = _Fixture();
        final rec = Recorder(f.family.watch());
        await flush();

        expect(await action(f), isErrUnknown());
        await flush();

        expect(f.family.snapshot(), equals(sample));
        expect(rec.values, equals([sample]));
        expect(rec.errors, isEmpty);
      });
    });
  });

  group('Hồi quy AC#4 MediaStorage', () {
    test('AC#4 seedSource → importFile thành công, trả media/... hợp lệ, nội dung đúng', () async {
      final media = InMemoryMediaStorage();
      media.seedSource('/sdcard/DCIM/anh ông.jpg', [10, 20, 30]);
      final countBefore = media.files.length;

      final path = okValue(await media.importFile('/sdcard/DCIM/anh ông.jpg'));

      expect(isValidMediaPath(path), isTrue);
      expect(path, endsWith('.jpg'));
      expect(await media.exists(path), isTrue);
      expect(media.files.length, countBefore + 1);
      expect(media.files[path], equals([10, 20, 30]));
    });

    for (final bad in ['', 'j.pg', '../x', r'a\b', 'quadaimotchut']) {
      test('AC#4 saveBytes extension "$bad" → Err(Unknown), số tệp giữ nguyên', () async {
        final media = InMemoryMediaStorage();
        okValue(await media.saveBytes([1], extension: 'jpg'));
        final countBefore = media.files.length;

        expect(await media.saveBytes([1, 2], extension: bad), isErrUnknown());
        expect(media.files.length, countBefore);
      });
    }
  });
}
