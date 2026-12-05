// RED cho story 8.1 (ExportPolicy). Chưa có mã sản phẩm: file này lỗi biên dịch cho tới khi
// lib/src/export/export_policy.dart được cài và export từ package:nepnha_core/nepnha_core.dart.
//
// API cần cài (xem Dev Notes ADR-014):
//   abstract final class ExportPolicy {
//     static FamilySnapshot forRelatives(FamilySnapshot snapshot, {bool includeLivingMedia = false});
//   }
// Quy ước test dựa trên (AC nêu "cạnh quan hệ", "đường dẫn ảnh, ghi âm"):
//  - Cạnh quan hệ = Person.fatherId, Person.motherId và toàn bộ Marriage.
//  - Người còn sống = Person.isLiving == true. Bản sao giữ isLiving mặc định (true) vì mặc định của Person.
//  - Ảnh = Person.photoPath; ghi âm = Recording có tellerId hoặc subjectId là người còn sống.
//  - DeathDate, DateSource của người còn sống bị bỏ hẳn; của người đã khuất giữ nguyên.
//  - Household, FamilyRules, CustomRule không thuộc dữ liệu người: giữ nguyên.
// Dữ liệu fixture là hư cấu do test tự dựng (không phải nội dung phong tục).
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';
import 'package:test/test.dart';

const _solar = SolarDate(2019, 12, 20);
const _lunar = LunarDate(2019, 11, 25);

// Người còn sống với MỌI trường Person được điền.
const _livingFull = Person(
  id: 'L1',
  fullName: 'Người Sống Một',
  isUnknownName: true,
  gender: Gender.female,
  fatherId: 'D1',
  motherId: 'D2',
  birthOrder: 2,
  birthYear: 1980,
  hometown: 'Quê L1',
  burialPlace: 'Nơi chôn L1',
  biography: 'Tiểu sử L1',
  photoPath: 'media/photos/l1.jpg',
  isLiving: true,
  isSelf: true,
  needsInfo: true,
);

// Người đã khuất với mọi trường điền.
const _deadFull = Person(
  id: 'D1',
  fullName: 'Người Khuất Một',
  isUnknownName: false,
  gender: Gender.male,
  fatherId: 'D0',
  motherId: 'D00',
  birthOrder: 1,
  birthYear: 1930,
  hometown: 'Quê D1',
  burialPlace: 'Nơi chôn D1',
  biography: 'Tiểu sử D1',
  photoPath: 'media/photos/d1.jpg',
  isLiving: false,
  isSelf: false,
  needsInfo: true,
);

final _createdAt = DateTime.utc(2026, 11, 29, 3);

Recording _rec(String id, String teller, String subject) => Recording(
  id: id,
  tellerId: teller,
  subjectId: subject,
  promptId: 'p1',
  filePath: 'media/audio/$id.m4a',
  consentRecorded: true,
  durationSeconds: 42,
  createdAt: _createdAt,
);

FamilySnapshot _snap({List<Person>? persons}) => FamilySnapshot(
  household: const Household(
    id: 'H',
    name: 'Nhà thử',
    regionDefault: Region.north,
  ),
  persons: persons ?? [_livingFull, _deadFull],
  marriages: const [
    Marriage(id: 'M1', personAId: 'L1', personBId: 'D1', orderIndex: 0),
  ],
  deathDates: [
    DeathDate(
      personId: 'D1',
      solarDate: _solar,
      lunarDate: _lunar,
      estimatedYear: 2019,
      region: Region.north,
      calendarTz: CalendarTz.utc7,
      status: DateStatus.confirmed,
      verified: true,
      confirmedBy: 'L1',
      confirmedAt: _createdAt,
    ),
    // Dữ liệu bất thường: người còn sống có DeathDate; chính sách vẫn phải bỏ.
    const DeathDate(
      personId: 'L1',
      solarDate: _solar,
      status: DateStatus.estimated,
    ),
  ],
  dateSources: const [
    DateSource(
      id: 'S1',
      personId: 'D1',
      kind: DateSourceKind.tombstone,
      note: 'Bia D1',
    ),
    DateSource(
      id: 'S2',
      personId: 'L1',
      kind: DateSourceKind.oral,
      note: 'Lời kể L1',
    ),
  ],
  recordings: [
    _rec('R_live_subject', 'D1', 'L1'),
    _rec('R_live_teller', 'L1', 'D1'),
    _rec('R_dead_both', 'D1', 'D1'),
  ],
  familyRules: FamilyRules(
    householdId: 'H',
    tienThuongEnabled: true,
    day30Rule: Day30Rule.lastDayOfMonth,
    leapMonthRule: LeapMonthRule.regularMonth,
    reminderHour: 8,
    holidaysEnabled: const ['tet'],
  ),
  customRules: const [
    CustomRule(id: 'C1', householdId: 'H', title: 't', body: 'b'),
  ],
);

Person _p(FamilySnapshot s, String id) =>
    s.persons.firstWhere((p) => p.id == id);

void main() {
  group('AC#1 người còn sống chỉ giữ id, fullName, gender và cạnh quan hệ', () {
    test('AC#1 TC01 bản sao khác đối tượng gốc, gốc không bị đổi', () {
      final src = _snap();
      final before = _snap();
      final out = ExportPolicy.forRelatives(src);
      expect(identical(out, src), isFalse);
      expect(src, equals(before));
      expect(_p(src, 'L1'), equals(_livingFull));
    });

    test('AC#1 TC02 người còn sống: từng trường Person ngoài id/fullName/gender/cạnh về mặc định', () {
      final l = _p(ExportPolicy.forRelatives(_snap()), 'L1');
      const d = Person(id: 'x', fullName: 'x'); // mặc định của Person
      // Giữ lại
      expect(l.id, 'L1');
      expect(l.fullName, 'Người Sống Một');
      expect(l.gender, Gender.female);
      expect(l.fatherId, 'D1');
      expect(l.motherId, 'D2');
      // Bỏ: từng trường
      expect(l.isUnknownName, d.isUnknownName, reason: 'isUnknownName');
      expect(l.birthOrder, isNull, reason: 'birthOrder');
      expect(l.birthYear, isNull, reason: 'birthYear');
      expect(l.hometown, isNull, reason: 'hometown');
      expect(l.burialPlace, isNull, reason: 'burialPlace');
      expect(l.biography, isNull, reason: 'biography');
      expect(l.photoPath, isNull, reason: 'photoPath');
      expect(l.isSelf, d.isSelf, reason: 'isSelf');
      expect(l.needsInfo, d.needsInfo, reason: 'needsInfo');
      expect(l.isLiving, isTrue, reason: 'vẫn là người còn sống');
    });

    test('AC#1 TC03 so toàn bộ props: bản sao của người sống == chỉ 5 trường được giữ', () {
      final l = _p(ExportPolicy.forRelatives(_snap()), 'L1');
      expect(
        l,
        equals(
          const Person(
            id: 'L1',
            fullName: 'Người Sống Một',
            gender: Gender.female,
            fatherId: 'D1',
            motherId: 'D2',
          ),
        ),
      );
    });

    test('AC#1 TC04 cạnh quan hệ: Marriage giữ nguyên, số người không đổi, thứ tự giữ', () {
      final src = _snap();
      final out = ExportPolicy.forRelatives(src);
      expect(out.marriages, equals(src.marriages));
      expect(
        out.persons.map((p) => p.id),
        equals(src.persons.map((p) => p.id)),
      );
    });

    test('AC#1 TC05 DeathDate và DateSource của người sống bị bỏ; của người khuất giữ nguyên', () {
      final src = _snap();
      final out = ExportPolicy.forRelatives(src);
      expect(out.deathDates.where((d) => d.personId == 'L1'), isEmpty);
      expect(out.dateSources.where((s) => s.personId == 'L1'), isEmpty);
      expect(
        out.deathDates,
        equals(src.deathDates.where((d) => d.personId == 'D1').toList()),
      );
      expect(
        out.dateSources,
        equals(src.dateSources.where((s) => s.personId == 'D1').toList()),
      );
    });

    test('AC#1 TC06 Recording liên quan người sống (người kể hoặc người được kể) bị bỏ khi mặc định', () {
      final out = ExportPolicy.forRelatives(_snap());
      expect(out.recordings.map((r) => r.id), equals(['R_dead_both']));
    });

    test(
      'AC#1 TC07 không rò: không chuỗi nào của người sống còn trong bản sao',
      () {
        final out = ExportPolicy.forRelatives(_snap());
        final dump = [
          ...out.persons.map((p) => p.toString()),
          ...out.persons.expand(
            (p) => [p.hometown, p.burialPlace, p.biography, p.photoPath],
          ),
          ...out.dateSources.map((s) => s.note),
          ...out.recordings.map((r) => r.filePath),
        ].join('|');
        for (final secret in [
          'Quê L1',
          'Nơi chôn L1',
          'Tiểu sử L1',
          'l1.jpg',
          'Lời kể L1',
          'R_live',
        ]) {
          expect(dump.contains(secret), isFalse, reason: secret);
        }
      },
    );

    test('AC#1 TC08 Household, FamilyRules, CustomRule giữ nguyên', () {
      final src = _snap();
      final out = ExportPolicy.forRelatives(src);
      expect(out.household, equals(src.household));
      expect(out.familyRules, equals(src.familyRules));
      expect(out.customRules, equals(src.customRules));
    });

    test('AC#1 TC09 mặc định giống includeLivingMedia: false', () {
      final src = _snap();
      expect(
        ExportPolicy.forRelatives(src),
        equals(ExportPolicy.forRelatives(src, includeLivingMedia: false)),
      );
    });

    test(
      'AC#1 TC10 gọi hai lần cho kết quả như nhau (idempotent trên đầu ra)',
      () {
        final once = ExportPolicy.forRelatives(_snap());
        expect(ExportPolicy.forRelatives(once), equals(once));
      },
    );
  });

  group('AC#2 includeLivingMedia', () {
    test(
      'AC#2 TC01 true: người sống giữ thêm photoPath, các trường khác vẫn bỏ',
      () {
        final l = _p(
          ExportPolicy.forRelatives(_snap(), includeLivingMedia: true),
          'L1',
        );
        expect(
          l,
          equals(
            const Person(
              id: 'L1',
              fullName: 'Người Sống Một',
              gender: Gender.female,
              fatherId: 'D1',
              motherId: 'D2',
              photoPath: 'media/photos/l1.jpg',
            ),
          ),
        );
      },
    );

    test(
      'AC#2 TC02 true: Recording của người sống được giữ nguyên đủ trường',
      () {
        final src = _snap();
        final out = ExportPolicy.forRelatives(src, includeLivingMedia: true);
        expect(out.recordings, equals(src.recordings));
      },
    );

    test('AC#2 TC03 true: DeathDate/DateSource của người sống vẫn bị bỏ', () {
      final out = ExportPolicy.forRelatives(_snap(), includeLivingMedia: true);
      expect(out.deathDates.where((d) => d.personId == 'L1'), isEmpty);
      expect(out.dateSources.where((s) => s.personId == 'L1'), isEmpty);
    });

    test('AC#2 TC04 mặc định không có media của người sống', () {
      final out = ExportPolicy.forRelatives(_snap());
      expect(_p(out, 'L1').photoPath, isNull);
      expect(out.recordings.any((r) => r.id.startsWith('R_live')), isFalse);
    });

    test('AC#2 TC05 true: người đã khuất không đổi so với false', () {
      final src = _snap();
      expect(
        _p(ExportPolicy.forRelatives(src, includeLivingMedia: true), 'D1'),
        equals(_p(ExportPolicy.forRelatives(src), 'D1')),
      );
    });
  });

  group('AC#3 người đã khuất giữ đủ, không còn trường nào khác của người sống', () {
    test('AC#3 TC01 người đã khuất bằng nguyên bản (mọi trường)', () {
      final out = ExportPolicy.forRelatives(_snap());
      expect(_p(out, 'D1'), equals(_deadFull));
    });

    test(
      'AC#3 TC02 Recording chỉ giữa người đã khuất giữ nguyên đủ trường',
      () {
        final src = _snap();
        final out = ExportPolicy.forRelatives(src);
        expect(out.recordings.single, equals(src.recordings.last));
      },
    );

    test('AC#3 TC03 người còn sống chưa rõ tên: giữ id, fullName (có thể rỗng), gender; không rò trường khác', () {
      final src = _snap(
        persons: const [
          Person(
            id: 'U1',
            fullName: '',
            isUnknownName: true,
            gender: Gender.unknown,
            fatherId: 'D1',
            birthYear: 1990,
            hometown: 'Quê U1',
            needsInfo: true,
          ),
          _deadFull,
        ],
      );
      final u = _p(ExportPolicy.forRelatives(src), 'U1');
      expect(u.id, 'U1');
      expect(u.fullName, '');
      expect(u.gender, Gender.unknown);
      expect(u.fatherId, 'D1');
      expect(u.birthYear, isNull);
      expect(u.hometown, isNull);
      expect(u.needsInfo, isFalse);
    });

    test('AC#3 TC04 người còn sống không có cha mẹ: cạnh vẫn null', () {
      final src = _snap(
        persons: const [
          Person(id: 'L1', fullName: 'A', hometown: 'x'),
          _deadFull,
        ],
      );
      final l = _p(ExportPolicy.forRelatives(src), 'L1');
      expect(l.fatherId, isNull);
      expect(l.motherId, isNull);
    });

    test('AC#3 TC05 gia phả mẫu: 5 người còn sống giữ đúng 5 trường, người khuất bằng nguyên bản', () {
      // Nguồn: lib/testing/sample_family.dart của story 1.2 (nhân vật hư cấu).
      final base = sampleFamily();
      // Dựng gia phả có đúng 5 người còn sống với trường nhạy cảm điền đầy.
      final living = base.persons.where((p) => p.isLiving).take(5).toList();
      expect(living.length, 5);
      final enriched = [
        for (final p in base.persons)
          if (living.any((l) => l.id == p.id))
            p.copyWith(
              hometown: 'Quê bí mật',
              burialPlace: 'Chỗ bí mật',
              biography: 'Tiểu sử bí mật',
              photoPath: 'media/photos/${p.id}.jpg',
              birthYear: 1971,
              birthOrder: 9,
              isSelf: true,
              needsInfo: true,
            )
          else
            p,
      ];
      final out = ExportPolicy.forRelatives(base.copyWith(persons: enriched));
      expect(out.persons.length, base.persons.length);
      for (var i = 0; i < enriched.length; i++) {
        final src = enriched[i];
        final got = out.persons[i];
        if (src.isLiving) {
          expect(
            got,
            equals(
              Person(
                id: src.id,
                fullName: src.fullName,
                gender: src.gender,
                fatherId: src.fatherId,
                motherId: src.motherId,
              ),
            ),
            reason: src.id,
          );
        } else {
          expect(got, equals(src), reason: src.id);
        }
      }
      expect(out.marriages, equals(base.marriages));
    });
  });

  group('K16 chữ tự do không lộ tên người còn sống', () {
    FamilySnapshot snap() {
      final s = sampleFamily();
      return s.copyWith(
        persons: [
          for (final p in s.persons)
            p.id == khangId
                ? p.copyWith(
                    biography:
                        'Vợ là bà NGUYỄN THỊ HÒA; con trưởng Trần Văn Minh.',
                    burialPlace: 'Gần nhà Trần Văn Nam',
                  )
                : p,
        ],
        dateSources: [
          ...s.dateSources,
          const DateSource(
            id: 'ds-k16',
            personId: khangId,
            kind: DateSourceKind.oral,
            note: 'Trần Thị Hạnh kể lại',
          ),
        ],
        customRules: [
          CustomRule(
            id: 'cr-k16',
            householdId: s.household.id,
            title: 'Giỗ ông',
            body: 'Trần Văn Minh lo mâm cỗ.',
          ),
        ],
      );
    }

    test('thay họ tên đầy đủ (không phân biệt hoa thường) bằng (đã ẩn)', () {
      final out = ExportPolicy.forRelatives(snap());
      final khang = out.personById(khangId)!;
      expect(khang.biography, 'Vợ là bà (đã ẩn); con trưởng (đã ẩn).');
      expect(khang.burialPlace, 'Gần nhà (đã ẩn)');
      expect(
        out.dateSources.firstWhere((d) => d.id == 'ds-k16').note,
        '(đã ẩn) kể lại',
      );
      expect(out.customRules.single.body, '(đã ẩn) lo mâm cỗ.');
      expect(out.customRules.single.title, 'Giỗ ông');
    });

    test('tên người đã khuất và chữ khác giữ nguyên', () {
      final src = sampleFamily().copyWith(
        persons: [
          for (final p in sampleFamily().persons)
            p.id == phucId
                ? p.copyWith(biography: 'Em của Trần Văn Khang, quê Nam Định.')
                : p,
        ],
      );
      final out = ExportPolicy.forRelatives(src);
      expect(
        out.personById(phucId)!.biography,
        'Em của Trần Văn Khang, quê Nam Định.',
      );
      expect(out.personById(locId), src.personById(locId));
    });

    test('bản gốc không đổi', () {
      final src = snap();
      ExportPolicy.forRelatives(src);
      expect(src, snap());
    });
  });
}
