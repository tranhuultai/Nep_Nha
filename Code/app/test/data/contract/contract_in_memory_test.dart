// Story 1.3 · M2 Data Extraction (RED) · chạy contract suite trên InMemoryFamilyStore.
//
// Mọi hợp đồng nằm ở repository_contract.dart (dùng chung); CP2 thêm contract_persistent_test.dart
// chạy CÙNG suite trên PersistentFamilyStore. File này chỉ (1) nối store in-memory với fixture,
// (2) khẳng định các điểm ghép riêng của in-memory: fixture thật sự dựng từ Store*Repository
// canonical trên InMemoryFamilyStore, mỗi lần gọi một store độc lập.
//
// RED hợp lệ ở baseline f830187: các URI canonical chưa tồn tại → lỗi biên dịch.
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/data/repositories/store_death_date_repository.dart';
import 'package:nepnha/data/repositories/store_family_repository.dart';
import 'package:nepnha/data/repositories/store_family_rules_repository.dart';
import 'package:nepnha/data/repositories/store_person_repository.dart';
import 'package:nepnha/data/repositories/store_recording_repository.dart';
import 'package:nepnha/data/repositories/store_reminder_repository.dart';
import 'package:nepnha/data/stores/family_store.dart';
import 'package:nepnha/data/stores/in_memory_family_store.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import 'repository_contract.dart';

Future<FamilyStoreFixture> _newFixture() async =>
    FamilyStoreFixture(InMemoryFamilyStore(initial: sampleFamily()));

void main() {
  runRepositoryContract(
    'InMemoryFamilyStore + Store*Repository',
    _newFixture,
    appliesSynchronously: true,
  );

  group('Ghép nối in-memory', () {
    test('M2 fixture dựng 6 repository từ Store*Repository canonical trên InMemoryFamilyStore', () async {
      final f = await _newFixture();
      addTearDown(f.close);

      expect(f.store, isA<InMemoryFamilyStore>());
      expect(f.store, isA<FamilyStore>());
      expect(f.family, isA<StoreFamilyRepository>());
      expect(f.persons, isA<StorePersonRepository>());
      expect(f.deathDates, isA<StoreDeathDateRepository>());
      expect(f.recordings, isA<StoreRecordingRepository>());
      expect(f.rules, isA<StoreFamilyRulesRepository>());
      expect(f.reminders, isA<StoreReminderRepository>());
    });

    test('M2 mỗi lần tạo fixture là một store độc lập, nạp sampleFamily() và 0 nhắc', () async {
      final a = await _newFixture();
      final b = await _newFixture();
      addTearDown(a.close);
      addTearDown(b.close);

      expect(identical(a.store, b.store), isFalse);
      expect(a.store.snapshot, equals(sampleFamily()));
      expect(a.store.reminders, isEmpty);
      expect(b.store.pendingMediaDeletions, isEmpty);
    });

    test('M2 sáu repository của một fixture dùng CHUNG một store (ghi qua repo này, đọc thấy ở repo khác)',
        () async {
      final f = await _newFixture();
      addTearDown(f.close);
      final renamed = sampleFamily().household.copyWith(name: 'Nhà đổi tên');

      await f.rules.saveHousehold(renamed);

      expect(f.family.snapshot().household, renamed);
      expect(f.store.snapshot.household, renamed);
    });
  });
}
