// PKG-D1 checkpoint 1 · Story 1.3 AC#2 (CRUD + stream phát giá trị mới) cho household,
// family_rules, custom_rule. Viết từ AC + hợp đồng PKG-D1.cp1 trước khi có mã sản phẩm (RED).
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/app/dependency_injection/family_rules_providers.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import 'data_test_helpers.dart';

void main() {
  final sample = sampleFamily();

  group('AC#2 household', () {
    test('AC#2 household() trả household của snapshot', () async {
      final repo = makeContainer().read(familyRulesRepositoryProvider);

      expect(okValue(await repo.household()), equals(sample.household));
    });

    test('AC#2 saveHousehold → Ok, watchHousehold phát giá trị hiện tại rồi giá trị mới', () async {
      final repo = makeContainer().read(familyRulesRepositoryProvider);
      final rec = Recorder(repo.watchHousehold());
      await flush();
      expect(rec.values, equals([sample.household]));

      final updated = sample.household.copyWith(name: 'Nhà họ Trần (chi trưởng)', regionDefault: Region.south);
      expect(await repo.saveHousehold(updated), isA<Ok<void>>());
      await flush();

      expect(rec.values, equals([sample.household, updated]));
      expect(okValue(await repo.household()), equals(updated));
    });
  });

  group('AC#2 nếp nhà', () {
    test('AC#2 rules() trả FamilyRules của snapshot', () async {
      final repo = makeContainer().read(familyRulesRepositoryProvider);

      expect(okValue(await repo.rules()), equals(sample.familyRules));
    });

    test('AC#2 saveRules → Ok, watchRules phát giá trị hiện tại rồi giá trị mới', () async {
      final container = makeContainer();
      final repo = container.read(familyRulesRepositoryProvider);
      final rec = Recorder(repo.watchRules());
      await flush();
      expect(rec.values, equals([sample.familyRules]));

      final updated = sample.familyRules.copyWith(
        tienThuongEnabled: false,
        day30Rule: Day30Rule.lastDayOfMonth,
        reminderHour: 6,
        holidaysEnabled: const ['tet-nguyen-dan'],
      );
      expect(await repo.saveRules(updated), isA<Ok<void>>());
      await flush();

      expect(rec.values, equals([sample.familyRules, updated]));
      expect(container.read(familyRepositoryProvider).snapshot().familyRules, equals(updated));
    });

    test('AC#3 saveRules với householdId khác household → Err(Unknown), dữ liệu cũ nguyên', () async {
      final container = makeContainer();
      final repo = container.read(familyRulesRepositoryProvider);

      final result = await repo.saveRules(sample.familyRules.copyWith(householdId: missingId));

      expect(result, isErrUnknown());
      expect(okValue(await repo.rules()), equals(sample.familyRules));
      expect(container.read(familyRepositoryProvider).snapshot(), equals(sampleFamily()));
    });
  });

  group('AC#2 quy ước riêng', () {
    test('AC#2 saveCustomRule thêm mới → watchCustomRules phát danh sách hiện tại rồi danh sách mới', () async {
      final repo = makeContainer().read(familyRulesRepositoryProvider);
      final rec = Recorder(repo.watchCustomRules());
      await flush();
      expect(rec.values, equals([sample.customRules]));

      final c = CustomRule(
        id: newPerson2Id,
        householdId: sample.household.id,
        title: 'Thanh minh (mẫu thử)',
        body: 'Cả nhà đi tảo mộ sáng chủ nhật.',
      );
      expect(await repo.saveCustomRule(c), isA<Ok<void>>());
      await flush();

      expect(rec.values, equals([sample.customRules, [...sample.customRules, c]]));
    });

    test('AC#2 saveCustomRule id đã có → cập nhật tại chỗ', () async {
      final container = makeContainer();
      final repo = container.read(familyRulesRepositoryProvider);
      final updated = sample.customRules.single.copyWith(body: 'Về trước 9 giờ.');

      okValue(await repo.saveCustomRule(updated));

      expect(container.read(familyRepositoryProvider).snapshot().customRules, equals([updated]));
    });

    test('AC#3 saveCustomRule với householdId khác household → Err(Unknown), không lưu', () async {
      final container = makeContainer();
      final repo = container.read(familyRulesRepositoryProvider);

      final result = await repo.saveCustomRule(
        const CustomRule(id: newPerson2Id, householdId: missingId, title: 'Sai nhà', body: '...'),
      );

      expect(result, isErrUnknown());
      expect(container.read(familyRepositoryProvider).snapshot().customRules, equals(sample.customRules));
    });

    test('AC#2 deleteCustomRule → watchCustomRules phát danh sách rỗng', () async {
      final repo = makeContainer().read(familyRulesRepositoryProvider);
      final rec = Recorder(repo.watchCustomRules());
      await flush();

      expect(await repo.deleteCustomRule(sample.customRules.single.id), isA<Ok<void>>());
      await flush();

      expect(rec.values, equals([sample.customRules, <CustomRule>[]]));
    });
  });
}
