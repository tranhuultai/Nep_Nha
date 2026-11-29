import 'package:nepnha_core/nepnha_core.dart';
import 'package:test/test.dart';

/// Mỗi model: hai đối tượng cùng giá trị thì bằng nhau và cùng hashCode;
/// copyWith đổi đúng một trường, các trường khác giữ nguyên.
void expectValueSemantics<T extends Object>(T Function() make, T changed) {
  final a = make();
  final b = make();
  expect(a, equals(b));
  expect(a.hashCode, equals(b.hashCode));
  expect(changed, isNot(equals(a)));
}

void main() {
  const solar = SolarDate(2019, 12, 20);
  const lunar = LunarDate(2019, 11, 25);
  final createdAt = DateTime.utc(2026, 11, 29, 3);

  group('AC#1 kiểu ngày', () {
    test('SolarDate bằng nhau, copyWith, so sánh thứ tự, in dạng ISO', () {
      expectValueSemantics(
        () => const SolarDate(2026, 2, 17),
        const SolarDate(2026, 2, 17).copyWith(day: 18),
      );
      expect(
        const SolarDate(2026, 2, 17).copyWith(month: 3),
        const SolarDate(2026, 3, 17),
      );
      expect(
        const SolarDate(2025, 12, 31).compareTo(const SolarDate(2026, 1, 1)),
        lessThan(0),
      );
      expect(
        const SolarDate(2026, 1, 1).compareTo(const SolarDate(2026, 1, 1)),
        0,
      );
      expect(const SolarDate(2026, 2, 7).toString(), '2026-02-07');
    });

    test('LunarDate tháng nhuận khác tháng thường cùng số', () {
      const thuong = LunarDate(2020, 4, 15);
      const nhuan = LunarDate(2020, 4, 15, isLeap: true);
      expect(nhuan, isNot(equals(thuong)));
      expect(thuong.copyWith(isLeap: true), nhuan);
      expect(
        nhuan.copyWith(day: 16),
        const LunarDate(2020, 4, 16, isLeap: true),
      );
      expectValueSemantics(
        () => const LunarDate(2020, 4, 15, isLeap: true),
        nhuan.copyWith(year: 2021),
      );
    });

    test('CalendarTz, Region, ConversionOption', () {
      expect(CalendarTz.values, [CalendarTz.utc7, CalendarTz.utc8]);
      expect(CalendarTz.utc7.offsetHours, 7);
      expect(CalendarTz.utc8.offsetHours, 8);
      expect(Region.values, [Region.north, Region.south]);
      expectValueSemantics(
        () => const ConversionOption(CalendarTz.utc8, lunar),
        const ConversionOption(
          CalendarTz.utc8,
          lunar,
        ).copyWith(tz: CalendarTz.utc7),
      );
    });
  });

  group('AC#1 model gia đình', () {
    test('Household', () {
      Household make() => const Household(
        id: 'h1',
        name: 'Nhà họ Trần',
        regionDefault: Region.north,
      );
      expectValueSemantics(make, make().copyWith(regionDefault: Region.south));
      expect(make().copyWith(name: 'Nhà mới').id, 'h1');
    });

    test('Person, kể cả người chưa rõ tên', () {
      Person make() => const Person(
        id: 'p1',
        fullName: 'Trần Văn Khang',
        gender: Gender.male,
        fatherId: 'p0',
        birthOrder: 1,
        birthYear: 1940,
        isLiving: false,
      );
      expectValueSemantics(make, make().copyWith(fullName: 'Trần Văn Khanh'));
      final p = make().copyWith(hometown: 'Nam Định', isSelf: true);
      expect(p.hometown, 'Nam Định');
      expect(p.isSelf, isTrue);
      expect(p.fatherId, 'p0');
      const chuaRoTen = Person(
        id: 'p2',
        fullName: '',
        isUnknownName: true,
        gender: Gender.female,
        isLiving: false,
      );
      expect(chuaRoTen.isUnknownName, isTrue);
      expect(chuaRoTen.gender, Gender.female);
      expect(const Person(id: 'p3', fullName: 'A').gender, Gender.unknown);
      expect(const Person(id: 'p3', fullName: 'A').isLiving, isTrue);
    });

    test('Marriage', () {
      Marriage make() => const Marriage(
        id: 'm1',
        personAId: 'p1',
        personBId: 'p2',
        orderIndex: 1,
      );
      expectValueSemantics(make, make().copyWith(orderIndex: 2));
    });

    test('DeathDate với đủ 5 trạng thái', () {
      expect(DateStatus.values, [
        DateStatus.none,
        DateStatus.estimated,
        DateStatus.needsConfirmation,
        DateStatus.confirmed,
        DateStatus.variant,
      ]);
      DeathDate make() => DeathDate(
        personId: 'p1',
        solarDate: solar,
        lunarDate: lunar,
        region: Region.north,
        calendarTz: CalendarTz.utc7,
        status: DateStatus.confirmed,
        verified: true,
        confirmedBy: 'p9',
        confirmedAt: createdAt,
      );
      expectValueSemantics(make, make().copyWith(status: DateStatus.variant));
      final uocLuong = const DeathDate(
        personId: 'p0',
        estimatedYear: 1968,
        status: DateStatus.estimated,
      );
      expect(uocLuong.solarDate, isNull);
      expect(uocLuong.copyWith(estimatedYear: 1969).estimatedYear, 1969);
      expect(const DeathDate(personId: 'x').status, DateStatus.none);
    });

    test('DateSource', () {
      DateSource make() => const DateSource(
        id: 's1',
        personId: 'p1',
        kind: DateSourceKind.tombstone,
        note: 'Bia mộ',
      );
      expectValueSemantics(make, make().copyWith(kind: DateSourceKind.oral));
      expect(DateSourceKind.values, [
        DateSourceKind.tombstone,
        DateSourceKind.document,
        DateSourceKind.oral,
      ]);
    });

    test('Recording', () {
      Recording make() => Recording(
        id: 'r1',
        tellerId: 'p4',
        subjectId: 'p1',
        promptId: 'q1',
        filePath: 'media/r1.m4a',
        consentRecorded: true,
        durationSeconds: 95,
        createdAt: createdAt,
      );
      expectValueSemantics(make, make().copyWith(durationSeconds: 96));
      expect(make().copyWith(subjectId: 'p2').tellerId, 'p4');
    });

    test('FamilyRules, CustomRule', () {
      FamilyRules make() => FamilyRules(
        householdId: 'h1',
        tienThuongEnabled: true,
        day30Rule: Day30Rule.lastDayOfMonth,
        leapMonthRule: LeapMonthRule.regularMonth,
        reminderHour: 7,
        holidaysEnabled: const ['tet', 'ram-thang-gieng'],
      );
      expectValueSemantics(make, make().copyWith(reminderHour: 8));
      expect(make().copyWith(holidaysEnabled: const ['tet']).holidaysEnabled, [
        'tet',
      ]);
      expect(
        FamilyRules(
          householdId: 'h1',
          tienThuongEnabled: false,
          reminderHour: 7,
          holidaysEnabled: const [],
        ).day30Rule,
        isNull,
        reason: 'null = chưa chọn, hỏi nhà ở lần gặp đầu (BR-05)',
      );
      CustomRule makeRule() => const CustomRule(
        id: 'c1',
        householdId: 'h1',
        title: 'Giỗ đầu',
        body: 'Nhà làm cỗ chay',
      );
      expectValueSemantics(makeRule, makeRule().copyWith(body: 'Khác'));
    });
  });

  group('AC#1 model nội dung', () {
    const sourceB = Source(
      id: 'src1',
      tier: SourceTier.b,
      title: 'Sách mẫu',
      publisher: 'NXB mẫu',
      year: 2010,
    );

    test('Source bậc A–D, Citation, Revision', () {
      expect(SourceTier.values, [
        SourceTier.a,
        SourceTier.b,
        SourceTier.c,
        SourceTier.d,
      ]);
      expectValueSemantics(() => sourceB, sourceB.copyWith(tier: SourceTier.a));
      Citation makeCitation() =>
          const Citation(source: sourceB, locator: 'tr. 45');
      expectValueSemantics(
        makeCitation,
        makeCitation().copyWith(locator: 'tr. 46'),
      );
      Revision makeRevision() => const Revision(
        date: SolarDate(2026, 11, 29),
        summary: 'Tạo thẻ',
        by: 'TV1',
      );
      expectValueSemantics(
        makeRevision,
        makeRevision().copyWith(summary: 'Sửa nguồn'),
      );
    });

    test('Card giữ nguồn, câu hỏi mẫu, vùng miền, lịch sử sửa', () {
      Card make() => Card(
        id: 'tho-cung-01',
        topic: 'tho-cung-to-tien',
        title: 'Mẫu',
        answer: 'Mẫu thử',
        author: 'TV1',
        reviewedBy: 'TV2',
        citations: const [Citation(source: sourceB, locator: 'tr. 1')],
        sampleQuestions: const ['a?', 'b?', 'c?'],
        regionalNotes: 'Bắc/Nam khác nhau',
        revisions: const [
          Revision(date: SolarDate(2026, 11, 29), summary: 'Tạo'),
        ],
      );
      expectValueSemantics(make, make().copyWith(reviewedBy: 'TV1'));
      expect(
        make().copyWith(sampleQuestions: const ['x?']).citations,
        make().citations,
      );
      expect(
        () => make().sampleQuestions.add('d?'),
        throwsUnsupportedError,
        reason: 'model bất biến',
      );
    });

    test('RitualTemplate', () {
      RitualTemplate make() => RitualTemplate(
        id: 'gio-thuong',
        title: 'Văn khấn mẫu',
        occasion: 'gio',
        body: 'Mẫu thử {{danh_xung}}',
        citations: const [Citation(source: sourceB, locator: 'tr. 9')],
        author: 'TV1',
      );
      expectValueSemantics(make, make().copyWith(occasion: 'tet'));
      expect(make().reviewedBy, isNull);
    });
  });

  group('AC#1 FamilySnapshot', () {
    FamilySnapshot make() => FamilySnapshot(
      household: const Household(
        id: 'h1',
        name: 'Nhà',
        regionDefault: Region.north,
      ),
      persons: const [Person(id: 'p1', fullName: 'A')],
      marriages: const [],
      deathDates: const [],
      dateSources: const [],
      recordings: const [],
      familyRules: FamilyRules(
        householdId: 'h1',
        tienThuongEnabled: false,
        reminderHour: 7,
        holidaysEnabled: const [],
      ),
      customRules: const [],
    );

    test('bằng nhau theo giá trị, copyWith, danh sách không sửa được', () {
      expectValueSemantics(
        make,
        make().copyWith(
          persons: const [Person(id: 'p2', fullName: 'B')],
        ),
      );
      expect(
        () => make().persons.add(const Person(id: 'p3', fullName: 'C')),
        throwsUnsupportedError,
      );
      expect(make().personById('p1')?.fullName, 'A');
      expect(make().personById('khong-co'), isNull);
    });
  });
}
