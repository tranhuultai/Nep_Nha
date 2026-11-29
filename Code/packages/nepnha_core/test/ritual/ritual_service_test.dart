// Story 7.2 (RED): RitualService.fillRitual tự điền văn khấn.
// Nguồn: ThuyetMinhChiTiet_2 §4.6.5 (bảng danh xưng, bên ngoại/dâu/rể/ngoài ba đời để trống, ghi "cần người am hiểu xác nhận"),
// Bảng 5.5 TC18 (cháu nội giỗ ông nội -> "Hiển tổ khảo", ô tự điền tô màu), TC19 (ông ngoại -> ô trống + ghi chú, không điền đoán).
// Bảng danh xưng CHƯA đối chiếu sách bậc B (7.1); chỉ kiểm đúng các cặp tài liệu nêu. Mẫu dưới đây là MẪU GIẢ, không phải lời khấn thật.
// Mốc lịch: 17/2/2026 = mùng 1 Tết Bính Ngọ; 29/1/2025 = mùng 1 Tết Ất Tỵ; 23/5/2020 = mùng 1 tháng 4 nhuận 2020
// (lịch Việt Nam UTC+7, nguồn công khai về lịch âm; test/calendar/answer_key_test.dart của 2.4 dùng cùng bộ mốc).
//
// API dev phải cài: lib/src/ritual/ritual_service.dart (+ honorific_rules.dart nội bộ)
//   final class RitualField {
//     const RitualField({required String key, required String value, required bool autoFilled, String? note});
//     // key: 'ngay_am' | 'can_chi' | 'tin_chu' | 'noi_o' | 'danh_xung' | 'ho_ten_nguoi_duoc_cung' (tên chỗ trống {{key}})
//     // value: '' nếu để trống; note: null trừ khi để trống danh xưng -> 'cần người am hiểu xác nhận'
//   }
//   final class RitualFill {
//     final String text;                        // body với mọi {{key}} đã thay bằng value (trống -> '')
//     final Map<String, RitualField> fields;    // đủ 6 key trên
//   }
//   final class RitualService {
//     RitualService(FamilySnapshot snapshot);
//     Result<RitualFill> fillRitual(RitualTemplate template, String worshipperId, String deceasedId, SolarDate today);
//   }
// Quy ước:
// - ngay_am: ngày âm của `today` (toLunar, UTC+7) dạng 'ngày D tháng M' (+ ' nhuận' sau M nếu tháng nhuận); autoFilled.
// - can_chi: canChiOfYear(năm âm của today), vd 'Bính Ngọ'; autoFilled.
// - tin_chu / ho_ten_nguoi_duoc_cung: fullName; autoFilled. Người chưa rõ tên (isUnknownName) -> value '', autoFilled false.
// - noi_o: Person không có trường nơi ở -> luôn value '', autoFilled false.
// - danh_xung: theo đường quan hệ người khấn -> người được cúng: chỉ trực hệ bên nội (cha mẹ, ông bà nội, cụ nội) và
//   giới tính đã biết; còn lại (ngoại, dâu, rể, vợ/chồng, ngoài ba đời, không quan hệ, giới tính chưa rõ) -> value '', autoFilled false, note nêu trên.
// - today ngoài 1900..2100 -> Err(InvalidLunarDate(outOfSupportedRange)); id không có trong gia đình -> Err(Unknown).
// - Không ném exception; không dùng ngày mất của người được cúng.
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';
import 'package:test/test.dart';

const _note = 'cần người am hiểu xác nhận';

final _template = RitualTemplate(
  id: 'mau-thu',
  title: 'MẪU THỬ',
  occasion: 'gio',
  body: 'MẪU THỬ: {{ngay_am}} {{can_chi}}; tín chủ {{tin_chu}} ở {{noi_o}}; cúng {{danh_xung}} {{ho_ten_nguoi_duoc_cung}}.',
  citations: const [],
  author: 'test',
);

const _tet2026 = SolarDate(2026, 2, 17);
final _svc = RitualService(sampleFamily());

RitualFill _ok(Result<RitualFill> r) {
  expect(r, isA<Ok<RitualFill>>());
  return (r as Ok<RitualFill>).value;
}

RitualFill _fill(String from, String to, [SolarDate today = _tet2026]) =>
    _ok(_svc.fillRitual(_template, from, to, today));

String _hon(RitualFill f) => f.fields['danh_xung']!.value;

void main() {
  group('AC#1 ô tự điền', () {
    test(
      'AC#1 TC18 ngày âm, can chi, tín chủ, họ tên được đánh dấu autoFilled',
      () {
        final f = _fill(anId, khangId);
        expect(f.fields.keys.toSet(), {
          'ngay_am',
          'can_chi',
          'tin_chu',
          'noi_o',
          'danh_xung',
          'ho_ten_nguoi_duoc_cung',
        });
        expect(f.fields['ngay_am']!.value, 'ngày 1 tháng 1');
        expect(f.fields['can_chi']!.value, 'Bính Ngọ');
        expect(f.fields['tin_chu']!.value, 'Trần Văn An');
        expect(f.fields['ho_ten_nguoi_duoc_cung']!.value, 'Trần Văn Khang');
        for (final k in [
          'ngay_am',
          'can_chi',
          'tin_chu',
          'danh_xung',
          'ho_ten_nguoi_duoc_cung',
        ]) {
          expect(f.fields[k]!.autoFilled, isTrue, reason: k);
        }
      },
    );

    test('AC#1 text thay hết chỗ trống bằng giá trị', () {
      final f = _fill(anId, khangId);
      expect(f.text, startsWith('MẪU THỬ:'));
      expect(f.text, contains('ngày 1 tháng 1 Bính Ngọ'));
      expect(f.text, contains('tín chủ Trần Văn An'));
      expect(f.text, contains('Hiển tổ khảo Trần Văn Khang'));
      expect(f.text, isNot(contains('{{')));
    });

    test('AC#1 nơi ở không có dữ liệu: để trống, không autoFilled', () {
      final f = _fill(anId, khangId).fields['noi_o']!;
      expect(f.value, '');
      expect(f.autoFilled, isFalse);
    });

    test(
      'AC#1 năm can chi theo năm âm: 1/1/2026 dương còn thuộc năm Ất Tỵ',
      () {
        final f = _fill(anId, khangId, const SolarDate(2026, 1, 1));
        expect(f.fields['can_chi']!.value, 'Ất Tỵ');
      },
    );

    test('AC#1 mùng 1 Tết Ất Tỵ 29/1/2025', () {
      final f = _fill(anId, khangId, const SolarDate(2025, 1, 29));
      expect(f.fields['ngay_am']!.value, 'ngày 1 tháng 1');
      expect(f.fields['can_chi']!.value, 'Ất Tỵ');
    });

    test('AC#1 tháng nhuận: 23/5/2020 là mùng 1 tháng 4 nhuận', () {
      final f = _fill(anId, khangId, const SolarDate(2020, 5, 23));
      expect(f.fields['ngay_am']!.value, 'ngày 1 tháng 4 nhuận');
      expect(f.fields['can_chi']!.value, 'Canh Tý');
    });

    test('AC#1 người được cúng chưa rõ tên: họ tên để trống, danh xưng vẫn theo quan hệ', () {
      final f = _fill(anId, baCoId); // bà cố, isUnknownName
      expect(f.fields['ho_ten_nguoi_duoc_cung']!.value, '');
      expect(f.fields['ho_ten_nguoi_duoc_cung']!.autoFilled, isFalse);
      expect(_hon(f), 'Hiển tằng tổ tỷ');
    });

    test('AC#1 người được cúng chưa có ngày mất xác nhận vẫn điền được (không dùng ngày mất)', () {
      // Hòa (bà nội) chưa có bản ghi ngày mất trong sample_family.
      expect(_hon(_fill(anId, hoaId)), 'Hiển tổ tỷ');
    });

    test('AC#1 ngoài 1900..2100 trả lỗi, không ném', () {
      final r = _svc.fillRitual(
        _template,
        anId,
        khangId,
        const SolarDate(1899, 6, 1),
      );
      expect(
        r,
        const Err<RitualFill>(
          InvalidLunarDate(InvalidLunarDateReason.outOfSupportedRange),
        ),
      );
    });

    test('AC#1 id không có trong gia đình trả Unknown', () {
      final r = _svc.fillRitual(_template, anId, 'khong-co', _tet2026);
      expect(r, isA<Err<RitualFill>>());
      expect((r as Err<RitualFill>).failure, isA<Unknown>());
    });
  });

  group('AC#2 bảng danh xưng', () {
    test(
      'AC#2 con giỗ cha -> Hiển khảo',
      () => expect(_hon(_fill(anId, minhId)), 'Hiển khảo'),
    );
    test(
      'AC#2 con giỗ mẹ -> Hiển tỷ',
      () => expect(_hon(_fill(anId, lanId)), 'Hiển tỷ'),
    );
    test(
      'AC#2 TC18 cháu nội giỗ ông nội -> Hiển tổ khảo',
      () => expect(_hon(_fill(anId, khangId)), 'Hiển tổ khảo'),
    );
    test(
      'AC#2 cháu nội giỗ bà nội -> Hiển tổ tỷ',
      () => expect(_hon(_fill(anId, hoaId)), 'Hiển tổ tỷ'),
    );
    test(
      'AC#2 cháu giỗ cụ ông -> Hiển tằng tổ khảo',
      () => expect(_hon(_fill(anId, locId)), 'Hiển tằng tổ khảo'),
    );
    test(
      'AC#2 cháu giỗ cụ bà -> Hiển tằng tổ tỷ',
      () => expect(_hon(_fill(anId, baCoId)), 'Hiển tằng tổ tỷ'),
    );
    test(
      'AC#2 con gái giỗ cha cũng Hiển khảo (không phụ thuộc giới người khấn)',
      () => expect(_hon(_fill(binhId, minhId)), 'Hiển khảo'),
    );
  });

  group('AC#3 để trống, ghi chú', () {
    void expectBlank(String from, String to) {
      final h = _fill(from, to).fields['danh_xung']!;
      expect(h.value, '');
      expect(h.autoFilled, isFalse);
      expect(h.note, _note);
    }

    test(
      'AC#3 TC19 cháu ngoại giỗ ông ngoại',
      () => expectBlank(dungId, khangId),
    );
    test('AC#3 cháu ngoại giỗ bà ngoại', () => expectBlank(dungId, hoaId));
    test('AC#3 dâu giỗ bố chồng', () => expectBlank(lanId, khangId));
    test('AC#3 rể giỗ bố vợ', () => expectBlank(tungId, khangId));
    test(
      'AC#3 vợ giỗ chồng (không thuộc cha mẹ, ông bà, cụ)',
      () => expectBlank(hoaId, khangId),
    );
    test('AC#3 ngoài ba đời: cụ kỵ (đời thứ 4 trên)', () {
      const kyId = 'ky-thu';
      final base = sampleFamily();
      final snap = base.copyWith(
        persons: [
          ...base.persons.map(
            (p) => p.id == locId ? p.copyWith(fatherId: kyId) : p,
          ),
          const Person(
            id: kyId,
            fullName: 'Trần Văn Kỵ (thử)',
            gender: Gender.male,
            isLiving: false,
          ),
        ],
      );
      final h = _ok(
        RitualService(snap).fillRitual(_template, anId, kyId, _tet2026),
      ).fields['danh_xung']!;
      expect(h.value, '');
      expect(h.note, _note);
    });
    test('AC#3 cha/ông nội chưa rõ giới tính: không đoán khảo hay tỷ', () {
      final base = sampleFamily();
      final snap = base.copyWith(
        persons: base.persons
            .map(
              (p) => p.id == khangId ? p.copyWith(gender: Gender.unknown) : p,
            )
            .toList(),
      );
      final h = _ok(
        RitualService(snap).fillRitual(_template, anId, khangId, _tet2026),
      ).fields['danh_xung']!;
      expect(h.value, '');
      expect(h.note, _note);
    });
    test('AC#3 không có quan hệ: để trống, không lỗi', () {
      final base = sampleFamily();
      final snap = base.copyWith(
        persons: [
          ...base.persons,
          const Person(id: 'la', fullName: 'Người lạ (thử)'),
        ],
      );
      final h = _ok(
        RitualService(snap).fillRitual(_template, anId, 'la', _tet2026),
      ).fields['danh_xung']!;
      expect(h.value, '');
      expect(h.note, _note);
    });
    test('AC#3 TC19 không ô nào bị điền đoán: text không chứa chữ Hiển', () {
      final f = _fill(dungId, khangId);
      expect(f.text, isNot(contains('Hiển')));
      expect(f.fields['danh_xung']!.autoFilled, isFalse);
    });
    test('AC#3 ô điền được không có ghi chú', () {
      expect(_fill(anId, khangId).fields['danh_xung']!.note, isNull);
    });
  });
}
