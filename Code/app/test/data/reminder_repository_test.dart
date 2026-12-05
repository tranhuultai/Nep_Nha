// PKG-D1 checkpoint 1 · Story 1.3 AC#2 (CRUD + stream) cho bảng reminder (model phía app
// StoredReminder theo hợp đồng PKG-D1.cp1). Viết trước khi có mã sản phẩm (RED).
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/app/dependency_injection/reminder_providers.dart';
import 'package:nepnha/data/repositories/store_reminder_repository.dart';
import 'package:nepnha/data/stores/in_memory_family_store.dart';
import 'package:nepnha/domain/entities/stored_reminder.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import 'data_test_helpers.dart';

void main() {
  // Không dùng const: hợp đồng không hứa constructor const.
  final r1 = StoredReminder(
    id: '3f1e2d4c-5b6a-4789-8abc-def012345678',
    kind: ReminderKind.gio,
    personId: khangId,
    solarDate: const SolarDate(2026, 12, 5),
    offsetDays: 0,
    scheduled: true,
  );
  final r2 = StoredReminder(
    id: '4a2f3e5d-6c7b-4890-9bcd-ef0123456789',
    kind: ReminderKind.holiday,
    personId: null,
    solarDate: const SolarDate(2027, 2, 6),
    offsetDays: -1,
    scheduled: false,
  );

  group('AC#2 StoredReminder', () {
    test('AC#2 == và hashCode theo giá trị', () {
      final same = StoredReminder(
        id: '3f1e2d4c-5b6a-4789-8abc-def012345678',
        kind: ReminderKind.gio,
        personId: khangId,
        solarDate: const SolarDate(2026, 12, 5),
        offsetDays: 0,
        scheduled: true,
      );

      expect(identical(r1, same), isFalse);
      expect(r1, equals(same));
      expect(r1.hashCode, equals(same.hashCode));
      expect(r1, isNot(equals(r2)));
      expect(r1, isNot(equals(r1.copyWith(scheduled: false))));
      expect(r1, isNot(equals(r1.copyWith(offsetDays: -1))));
      expect(r1, isNot(equals(r1.copyWith(solarDate: const SolarDate(2026, 12, 6)))));
      expect(r1, isNot(equals(r1.copyWith(kind: ReminderKind.holiday))));
    });

    test('AC#2 copyWith giữ nguyên trường không truyền', () {
      final c = r1.copyWith(scheduled: false);

      expect(c.id, r1.id);
      expect(c.kind, ReminderKind.gio);
      expect(c.personId, khangId);
      expect(c.solarDate, const SolarDate(2026, 12, 5));
      expect(c.offsetDays, 0);
      expect(c.scheduled, isFalse);
      expect(r2.personId, isNull);
    });
  });

  group('AC#2 ReminderRepository', () {
    test('AC#2 mặc định (provider) chưa có nhắc nào', () async {
      final repo = makeContainer().read(reminderRepositoryProvider);

      expect(okValue(await repo.all()), isEmpty);
    });

    test('AC#2 save() → watchAll phát danh sách hiện tại rồi danh sách mới', () async {
      final repo = makeContainer().read(reminderRepositoryProvider);
      final rec = Recorder(repo.watchAll());
      await flush();
      expect(rec.values, equals([<StoredReminder>[]]));

      expect(await repo.save(r1), isA<Ok<void>>());
      await flush();
      expect(await repo.save(r2), isA<Ok<void>>());
      await flush();

      expect(rec.values, equals([<StoredReminder>[], [r1], [r1, r2]]));
      expect(okValue(await repo.all()), equals([r1, r2]));
    });

    test('AC#2 save() id đã có → cập nhật tại chỗ, không nhân bản', () async {
      final repo = makeContainer().read(reminderRepositoryProvider);
      okValue(await repo.save(r1));
      okValue(await repo.save(r2));

      final updated = r1.copyWith(scheduled: false);
      okValue(await repo.save(updated));

      expect(okValue(await repo.all()), equals([updated, r2]));
    });

    test('AC#2 delete() xóa đúng nhắc, watchAll phát mới', () async {
      final repo = makeContainer().read(reminderRepositoryProvider);
      okValue(await repo.save(r1));
      okValue(await repo.save(r2));
      final rec = Recorder(repo.watchAll());
      await flush();

      expect(await repo.delete(r1.id), isA<Ok<void>>());
      await flush();

      expect(rec.values, equals([[r1, r2], [r2]]));
    });

    test('AC#2 replaceAll() hợp lệ → Ok, thay toàn bộ danh sách', () async {
      final repo = makeContainer().read(reminderRepositoryProvider);
      okValue(await repo.save(r1));
      final rec = Recorder(repo.watchAll());
      await flush();

      expect(await repo.replaceAll([r2]), isA<Ok<void>>());
      await flush();

      expect(okValue(await repo.all()), equals([r2]));
      expect(rec.values, equals([[r1], [r2]]));
    });

    test('AC#3 replaceAll() có id trùng → Err(Unknown), dữ liệu cũ nguyên, không phát mới', () async {
      final repo = makeContainer().read(reminderRepositoryProvider);
      okValue(await repo.save(r1));
      final rec = Recorder(repo.watchAll());
      await flush();

      final result = await repo.replaceAll([r2, r2.copyWith(offsetDays: -3)]);
      await flush();

      expect(result, isErrUnknown());
      expect(okValue(await repo.all()), equals([r1]));
      expect(rec.values, equals([[r1]]));
    });

    test('AC#2 thay đổi nhắc không làm đổi FamilySnapshot', () async {
      final container = makeContainer();
      final repo = container.read(reminderRepositoryProvider);

      okValue(await repo.save(r1));

      expect(container.read(familyRepositoryProvider).snapshot(), equals(sampleFamily()));
    });

    test('AC#2 InMemoryFamilyStore(reminders:) nạp sẵn nhắc cho InMemoryReminderRepository', () async {
      final store = InMemoryFamilyStore(initial: sampleFamily(), reminders: [r1, r2]);
      final repo = InMemoryReminderRepository(store);

      expect(okValue(await repo.all()), equals([r1, r2]));
    });
  });
}
