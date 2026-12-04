// Story 8.4 · mô hình Sổ gia phả (buildBook). Viết từ AC + plan 8.4 §Interfaces trước khi có mã (RED).
// AC1 đủ phần và nội dung từng phần; AC2 TC20 người còn sống chỉ có họ tên và quan hệ.
// Story Testing yêu cầu "trích văn bản từ PDF": pdf 3.13.1 mã hóa chữ theo glyph trong stream nén,
// nên văn bản được kiểm trên mô hình sổ (PdfBook) mà renderBookPdf in ra (plan 8.4 Task 4).
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/features/export/pdf/book_builder.dart';
import 'package:nepnha/features/family_rules/controller/family_rules_controller.dart';
import 'package:nepnha/services/pdf_export_service.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import '../../family_rules/family_rules_harness.dart';
import 'export_pdf_harness.dart';

const _sections = [
  'Cây theo đời',
  'Hồ sơ từng người',
  'Lịch giỗ và lễ tết năm tới',
  'Nếp nhà',
  'Danh mục lời kể',
  'Nguồn của các ngày mất',
];
const _tree = 'Cây theo đời';
const _profiles = 'Hồ sơ từng người';
const _calendar = 'Lịch giỗ và lễ tết năm tới';
const _rules = 'Nếp nhà';
const _stories = 'Danh mục lời kể';
const _sources = 'Nguồn của các ngày mất';

const _relationPrefixes = ['Cha: ', 'Mẹ: ', 'Vợ/chồng: '];

final _dateLine = RegExp(r'^(\d{2})/(\d{2})/(\d{4}) · ');

SolarDate? _dateOf(String line) {
  final m = _dateLine.firstMatch(line);
  if (m == null) return null;
  return SolarDate(
    int.parse(m.group(3)!),
    int.parse(m.group(2)!),
    int.parse(m.group(1)!),
  );
}

Future<PdfBook> _sampleBook([FamilySnapshot? snapshot]) async {
  final s = snapshot ?? sampleFamily();
  return buildBook(s, await scheduleFor(s), today: exportToday);
}

void _expectOnlyRelations(PdfBook book, String name) {
  final lines = entryLines(book, _profiles, name);
  for (final l in lines) {
    expect(
      _relationPrefixes.any(l.startsWith),
      isTrue,
      reason: 'người còn sống "$name" chỉ được có dòng quan hệ, gặp: "$l"',
    );
  }
}

void main() {
  final khang = sampleName(khangId);
  final hoa = sampleName(hoaId);
  final loc = sampleName(locId);
  final mai = sampleName(maiId);
  final an = sampleName(anId);

  group('AC1 đủ các phần của sổ', () {
    test('AC1 đủ 6 phần đúng thứ tự, tiêu đề và bìa', () async {
      final book = await _sampleBook();

      expect(book.sections.map((s) => s.title).toList(), _sections);
      expect(book.title, 'Sổ gia phả – nếp nhà');
      expect(book.cover, [
        'Nhà họ Trần (mẫu thử)',
        'Lập ngày 06/01/2027',
        'Bản chia sẻ cho họ hàng: người còn sống chỉ ghi họ tên và quan hệ.',
      ]);
    });

    test('AC1 cây theo đời: Đời 1..Đời 4 tính trên đồ thị gốc', () async {
      final book = await _sampleBook();
      final tree = sectionOf(book, _tree);

      expect(tree.entries.map((e) => e.heading).toList(), [
        'Đời 1',
        'Đời 2',
        'Đời 3',
        'Đời 4',
      ], reason: 'đời tính trên bản đã lọc sẽ mất isSelf → "Chưa rõ đời"');
      expect(entryLines(book, _tree, 'Đời 1'), [loc, 'Chưa rõ tên']);
      expect(entryLines(book, _tree, 'Đời 2'), [
        khang,
        hoa,
        mai,
        sampleName(phucId),
        sampleName(senId),
        sampleName(dinhId),
      ]);
      expect(entryLines(book, _tree, 'Đời 4'), contains(an));
      expect(
        sectionLines(book, _tree),
        hasLength(sampleFamily().persons.length),
        reason: 'mỗi người đúng một lần trong cây',
      );
    });

    test(
      'AC1 cây theo đời: người không nối với bản thân ở "Chưa rõ đời" cuối',
      () async {
        final base = sampleFamily();
        const strayId = '5e1f0c3a-9b7d-4e2f-8a6b-1c2d3e4f5a6b';
        final s = base.copyWith(
          persons: [
            ...base.persons,
            const Person(
              id: strayId,
              fullName: 'Ngô Văn Lạc (mẫu thử)',
              gender: Gender.male,
              isLiving: false,
            ),
          ],
        );
        final book = buildBook(s, emptySchedule, today: exportToday);
        final tree = sectionOf(book, _tree);

        expect(tree.entries.last.heading, 'Chưa rõ đời');
        expect(tree.entries.last.lines, ['Ngô Văn Lạc (mẫu thử)']);
      },
    );

    test('AC1 hồ sơ: người đã mất đủ trường theo thứ tự, người còn sống chỉ quan hệ', () async {
      final book = await _sampleBook();

      expect(entryLines(book, _profiles, khang), [
        'Giới tính: Nam',
        'Năm sinh: 1935',
        'Cha: $loc',
        'Mẹ: Chưa rõ tên',
        'Vợ/chồng: $hoa',
        'Ngày mất: 25/10/2019 âm lịch',
      ]);
      expect(entryLines(book, _profiles, loc), [
        'Giới tính: Nam',
        'Năm sinh: 1898',
        'Quê quán: Nam Định',
        'Vợ/chồng: Chưa rõ tên',
        'Ngày mất: khoảng năm 1968',
      ]);
      expect(entryLines(book, _profiles, sampleName(phucId)), [
        'Giới tính: Nam',
        'Năm sinh: 1942',
        'Cha: $loc',
        'Mẹ: Chưa rõ tên',
        'Vợ/chồng: ${sampleName(senId)}',
        'Ngày mất: 10/03/1972 dương lịch',
        'Nơi an táng: Sài Gòn',
      ]);
      expect(entryLines(book, _profiles, mai), contains('Giới tính: Nữ'));
      expect(
        entryLines(book, _profiles, mai),
        contains('Ngày mất: 15/4 nhuận/2020 âm lịch'),
      );
      expect(entryLines(book, _profiles, hoa), ['Vợ/chồng: $khang']);
      expect(entryLines(book, _profiles, sampleName(minhId)), [
        'Cha: $khang',
        'Mẹ: $hoa',
        'Vợ/chồng: ${sampleName(lanId)}',
      ]);
    });

    test('AC1 hồ sơ: nhiều hôn nhân theo orderIndex, giới tính chưa rõ bỏ, có tiểu sử', () async {
      final base = sampleFamily();
      const secondId = '3b9d2f6e-1a4c-4d8b-9e7f-0a1b2c3d4e5f';
      final s = base.copyWith(
        persons: [
          ...base.persons,
          const Person(
            id: secondId,
            fullName: 'Lê Thị Thử',
            isLiving: false,
            biography: 'Hiền lành (mẫu thử)',
          ),
        ],
        // Hôn nhân thứ hai đứng trước trong danh sách: thứ tự in phải theo orderIndex.
        marriages: [
          const Marriage(
            id: '6c7d8e9f-0a1b-4c2d-8e3f-4a5b6c7d8e9f',
            personAId: khangId,
            personBId: secondId,
            orderIndex: 2,
          ),
          ...base.marriages,
        ],
        deathDates: [
          ...base.deathDates,
          const DeathDate(
            personId: secondId,
            estimatedYear: 1990,
            status: DateStatus.estimated,
          ),
        ],
      );
      final book = buildBook(s, emptySchedule, today: exportToday);

      final khangLines = entryLines(book, _profiles, khang);
      expect(khangLines.where((l) => l.startsWith('Vợ/chồng: ')).toList(), [
        'Vợ/chồng: $hoa',
        'Vợ/chồng: Lê Thị Thử',
      ]);
      expect(entryLines(book, _profiles, 'Lê Thị Thử'), [
        'Vợ/chồng: $khang',
        'Ngày mất: khoảng năm 1990',
        'Tiểu sử: Hiền lành (mẫu thử)',
      ]);
    });

    test('AC1 lịch năm tới: giỗ, tiên thường, lễ tết trong cửa sổ một năm, tăng dần', () async {
      final book = await _sampleBook();
      final lines = entryLines(book, _calendar, '');

      expect(
        lines.any((l) => l.endsWith('· Giỗ $khang (25/10 âm lịch)')),
        isTrue,
        reason: 'thiếu giỗ ông Khang; các dòng: $lines',
      );
      expect(lines.any((l) => l.endsWith('· Tiên thường $khang')), isTrue);
      expect(lines.any((l) => l.contains('Tết Nguyên đán')), isTrue);
      expect(lines.where((l) => l.contains('ram-thang-gieng')), isEmpty);

      final dates = [for (final l in lines) ?_dateOf(l)];
      expect(dates, isNotEmpty);
      const end = SolarDate(2028, 1, 6);
      for (final d in dates) {
        expect(
          d.compareTo(exportToday) >= 0 && d.compareTo(end) < 0,
          isTrue,
          reason: '$d ngoài [06/01/2027, 06/01/2028)',
        );
      }
      for (var i = 1; i < dates.length; i++) {
        expect(
          dates[i - 1].compareTo(dates[i]) <= 0,
          isTrue,
          reason: 'ngày không tăng dần: ${dates[i - 1]} rồi ${dates[i]}',
        );
      }
    });

    test(
      'AC1 lịch năm tới: biên cửa sổ, thứ tự cùng ngày, tháng nhuận, id lạ bỏ',
      () {
        GioOccurrence g(String id, GioKind k, SolarDate s, LunarDate l) =>
            GioOccurrence(
              personId: id,
              kind: k,
              lunarYear: l.year,
              lunarDate: l,
              solarDate: s,
            );
        const kl = LunarDate(2026, 10, 25);
        final schedule = (
          gio: [
            g(khangId, GioKind.gio, const SolarDate(2028, 1, 5), kl),
            g(khangId, GioKind.gio, const SolarDate(2028, 1, 6), kl),
            g(khangId, GioKind.tienThuong, exportToday, kl),
            g(khangId, GioKind.gio, const SolarDate(2027, 1, 5), kl),
            g(
              maiId,
              GioKind.gio,
              const SolarDate(2027, 6, 10),
              const LunarDate(2027, 4, 15, isLeap: true),
            ),
            g(khangId, GioKind.gio, exportToday, kl),
          ],
          needs: <FamilyRuleNeed>[],
          holidays: const [
            HolidayOccurrence(
              id: 'ram-thang-gieng',
              solarDate: SolarDate(2027, 3, 3),
            ),
            HolidayOccurrence(id: 'tet-nguyen-dan', solarDate: exportToday),
          ],
          reminders: <PlannedReminder>[],
        );

        final book = buildBook(sampleFamily(), schedule, today: exportToday);

        expect(entryLines(book, _calendar, ''), [
          '06/01/2027 · Giỗ $khang (25/10 âm lịch)',
          '06/01/2027 · Tiên thường $khang',
          '06/01/2027 · Tết Nguyên đán',
          '10/06/2027 · Giỗ $mai (15/4 nhuận âm lịch)',
          '05/01/2028 · Giỗ $khang (25/10 âm lịch)',
        ]);
      },
    );

    test('AC1 nếp nhà: 5 dòng quy tắc và quy tắc riêng', () async {
      final book = await _sampleBook();

      expect(entryLines(book, _rules, ''), [
        'Lễ tiên thường: Có',
        'Mất ngày 30 khi tháng thiếu: Chưa chọn',
        'Mất trong tháng nhuận: Tháng thường',
        'Giờ nhắc: 07:00',
        'Lễ tết nhà làm: Tết Nguyên đán, Thanh minh',
      ]);
      expect(entryLines(book, _rules, 'Giỗ ông nội (mẫu thử)'), [
        'Con cháu về đủ trước 10 giờ sáng.',
      ]);
    });

    test('AC1 nếp nhà: quy tắc đã chọn in đúng nhãn', () {
      final base = sampleFamily();
      final s = base.copyWith(
        familyRules: base.familyRules.copyWith(
          tienThuongEnabled: false,
          day30Rule: Day30Rule.firstDayOfNextMonth,
          leapMonthRule: LeapMonthRule.leapMonthWhenPresent,
          reminderHour: 18,
          holidaysEnabled: ['ram', 'tat-nien', 'tet-nguyen-dan'],
        ),
      );
      final book = buildBook(s, emptySchedule, today: exportToday);

      expect(entryLines(book, _rules, ''), [
        'Lễ tiên thường: Không',
        'Mất ngày 30 khi tháng thiếu: Mùng 1 tháng sau',
        'Mất trong tháng nhuận: Tháng nhuận',
        'Giờ nhắc: 18:00',
        'Lễ tết nhà làm: Tết Nguyên đán, Tất niên, Rằm hằng tháng',
      ]);
    });

    test('AC1 lời kể: người kể còn sống bị chính sách bỏ; lời kể của người đã mất có thời lượng', () async {
      final empty = await _sampleBook();
      expect(sectionOf(empty, _stories).entries.map((e) => e.lines).toList(), [
        ['Chưa có lời kể nào'],
      ]);

      final base = sampleFamily();
      final s = base.copyWith(
        recordings: [
          ...base.recordings,
          Recording(
            id: '9a8b7c6d-5e4f-4a3b-8c2d-1e0f9a8b7c6d',
            tellerId: locId,
            subjectId: khangId,
            filePath: 'media/ghi-am/9a8b7c6d.m4a',
            consentRecorded: true,
            durationSeconds: 312,
            // 17:30 UTC ngày 28/11 = ngày 29/11 giờ Việt Nam.
            createdAt: DateTime.utc(2026, 11, 28, 17, 30),
          ),
        ],
      );
      final book = await _sampleBook(s);

      expect(entryLines(book, _stories, 'Lời kể của $loc về $khang'), [
        'Ghi ngày 29/11/2026 · 5 phút 12 giây',
      ]);
      expect(sectionOf(book, _stories).entries, hasLength(1));
      expect(allText(book).where((t) => t.contains('media/')), isEmpty);
    });

    test(
      'AC1 nguồn ngày mất: ngày, tình trạng, từng nguồn của mỗi người đã mất',
      () async {
        final book = await _sampleBook();

        expect(
          sectionOf(book, _sources).entries.map((e) => e.heading),
          unorderedEquals([
            loc,
            'Chưa rõ tên',
            khang,
            mai,
            sampleName(phucId),
            sampleName(dinhId),
          ]),
        );
        expect(entryLines(book, _sources, sampleName(dinhId)), [
          'Ngày mất: 3/7/2005 âm lịch',
          'Tình trạng: Có dị bản',
          'Nguồn: Lời kể – Con gái kể (mẫu thử)',
          'Nguồn: Bia mộ – Bia mộ ghi lệch một ngày (mẫu thử)',
        ]);
        expect(entryLines(book, _sources, mai), [
          'Ngày mất: 15/4 nhuận/2020 âm lịch',
          'Tình trạng: Đã xác nhận',
          'Nguồn: Giấy tờ – Giấy chứng tử (mẫu thử)',
        ]);
        expect(entryLines(book, _sources, loc), [
          'Ngày mất: khoảng năm 1968',
          'Tình trạng: Ước tính',
          'Nguồn: chưa ghi',
        ]);
        expect(entryLines(book, _sources, 'Chưa rõ tên'), [
          'Ngày mất: chưa rõ',
          'Tình trạng: Chưa có',
          'Nguồn: chưa ghi',
        ]);
        expect(entryLines(book, _sources, sampleName(phucId)), [
          'Ngày mất: 10/03/1972 dương lịch',
          'Tình trạng: Cần xác nhận',
          'Nguồn: chưa ghi',
        ]);
      },
    );
  });

  group('AC2 TC20 ExportPolicy.forRelatives', () {
    test('AC2 TC20 người còn sống chỉ có họ tên và quan hệ', () {
      final book = buildBook(tc20Family(), emptySchedule, today: exportToday);
      final text = allText(book);

      for (final secret in [
        'QUE-SONG-1',
        'MO-SONG-1',
        'TIEUSU-SONG-1',
        'NGUON-SONG-1',
        '1777',
        'media/',
      ]) {
        expect(
          text.where((t) => t.contains(secret)),
          isEmpty,
          reason: 'trường của người còn sống lọt vào sổ: $secret',
        );
      }
      _expectOnlyRelations(book, hoa);
      expect(
        sectionOf(book, _sources).entries.map((e) => e.heading),
        isNot(contains(hoa)),
      );
      // Đối chứng: trường của người đã mất vẫn in.
      expect(text.any((t) => t.contains('QUE-MAT-1')), isTrue);
    });

    test(
      'AC2 TC20 mọi người còn sống của sampleFamily: hồ sơ chỉ có dòng quan hệ',
      () async {
        final book = await _sampleBook();
        final living = sampleFamily().persons.where((p) => p.isLiving);

        expect(living, isNotEmpty);
        for (final p in living) {
          _expectOnlyRelations(book, p.fullName);
        }
      },
    );
  });

  group('Ca biên', () {
    test('Dữ liệu lệch: người còn sống có DeathDate → không giỗ, không nguồn, không cần quy tắc', () async {
      final base = sampleFamily();
      final s = base.copyWith(
        deathDates: [
          ...base.deathDates,
          const DeathDate(
            personId: hoaId,
            lunarDate: LunarDate(2020, 3, 10),
            status: DateStatus.confirmed,
            calendarTz: CalendarTz.utc7,
          ),
        ],
      );
      final real = await scheduleFor(s);
      // Thêm chắc chắn một dòng giỗ và một "cần quy tắc" của Hòa trong cửa sổ,
      // để test không phụ thuộc lõi có lọc người còn sống hay không.
      final schedule = (
        gio: [
          ...real.gio,
          const GioOccurrence(
            personId: hoaId,
            kind: GioKind.gio,
            lunarYear: 2027,
            lunarDate: LunarDate(2027, 3, 10),
            solarDate: SolarDate(2027, 4, 16),
          ),
        ],
        needs: [
          ...real.needs,
          (
            personId: hoaId,
            need: const NeedsFamilyRule(
              FamilyRuleKind.day30,
              2027,
              LunarDate(2027, 3, 29),
            ),
          ),
        ],
        holidays: real.holidays,
        reminders: real.reminders,
      );

      final book = buildBook(s, schedule, today: exportToday);
      final lines = entryLines(book, _calendar, '');

      expect(lines.where((l) => l.contains(hoa)), isEmpty);
      expect(
        sectionOf(book, _sources).entries.map((e) => e.heading),
        isNot(contains(hoa)),
      );
      _expectOnlyRelations(book, hoa);
    });

    test(
      'Chưa chọn quy tắc ngày 30 (TC17) → dòng báo chưa tính được giỗ',
      () async {
        final clock = clockInLunarYear(firstShortChapYear(2027));
        final s = tc17Family();
        final schedule = await scheduleFor(s, clock: clock);
        expect(schedule.needs, isNotEmpty, reason: 'tiền đề TC17');

        final book = buildBook(s, schedule, today: todayOf(clock));

        expect(
          entryLines(book, _calendar, ''),
          contains('Chưa tính được ngày giỗ của $khang: nhà chưa chọn quy tắc'),
        );
      },
    );

    test('Gia đình rỗng (chỉ bản thân) → đủ 6 phần với chữ rỗng', () {
      final base = sampleFamily();
      const selfId = '1d2e3f4a-5b6c-4d7e-8f9a-0b1c2d3e4f5a';
      final s = FamilySnapshot(
        household: base.household,
        persons: const [
          Person(id: selfId, fullName: 'Trần Văn Thử', isSelf: true),
        ],
        marriages: const [],
        deathDates: const [],
        dateSources: const [],
        recordings: const [],
        familyRules: FamilyRules(
          householdId: base.household.id,
          tienThuongEnabled: false,
          reminderHour: 7,
          holidaysEnabled: const [],
        ),
        customRules: const [],
      );

      final book = buildBook(s, emptySchedule, today: exportToday);

      expect(book.sections.map((s) => s.title).toList(), _sections);
      expect(entryLines(book, _tree, 'Đời 1'), ['Trần Văn Thử']);
      expect(entryLines(book, _profiles, 'Trần Văn Thử'), isEmpty);
      expect(entryLines(book, _calendar, ''), ['Chưa có ngày giỗ, lễ tết nào']);
      expect(entryLines(book, _rules, ''), [
        'Lễ tiên thường: Không',
        'Mất ngày 30 khi tháng thiếu: Chưa chọn',
        'Mất trong tháng nhuận: Chưa chọn',
        'Giờ nhắc: 07:00',
        'Lễ tết nhà làm: không',
      ]);
      expect(sectionOf(book, _rules).entries, hasLength(1));
      expect(entryLines(book, _stories, ''), ['Chưa có lời kể nào']);
      expect(entryLines(book, _sources, ''), ['Chưa có ngày mất nào']);
    });

    test('Không có người nào → cây và hồ sơ ghi "Chưa có người nào"', () {
      final base = sampleFamily();
      final s = FamilySnapshot(
        household: base.household,
        persons: const [],
        marriages: const [],
        deathDates: const [],
        dateSources: const [],
        recordings: const [],
        familyRules: base.familyRules,
        customRules: const [],
      );

      final book = buildBook(s, emptySchedule, today: exportToday);

      expect(entryLines(book, _tree, ''), ['Chưa có người nào']);
      expect(entryLines(book, _profiles, ''), ['Chưa có người nào']);
    });

    test('Edge 200 người: đủ 200 hồ sơ, ≥ 8 đời, không ném', () async {
      final s = bigFamily();
      expect(s.persons, hasLength(200));

      final book = buildBook(s, await scheduleFor(s), today: exportToday);

      expect(sectionOf(book, _profiles).entries, hasLength(200));
      final gens = sectionOf(book, _tree).entries.map((e) => e.heading);
      expect(gens.length, greaterThanOrEqualTo(8));
      expect(gens, isNot(contains('Chưa rõ đời')));
    }, timeout: const Timeout(Duration(minutes: 2)));
  });
}
