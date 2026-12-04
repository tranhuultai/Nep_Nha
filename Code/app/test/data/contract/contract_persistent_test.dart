// Story 1.3 · CP2-C (RED) · AC#2 AC#3 AC#5 · chạy CÙNG contract suite (repository_contract.dart) trên
// PersistentFamilyStore + FamilyDao + NativeDatabase.memory().
//
// Mọi hợp đồng nằm ở repository_contract.dart (chạy cả cho InMemoryFamilyStore ở contract_in_memory_test.dart).
// File này chỉ (1) nối store persistent với fixture (`appliesSynchronously: false`: ghi persistent bất đồng bộ),
// (2) khẳng định các điểm riêng của persistent: cache luôn bằng DB, FK nhắc, mỗi fixture một DB độc lập.
//
// API: xem đầu persistent_family_store_persistence_test.dart (PersistentFamilyStore.open) và dao_test.dart
// (FamilyDao, FamilyLocalDataSource) và family_change_set_mapper_test.dart (FamilyChangeSet).
//
// RED hợp lệ: các URI mới chưa tồn tại → lỗi biên dịch uri_does_not_exist.
import 'package:drift/native.dart' show NativeDatabase;
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/data/models/family_change_set.dart';
import 'package:nepnha/data/models/family_state.dart';
import 'package:nepnha/data/repositories/store_death_date_repository.dart';
import 'package:nepnha/data/repositories/store_family_repository.dart';
import 'package:nepnha/data/repositories/store_family_rules_repository.dart';
import 'package:nepnha/data/repositories/store_person_repository.dart';
import 'package:nepnha/data/repositories/store_recording_repository.dart';
import 'package:nepnha/data/repositories/store_reminder_repository.dart';
import 'package:nepnha/data/stores/family_store.dart';
import 'package:nepnha/data/stores/persistent_family_store.dart';
import 'package:nepnha/domain/entities/stored_reminder.dart';
import 'package:nepnha/infrastructure/database/family_dao.dart';
import 'package:nepnha/infrastructure/database/family_database.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import '../data_test_helpers.dart';
import '../stream_probe.dart';
import 'repository_contract.dart';

/// DAO của từng fixture (để kiểm DB trực tiếp, không qua cache).
final _daos = Expando<FamilyDao>('dao của fixture');

Future<FamilyStoreFixture> _newFixture() async {
  final dao = FamilyDao(FamilyDatabase(NativeDatabase.memory()));
  await dao.apply(FamilyChangeSet.replaceAll(FamilyState(sampleFamily(), const [])));
  final store = okValue(await PersistentFamilyStore.open(dao));
  final fixture = FamilyStoreFixture(store);
  _daos[fixture] = dao;
  return fixture;
}

const _gioMinhId = '1a2b3c4d-0002-4000-8000-000000000002';
const _gioLanId = '1a2b3c4d-0003-4000-8000-000000000003';
const _holidayId = '1a2b3c4d-0004-4000-8000-000000000004';

StoredReminder _gio(String id, String personId, {int day = 8}) => StoredReminder(
  id: id,
  kind: ReminderKind.gio,
  personId: personId,
  solarDate: SolarDate(2027, 2, day),
  offsetDays: 0,
  scheduled: false,
);

final _holiday = StoredReminder(
  id: _holidayId,
  kind: ReminderKind.holiday,
  solarDate: SolarDate(2027, 2, 6),
  offsetDays: -1,
  scheduled: false,
);

void main() {
  runRepositoryContract(
    'PersistentFamilyStore + FamilyDao (NativeDatabase.memory())',
    _newFixture,
  );

  group('Ghép nối persistent', () {
    Future<FamilyStoreFixture> open() async {
      final f = await _newFixture();
      addTearDown(f.close);
      return f;
    }

    test('AC#2 fixture dựng 6 repository từ Store*Repository canonical trên PersistentFamilyStore', () async {
      final f = await open();

      expect(f.store, isA<PersistentFamilyStore>());
      expect(f.store, isA<FamilyStore>());
      expect(f.family, isA<StoreFamilyRepository>());
      expect(f.persons, isA<StorePersonRepository>());
      expect(f.deathDates, isA<StoreDeathDateRepository>());
      expect(f.recordings, isA<StoreRecordingRepository>());
      expect(f.rules, isA<StoreFamilyRulesRepository>());
      expect(f.reminders, isA<StoreReminderRepository>());
    });

    test('AC#5 mỗi fixture là một DB độc lập nạp sampleFamily() (25 người) và 0 nhắc', () async {
      final a = await open();
      final b = await open();

      okValue(await a.persons.delete(phongId));
      okValue(await a.reminders.save(_holiday));

      expect(a.store.snapshot.persons, hasLength(24));
      expect(b.store.snapshot, equals(sampleFamily()));
      expect(b.store.reminders, isEmpty);
      expect((await _daos[b]!.loadAll()).snapshot, equals(sampleFamily()));
    });

    test('AC#3 cache luôn bằng DB sau chuỗi thao tác (thêm, sửa, xóa người có nhắc, hôn nhân, ghi âm, replaceAll)',
        () async {
      final f = await open();
      okValue(await f.persons.save(const Person(id: newPersonId, fullName: 'Người mới')));
      okValue(await f.persons.saveMarriage(
        const Marriage(id: '1a2b3c4d-0009-4000-8000-000000000009', personAId: khangId, personBId: newPersonId, orderIndex: 2),
      ));
      okValue(await f.reminders.save(_gio(_gioMinhId, minhId)));
      okValue(await f.reminders.save(_holiday));
      okValue(await f.reminders.save(_gio(_gioLanId, lanId, day: 9)));
      okValue(await f.persons.delete(minhId));
      okValue(await f.recordings.delete(sampleFamily().recordings.single.id));
      okValue(await f.rules.saveRules(f.store.snapshot.familyRules.copyWith(reminderHour: 20)));
      okValue(await f.family.replaceAll(f.store.snapshot.copyWith(persons: f.store.snapshot.persons.reversed.toList())));

      final fromDb = await _daos[f]!.loadAll();

      expect(fromDb.snapshot, equals(f.store.snapshot));
      expect(fromDb.reminders, equals(f.store.reminders));
      expect(f.store.reminders.map((r) => r.id).toList(), equals([_holidayId, _gioLanId]));
    });

    test('AC#2 nhắc trỏ người chưa từng tồn tại bị DB từ chối (FK) → Err(Unknown), nhắc nguyên, không phát',
        () async {
      final f = await open();
      okValue(await f.reminders.save(_holiday));
      final probe = StreamProbe(f.reminders.watchAll());

      final result = await f.reminders.save(_gio(_gioMinhId, missingId));

      expect(result, isErrUnknown());
      expect(f.store.reminders, equals([_holiday]));
      await f.store.dispose();
      await probe.done;
      expect(probe.values, equals([[_holiday]]));
    });

    test('AC#2 Q2 nhắc lưu cho người đã bị xóa từ trước → Err (không im lặng lọc bỏ)', () async {
      final f = await open();
      okValue(await f.persons.delete(minhId));

      expect(await f.reminders.save(_gio(_gioMinhId, minhId)), isErrUnknown());
      expect(f.store.reminders, isEmpty);
    });

    test('AC#2 Q2 xóa người xóa luôn hàng nhắc trong DB (không chỉ trong cache)', () async {
      final f = await open();
      okValue(await f.reminders.save(_gio(_gioMinhId, minhId)));
      okValue(await f.reminders.save(_holiday));
      expect((await _daos[f]!.loadAll()).reminders, hasLength(2));

      okValue(await f.persons.delete(minhId));

      expect((await _daos[f]!.loadAll()).reminders, equals([_holiday]));
    });
  });
}
