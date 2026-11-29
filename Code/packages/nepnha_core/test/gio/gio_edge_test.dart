// QA 3.1: ca biên 1900/2100 và đồng hồ ngoài phạm vi (ADR-006: không ném exception qua ranh giới).
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/fakes.dart';
import 'package:test/test.dart';

const _person = Person(id: 'p1', fullName: 'Người mẫu', isLiving: false);

FamilyRules _rules({Day30Rule? d30, bool tien = false}) => FamilyRules(
  householdId: 'h1',
  tienThuongEnabled: tien,
  day30Rule: d30,
  reminderHour: 7,
  holidaysEnabled: const [],
);

DeathDate _death(LunarDate l) =>
    DeathDate(personId: 'p1', lunarDate: l, status: DateStatus.confirmed);

void main() {
  for (final y in [1850, 2150]) {
    test('AC#1 edge clock năm $y ngoài 1900-2100 -> rỗng, không ném', () {
      final r = gioSchedule(
        _person,
        _death(LunarDate(1960, 3, 10)),
        _rules(tien: true),
        clock: FixedClock(DateTime.utc(y, 6, 1)),
      );
      expect(r, isA<GioScheduled>());
      expect((r as GioScheduled).occurrences, isEmpty);
    });
  }

  test(
    'AC#1 edge clock 2095: cửa sổ vượt 2100, không ném, có giỗ trong phạm vi',
    () {
      final r = gioSchedule(
        _person,
        _death(LunarDate(1960, 12, 30)),
        _rules(d30: Day30Rule.firstDayOfNextMonth, tien: true),
        clock: FixedClock(DateTime.utc(2095, 6, 1)),
      );
      expect(r, isA<GioScheduled>());
      final o = (r as GioScheduled).occurrences;
      expect(o, isNotEmpty);
      expect(o.every((e) => e.solarDate.year <= 2101), isTrue);
    },
  );

  test('AC#1 edge clock 1900-02-01: bắt đầu từ năm âm 1900 không ném', () {
    final r = gioSchedule(
      _person,
      _death(LunarDate(1850, 1, 1)),
      _rules(tien: true),
      clock: FixedClock(DateTime.utc(1900, 2, 1)),
    );
    expect(r, isA<GioScheduled>());
    expect((r as GioScheduled).occurrences, isNotEmpty);
  });

  test('AC#4 edge holidays ngoài 1900-2100 không ném', () {
    final r = FamilyRules(
      householdId: 'h',
      tienThuongEnabled: false,
      reminderHour: 7,
      holidaysEnabled: const [
        'tet-nguyen-dan',
        'tat-nien',
        'ram',
        'thanh-minh',
      ],
    );
    expect(() => holidays(2100, r), returnsNormally);
    expect(() => holidays(1900, r), returnsNormally);
  });
}
