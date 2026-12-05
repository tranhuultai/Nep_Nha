// PKG-D1 CP1 vòng sửa 2 · Story 1.3 AC#2, AC#3 · finding Codex D1-06 (P2/Medium). Viết từ hợp đồng
// "Vòng sửa 2" (PKG-D1.cp1.contracts.md) trước khi sửa mã sản phẩm (RED).
// update/updateReminders: kiểm _disposed LẠI ngay trước commit (callback có thể gọi dispose) và
// từ chối ghi lồng trong callback → Err(Unknown), state nguyên, không phát event mới.
// Vòng sửa 3 (D1-09): chờ stream bằng StreamProbe (event/done), khẳng định "không event" bằng chuỗi
// đầy đủ tới done sau dispose; không dùng flush().
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/data/stores/in_memory_family_store.dart';
import 'package:nepnha/domain/entities/stored_reminder.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import 'data_test_helpers.dart';
import 'stream_probe.dart';

const _timeout = Timeout(Duration(seconds: 5));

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
final _reminder3 = StoredReminder(
  id: '5b3a4f6e-7d8c-4901-8cde-f01234567890',
  kind: ReminderKind.holiday,
  solarDate: const SolarDate(2027, 3, 1),
  offsetDays: 0,
  scheduled: false,
);

FamilySnapshot _withHometown(FamilySnapshot s, String hometown) => s.copyWith(
  persons: [for (final p in s.persons) p.id == khangId ? p.copyWith(hometown: hometown) : p],
);

InMemoryFamilyStore _store() => InMemoryFamilyStore(initial: sampleFamily(), reminders: [_reminder]);

void main() {
  final sample = sampleFamily();

  group('D1-06 AC#3 dispose trong callback → không commit', () {
    test('D1-06 AC#3 callback update gọi dispose() rồi trả snapshot hợp lệ → Err(Unknown), snapshot nguyên, '
        'không event dữ liệu mới', () async {
      final store = _store();
      final rec = StreamProbe(store.watchSnapshot((s) => s));

      final result = store.update((s) {
        unawaited(store.dispose());
        return _withHometown(s, 'Huế');
      });
      await rec.done;

      expect(store.snapshot, equals(sample), reason: 'không được gán snapshot sau khi đã dispose');
      expect(result, isErrUnknown());
      expect(rec.values, equals([sample]), reason: 'chuỗi đầy đủ tới done: chỉ giá trị đầu');
      expect(rec.errors, isEmpty);
    }, timeout: _timeout);

    test('D1-06 AC#2 callback updateReminders gọi dispose() rồi trả danh sách mới → Err(Unknown), reminders nguyên, '
        'không event mới', () async {
      final store = _store();
      final rec = StreamProbe(store.watchReminders());

      final result = store.updateReminders((rs) {
        unawaited(store.dispose());
        return [...rs, _reminder2];
      });
      await rec.done;

      expect(result, isErrUnknown(), reason: 'dispose đã bắt đầu trước commit');
      expect(store.reminders, equals([_reminder]));
      expect(rec.values, equals([[_reminder]]), reason: 'chuỗi đầy đủ tới done: chỉ giá trị đầu');
      expect(rec.errors, isEmpty);
    }, timeout: _timeout);

    test('D1-06 AC#3 update thường (không dispose) vẫn Ok + đúng 1 event', () async {
      final store = _store();
      addTearDown(store.dispose);
      final rec = StreamProbe(store.watchSnapshot((s) => s));

      final result = store.update((s) => _withHometown(s, 'Huế'));
      await rec.untilCount(2);
      await store.dispose();
      await rec.done;

      expect(result, isA<Ok<void>>());
      expect(store.snapshot, equals(_withHometown(sample, 'Huế')));
      expect(rec.values, equals([sample, _withHometown(sample, 'Huế')]));
    }, timeout: _timeout);
  });

  group('D1-06 AC#3 chống ghi lồng trong callback', () {
    test('D1-06 AC#3 update lồng trong callback update → lồng Err(Unknown), ngoài Ok, snapshot = kết quả ngoài, '
        '1 event', () async {
      final store = _store();
      addTearDown(store.dispose);
      final rec = StreamProbe(store.watchSnapshot((s) => s));
      Result<void>? nested;

      final outer = store.update((s) {
        nested = store.update((s2) => _withHometown(s2, 'Lồng'));
        return _withHometown(s, 'Ngoài');
      });
      await store.dispose();
      await rec.done;

      expect(nested, isErrUnknown(), reason: 'ghi lồng sẽ bị lệnh ngoài ghi đè (lost update)');
      expect(outer, isA<Ok<void>>());
      expect(store.snapshot, equals(_withHometown(sample, 'Ngoài')));
      expect(rec.values, equals([sample, _withHometown(sample, 'Ngoài')]));
    }, timeout: _timeout);

    test('D1-06 AC#2 updateReminders lồng trong callback updateReminders → lồng Err(Unknown), ngoài Ok, '
        '1 event', () async {
      final store = _store();
      addTearDown(store.dispose);
      final rec = StreamProbe(store.watchReminders());
      Result<void>? nested;

      final outer = store.updateReminders((rs) {
        nested = store.updateReminders((rs2) => [...rs2, _reminder3]);
        return [...rs, _reminder2];
      });
      await store.dispose();
      await rec.done;

      expect(nested, isErrUnknown());
      expect(outer, isA<Ok<void>>());
      expect(store.reminders, equals([_reminder, _reminder2]));
      expect(rec.values, equals([[_reminder], [_reminder, _reminder2]]));
    }, timeout: _timeout);

    test('D1-06 AC#3 updateReminders lồng trong callback update → Err(Unknown), reminders nguyên', () async {
      final store = _store();
      addTearDown(store.dispose);
      Result<void>? nested;

      final outer = store.update((s) {
        nested = store.updateReminders((rs) => [...rs, _reminder2]);
        return _withHometown(s, 'Ngoài');
      });

      expect(nested, isErrUnknown());
      expect(outer, isA<Ok<void>>());
      expect(store.reminders, equals([_reminder]));
      expect(store.snapshot, equals(_withHometown(sample, 'Ngoài')));
    }, timeout: _timeout);

    test('D1-06 AC#3 update lồng trong callback updateReminders → Err(Unknown), snapshot nguyên', () async {
      final store = _store();
      addTearDown(store.dispose);
      Result<void>? nested;

      final outer = store.updateReminders((rs) {
        nested = store.update((s) => _withHometown(s, 'Lồng'));
        return [...rs, _reminder2];
      });

      expect(nested, isErrUnknown());
      expect(outer, isA<Ok<void>>());
      expect(store.snapshot, equals(sample));
      expect(store.reminders, equals([_reminder, _reminder2]));
    }, timeout: _timeout);

    test('D1-06 AC#3 sau khi callback ném, ghi kế tiếp vẫn chạy bình thường (cờ callback được nhả)', () async {
      final store = _store();
      addTearDown(store.dispose);

      final failed = store.update((_) => throw StateError('lỗi trong callback'));
      final next = store.update((s) => _withHometown(s, 'Huế'));

      expect(failed, isErrUnknown());
      expect(next, isA<Ok<void>>());
      expect(store.snapshot, equals(_withHometown(sample, 'Huế')));
    }, timeout: _timeout);
  });
}
