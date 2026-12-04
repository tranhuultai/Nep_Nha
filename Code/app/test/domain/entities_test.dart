// Story 1.3 · M1 Domain Extraction (RED) · entity dời về domain/entities/.
//
// Đích canonical:
//   lib/domain/entities/stored_reminder.dart        → ReminderKind, StoredReminder
//   lib/domain/entities/media_cleanup_incomplete.dart → MediaCleanupIncomplete
//
// Mọi khẳng định mô tả HÀNH VI HIỆN HÀNH của CP1 (source baseline 0138369,
// data/reminder_repository.dart và data/media_storage.dart). M1 chỉ dời nguyên
// văn: không thêm trường, không đổi ==/hashCode/toString/copyWith.
//
// RED hợp lệ ở baseline: biên dịch lỗi vì hai URI canonical chưa tồn tại.
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/domain/entities/media_cleanup_incomplete.dart';
import 'package:nepnha/domain/entities/stored_reminder.dart';
import 'package:nepnha_core/nepnha_core.dart';

const _id = '3f1e2d4c-5b6a-4789-8abc-def012345678';
const _person = 'f3e0104d-58ce-4b14-8cc2-d0260461d927';

// Không dùng const: CP1 không hứa constructor const cho StoredReminder.
StoredReminder _gio() => StoredReminder(
  id: _id,
  kind: ReminderKind.gio,
  personId: _person,
  solarDate: const SolarDate(2026, 12, 5),
  offsetDays: 0,
  scheduled: true,
);

void main() {
  group('M1 ReminderKind', () {
    test('M1 values đúng giá trị và thứ tự: gio, holiday', () {
      expect(ReminderKind.values, [ReminderKind.gio, ReminderKind.holiday]);
    });

    test('M1 tên và chỉ số enum ổn định (được lưu/so sánh theo tên)', () {
      expect(ReminderKind.gio.name, 'gio');
      expect(ReminderKind.holiday.name, 'holiday');
      expect(ReminderKind.gio.index, 0);
      expect(ReminderKind.holiday.index, 1);
      expect(ReminderKind.gio.toString(), 'ReminderKind.gio');
    });
  });

  group('M1 StoredReminder · constructor và trường', () {
    test('M1 giữ nguyên mọi trường đã truyền', () {
      final r = _gio();

      expect(r.id, _id);
      expect(r.kind, ReminderKind.gio);
      expect(r.personId, _person);
      expect(r.solarDate, const SolarDate(2026, 12, 5));
      expect(r.offsetDays, 0);
      expect(r.scheduled, isTrue);
    });

    test('M1 personId không truyền → null (nhắc ngày lễ)', () {
      final r = StoredReminder(
        id: _id,
        kind: ReminderKind.holiday,
        solarDate: const SolarDate(2027, 2, 6),
        offsetDays: -1,
        scheduled: false,
      );

      expect(r.personId, isNull);
      expect(r.offsetDays, -1);
      expect(r.scheduled, isFalse);
    });
  });

  group('M1 StoredReminder · copyWith', () {
    test('M1 không truyền gì → bản sao bằng giá trị, khác đối tượng', () {
      final r = _gio();
      final c = r.copyWith();

      expect(identical(c, r), isFalse);
      expect(c, equals(r));
    });

    test('M1 thay đúng từng trường, giữ nguyên các trường còn lại', () {
      final r = _gio();

      expect(r.copyWith(id: 'x').id, 'x');
      expect(r.copyWith(kind: ReminderKind.holiday).kind, ReminderKind.holiday);
      expect(r.copyWith(personId: 'p2').personId, 'p2');
      expect(
        r.copyWith(solarDate: const SolarDate(2030, 1, 2)).solarDate,
        const SolarDate(2030, 1, 2),
      );
      expect(r.copyWith(offsetDays: -3).offsetDays, -3);
      expect(r.copyWith(scheduled: false).scheduled, isFalse);

      final c = r.copyWith(scheduled: false);
      expect(c.id, r.id);
      expect(c.kind, r.kind);
      expect(c.personId, r.personId);
      expect(c.solarDate, r.solarDate);
      expect(c.offsetDays, r.offsetDays);
    });

    test('M1 copyWith(personId: null) KHÔNG xóa được personId '
        '(hành vi hiện hành, ghi trong doc của source)', () {
      final c = _gio().copyWith(personId: null);

      expect(c.personId, _person);
    });
  });

  group('M1 StoredReminder · == và hashCode', () {
    test('M1 bằng nhau theo giá trị, hashCode bằng nhau', () {
      final a = _gio();
      final b = _gio();

      expect(identical(a, b), isFalse);
      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);
    });

    test('M1 đối tượng bằng chính nó', () {
      final a = _gio();

      expect(a == a, isTrue);
    });

    test('M1 khác ở BẤT KỲ trường nào → không bằng', () {
      final a = _gio();

      expect(a, isNot(equals(a.copyWith(id: 'khac'))));
      expect(a, isNot(equals(a.copyWith(kind: ReminderKind.holiday))));
      expect(a, isNot(equals(a.copyWith(personId: 'khac'))));
      expect(
        a,
        isNot(equals(a.copyWith(solarDate: const SolarDate(2026, 12, 6)))),
      );
      expect(a, isNot(equals(a.copyWith(offsetDays: 1))));
      expect(a, isNot(equals(a.copyWith(scheduled: false))));
    });

    test('M1 personId null so với có personId → không bằng, và hai bản null '
        'bằng nhau', () {
      StoredReminder holidayReminder() => StoredReminder(
        id: _id,
        kind: ReminderKind.holiday,
        solarDate: const SolarDate(2027, 2, 6),
        offsetDays: 0,
        scheduled: false,
      );

      expect(holidayReminder(), equals(holidayReminder()));
      expect(holidayReminder().hashCode, holidayReminder().hashCode);
      expect(
        holidayReminder(),
        isNot(equals(holidayReminder().copyWith(personId: _person))),
      );
    });

    test('M1 không bằng đối tượng khác kiểu', () {
      // ignore: unrelated_type_equality_checks
      expect(_gio() == _id, isFalse);
      expect(_gio(), isNot(equals(null)));
    });

    test('M1 dùng được làm khóa Set/Map theo giá trị', () {
      final set = <StoredReminder>{_gio(), _gio(), _gio().copyWith(offsetDays: 1)};

      expect(set, hasLength(2));
      expect(set.contains(_gio()), isTrue);
    });
  });

  group('M1 StoredReminder · toString', () {
    test('M1 đúng định dạng hiện hành', () {
      expect(
        _gio().toString(),
        'StoredReminder($_id, ReminderKind.gio, $_person, 2026-12-05, 0, true)',
      );
    });

    test('M1 personId null in là "null"', () {
      final r = StoredReminder(
        id: _id,
        kind: ReminderKind.holiday,
        solarDate: const SolarDate(2027, 2, 6),
        offsetDays: -1,
        scheduled: false,
      );

      expect(
        r.toString(),
        'StoredReminder($_id, ReminderKind.holiday, null, 2027-02-06, -1, false)',
      );
    });
  });

  group('M1 MediaCleanupIncomplete · constructor và failedPaths', () {
    test('M1 constructor là const (dùng được trong biểu thức hằng)', () {
      const a = MediaCleanupIncomplete(['media/a.jpg']);

      expect(a.failedPaths, ['media/a.jpg']);
    });

    test('M1 failedPaths giữ nguyên thứ tự đã truyền, kể cả rỗng', () {
      expect(
        const MediaCleanupIncomplete(['media/b.m4a', 'media/a.jpg']).failedPaths,
        ['media/b.m4a', 'media/a.jpg'],
      );
      expect(const MediaCleanupIncomplete([]).failedPaths, isEmpty);
    });

    test('M1 bất biến theo cách hiện hành: danh sách hằng không sửa được', () {
      const c = MediaCleanupIncomplete(['media/a.jpg']);

      expect(() => c.failedPaths.add('media/b.jpg'), throwsUnsupportedError);
      expect(c.failedPaths, ['media/a.jpg']);
    });

    test('M1 lưu THAM CHIẾU danh sách truyền vào, không sao chép phòng thủ '
        '(hành vi hiện hành, không phải chính sách mới; kho CP1 luôn truyền '
        'List.unmodifiable)', () {
      final source = <String>['media/a.jpg'];

      final c = MediaCleanupIncomplete(source);

      expect(identical(c.failedPaths, source), isTrue);
    });
  });

  group('M1 MediaCleanupIncomplete · == và hashCode', () {
    test('M1 bằng nhau theo danh sách (cùng độ dài, cùng phần tử, cùng thứ tự)',
        () {
      const a = MediaCleanupIncomplete(['media/a.jpg', 'media/b.m4a']);
      final b = MediaCleanupIncomplete(['media/a.jpg', 'media/b.m4a']);

      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);
      expect(a == a, isTrue);
    });

    test('M1 hai danh sách rỗng bằng nhau', () {
      expect(
        const MediaCleanupIncomplete([]),
        equals(MediaCleanupIncomplete(<String>[])),
      );
    });

    test('M1 khác thứ tự → không bằng (so từng vị trí)', () {
      expect(
        const MediaCleanupIncomplete(['media/a.jpg', 'media/b.m4a']),
        isNot(equals(const MediaCleanupIncomplete(['media/b.m4a', 'media/a.jpg']))),
      );
    });

    test('M1 khác độ dài hoặc khác phần tử → không bằng', () {
      const base = MediaCleanupIncomplete(['media/a.jpg', 'media/b.m4a']);

      expect(base, isNot(equals(const MediaCleanupIncomplete(['media/a.jpg']))));
      expect(
        base,
        isNot(
          equals(const MediaCleanupIncomplete(['media/a.jpg', 'media/c.m4a'])),
        ),
      );
      expect(base, isNot(equals(const MediaCleanupIncomplete([]))));
    });

    test('M1 không bằng đối tượng khác kiểu (kể cả List cùng nội dung)', () {
      const c = MediaCleanupIncomplete(['media/a.jpg']);

      // ignore: unrelated_type_equality_checks
      expect(c == const ['media/a.jpg'], isFalse);
      expect(c, isNot(equals(null)));
    });
  });

  group('M1 MediaCleanupIncomplete · toString', () {
    test('M1 đúng định dạng hiện hành, nối đường dẫn bằng ", "', () {
      expect(
        const MediaCleanupIncomplete(['media/a.jpg', 'media/b.m4a']).toString(),
        'MediaCleanupIncomplete(chưa xóa được: media/a.jpg, media/b.m4a)',
      );
    });

    test('M1 danh sách rỗng', () {
      expect(
        const MediaCleanupIncomplete([]).toString(),
        'MediaCleanupIncomplete(chưa xóa được: )',
      );
    });
  });

  group('M1 MediaCleanupIncomplete · làm nguyên nhân của Err(Unknown)', () {
    test('M1 Err(Unknown(MediaCleanupIncomplete)) so sánh theo giá trị '
        '(contract CP1 mà ViewModel dựa vào)', () {
      final a = Err<void>(
        Unknown(const MediaCleanupIncomplete(['media/a.jpg'])),
      );
      final b = Err<void>(
        Unknown(MediaCleanupIncomplete(List.unmodifiable(['media/a.jpg']))),
      );

      expect(a, equals(b));
      expect((a.failure as Unknown).cause, isA<MediaCleanupIncomplete>());
    });
  });
}
