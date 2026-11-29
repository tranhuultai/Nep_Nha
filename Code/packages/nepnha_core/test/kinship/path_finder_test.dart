// Story 4.1 (RED): KinshipPathFinder.findPath.
// Nguồn: story 4.1 (AC1-4, Testing); ThuyetMinhChiTiet_2 §4.6.1 (ba bổ sung, phạm vi đã kiểm) và §5.1.2
// ("con của chú nhiều tuổi hơn vẫn là em họ"). Đáp án đường đi tính tay từ cây trong lib/testing/sample_family.dart,
// KHÔNG phải đáp án xưng hô (chưa đối chiếu sách bậc B); test này chỉ kiểm đường quan hệ.
//
// API dev phải cài (lib/src/kinship/path_finder.dart, export trong lib/nepnha_core.dart):
//   enum KinshipStep { father, mother, spouse, child, olderSibling, youngerSibling, sibling }
//   final class KinshipPathFinder {
//     KinshipPathFinder(FamilySnapshot snapshot);          // FamilyGraph không lộ hôn nhân nên nhận snapshot
//     Result<List<KinshipStep>> findPath(String aId, String bId);
//   }
// Quy ước:
// - Mỗi bước đi từ người hiện tại tới người kế tiếp: father/mother = lên cha/mẹ; child = xuống con;
//   spouse = sang vợ/chồng; olderSibling/youngerSibling = sang anh chị / em ruột (cùng cha hoặc mẹ),
//   so birthOrder của người kế tiếp với người hiện tại (nhỏ hơn = anh chị); thiếu birthOrder ở một bên
//   thì sibling. Không dùng birthYear (AC2: vai vế theo nhánh, không theo tuổi).
// - "Lên cha mẹ rồi xuống con" luôn được rút gọn thành một bước anh chị em (AC2).
// - Cùng một người: Ok([]). Không có người: Err(Unknown). Không có đường trong giới hạn (>9 bước, >2 bước
//   vợ chồng, không nối được) hoặc ngoài phạm vi đã kiểm: Err(OutOfScopeKinship).
// - Không phụ thuộc is_self (chuỗi tổng hợp bên dưới không có người is_self).
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';
import 'package:test/test.dart';

const f = KinshipStep.father;
const m = KinshipStep.mother;
const s = KinshipStep.spouse;
const c = KinshipStep.child;
const o = KinshipStep.olderSibling;
const y = KinshipStep.youngerSibling;

KinshipPathFinder sampleFinder() => KinshipPathFinder(sampleFamily());

List<KinshipStep> pathOf(KinshipPathFinder finder, String a, String b) {
  final r = finder.findPath(a, b);
  expect(r, isA<Ok<List<KinshipStep>>>(), reason: '$a -> $b');
  return (r as Ok<List<KinshipStep>>).value;
}

void expectOutOfScope(Result<List<KinshipStep>> r) {
  expect(r, isA<Err<List<KinshipStep>>>());
  expect((r as Err<List<KinshipStep>>).failure, isA<OutOfScopeKinship>());
}

/// Gia phả tổng hợp: thay persons/marriages của mẫu, bỏ phần còn lại không liên quan.
FamilySnapshot synth(
  List<Person> persons, [
  List<Marriage> marriages = const [],
]) => sampleFamily().copyWith(
  persons: persons,
  marriages: marriages,
  deathDates: const [],
  dateSources: const [],
  recordings: const [],
);

Person p(
  String id, {
  String? father,
  String? mother,
  int? order,
  int? year,
  Gender g = Gender.unknown,
}) => Person(
  id: id,
  fullName: id,
  gender: g,
  fatherId: father,
  motherId: mother,
  birthOrder: order,
  birthYear: year,
);

Marriage mar(String a, String b) =>
    Marriage(id: 'm-$a-$b', personAId: a, personBId: b, orderIndex: 1);

/// Chuỗi cha-con g0 <- g1 <- ... <- g(n-1): g(i) là con của g(i+1).
FamilySnapshot chain(int n) => synth([
  for (var i = 0; i < n; i++)
    p('g$i', father: i + 1 < n ? 'g${i + 1}' : null, g: Gender.male),
]);

void main() {
  group('AC#1 đường ngắn nhất, huyết thống', () {
    test(
      'AC#1 TC-trực-hệ-lên: cha, mẹ, ông, bà cố, cụ (3 đời trên trong mẫu)',
      () {
        final k = sampleFinder();
        expect(pathOf(k, anId, minhId), [f]);
        expect(pathOf(k, anId, lanId), [m]);
        expect(pathOf(k, anId, khangId), [f, f]);
        expect(pathOf(k, anId, hoaId), [f, m]);
        expect(pathOf(k, anId, locId), [f, f, f]);
        expect(pathOf(k, anId, baCoId), [f, f, m]); // người chưa rõ tên ở cuối
      },
    );

    test('AC#1 TC-trực-hệ-xuống: con, cháu, chắt', () {
      final k = sampleFinder();
      expect(pathOf(k, minhId, anId), [c]);
      expect(pathOf(k, khangId, anId), [c, c]);
      expect(pathOf(k, locId, anId), [c, c, c]);
    });

    test('AC#1 TC-vợ-chồng: một bước spouse', () {
      final k = sampleFinder();
      expect(pathOf(k, minhId, lanId), [s]);
      expect(pathOf(k, lanId, minhId), [s]);
    });

    test('AC#1 TC-cùng-người: đường rỗng', () {
      expect(pathOf(sampleFinder(), anId, anId), isEmpty);
    });

    test('AC#1 TC-không-có-người: Err(Unknown), không ném exception', () {
      final r = sampleFinder().findPath(anId, 'khong-co-nguoi-nay');
      expect(r, isA<Err<List<KinshipStep>>>());
      expect((r as Err<List<KinshipStep>>).failure, isA<Unknown>());
    });

    test('AC#1 TC-hai-đường-cùng-độ-dài: lên cha hay lên mẹ đều ra một đường, lặp lại ổn định', () {
      // Minh -> Hạnh qua Khang hoặc Hòa: hai đường 2 bước, kết quả phải là một bước anh chị em.
      final k = sampleFinder();
      final first = pathOf(k, minhId, hanhId);
      expect(first, [y]);
      for (var i = 0; i < 5; i++) {
        expect(pathOf(k, minhId, hanhId), first);
      }
      expect(pathOf(k, anId, hanhId), [f, y]);
    });

    test('AC#1 TC-giới-hạn-9-bước: chuỗi 10 đời, đầu này sang đầu kia (9 bước) -> OutOfScopeKinship', () {
      final k = KinshipPathFinder(chain(10));
      expectOutOfScope(k.findPath('g0', 'g9'));
      expectOutOfScope(k.findPath('g9', 'g0'));
    });

    test('AC#1 TC-giới-hạn-2-bước-vợ-chồng: đường cần 3 bước vợ chồng -> OutOfScopeKinship', () {
      // A=B, B~C (ruột, cha P), C=D, D~E (ruột, cha R), E=F: A->F cần 3 lần spouse.
      final k = KinshipPathFinder(
        synth(
          [
            p('A'),
            p('B', father: 'P'),
            p('C', father: 'P'),
            p('D', father: 'R'),
            p('E', father: 'R'),
            p('F'),
            p('P'),
            p('R'),
          ],
          [mar('A', 'B'), mar('C', 'D'), mar('E', 'F')],
        ),
      );
      expectOutOfScope(k.findPath('A', 'F'));
    });

    test(
      'AC#1 TC-không-nối-được: hai người không có đường -> OutOfScopeKinship',
      () {
        final k = KinshipPathFinder(synth([p('X'), p('Y')]));
        expectOutOfScope(k.findPath('X', 'Y'));
      },
    );
  });

  group('AC#2 rút gọn anh chị em, vai vế theo nhánh', () {
    test('AC#2 TC-anh-chị-em-ruột: thứ bậc theo birthOrder', () {
      final k = sampleFinder();
      expect(pathOf(k, anId, binhId), [y]);
      expect(pathOf(k, anId, cuongId), [y]);
      expect(pathOf(k, binhId, anId), [o]);
      expect(pathOf(k, cuongId, anId), [o]);
      expect(pathOf(k, binhId, cuongId), [y]);
    });

    test('AC#2 TC-chú-cô-dượng: cha có em (Nam, Hạnh); chồng của cô', () {
      final k = sampleFinder();
      expect(pathOf(k, anId, namId), [f, y]);
      expect(pathOf(k, anId, hanhId), [f, y]);
      expect(pathOf(k, anId, tungId), [f, y, s]);
    });

    test('AC#2 TC-họ-cùng-đời: con của em cha; chiều ngược lại', () {
      final k = sampleFinder();
      expect(pathOf(k, anId, dungId), [f, y, c]);
      expect(pathOf(k, anId, duyId), [f, y, c]);
      expect(pathOf(k, dungId, anId), [m, o, c]);
      expect(pathOf(k, duyId, dungId), [o]);
    });

    test('AC#2 TC-anh-chị-em-qua-người-chưa-rõ-tên: Khang ~ Mai chung mẹ chưa rõ tên', () {
      final k = sampleFinder();
      expect(pathOf(k, khangId, maiId), [y]);
      expect(pathOf(k, khangId, phucId), [y]);
      expect(pathOf(k, phucId, khangId), [o]);
    });

    test('AC#2 TC-chỉ-có-cha: Khôi chưa rõ mẹ vẫn đi được qua cha', () {
      final k = sampleFinder();
      expect(pathOf(k, khoiId, anId), [f, o, c]);
      expect(pathOf(k, anId, khoiId), [f, y, c]);
    });

    test('AC#2 TC-thứ-bậc-theo-nhánh-không-theo-tuổi: anh (order 1) sinh sau em (order 2)', () {
      final k = KinshipPathFinder(
        synth([
          p('P', g: Gender.male),
          p('X', father: 'P', order: 1, year: 1950),
          p('Y', father: 'P', order: 2, year: 1945),
        ]),
      );
      expect(pathOf(k, 'X', 'Y'), [y]);
      expect(pathOf(k, 'Y', 'X'), [o]);
    });

    test('AC#2 TC-thiếu-thứ-bậc: một bên không có birthOrder -> bước sibling, không đoán theo năm sinh', () {
      final k = KinshipPathFinder(
        synth([
          p('P', g: Gender.male),
          p('X', father: 'P', order: 1, year: 1950),
          p('Y', father: 'P', year: 1960),
        ]),
      );
      expect(pathOf(k, 'X', 'Y'), [KinshipStep.sibling]);
      expect(pathOf(k, 'Y', 'X'), [KinshipStep.sibling]);
    });
  });

  group('AC#3 phạm vi đã kiểm', () {
    test('AC#3 TC-trực-hệ-4-đời: 4 đời trên và dưới trong phạm vi, 5 đời -> OutOfScopeKinship', () {
      final k = KinshipPathFinder(chain(6));
      expect(pathOf(k, 'g0', 'g4'), [f, f, f, f]);
      expect(pathOf(k, 'g4', 'g0'), [c, c, c, c]);
      expectOutOfScope(k.findPath('g0', 'g5'));
      expectOutOfScope(k.findPath('g5', 'g0'));
    });

    test('AC#3 TC-dâu-rể: con dâu, con rể', () {
      final k = sampleFinder();
      expect(pathOf(k, khangId, lanId), [c, s]); // dâu
      expect(pathOf(k, khangId, tungId), [c, s]); // rể
    });

    test('AC#3 TC-cha-mẹ-vợ-chồng: cha mẹ của chồng, của vợ', () {
      final k = sampleFinder();
      expect(pathOf(k, lanId, khangId), [s, f]);
      expect(pathOf(k, lanId, hoaId), [s, m]);
      expect(pathOf(k, tungId, khangId), [s, f]);
      // Tổng hợp: rể gọi cha vợ
      final k2 = KinshipPathFinder(
        synth(
          [
            p('H', g: Gender.male),
            p('W', father: 'WF', g: Gender.female),
            p('WF', g: Gender.male),
          ],
          [mar('H', 'W')],
        ),
      );
      expect(pathOf(k2, 'H', 'WF'), [s, f]);
      expect(pathOf(k2, 'WF', 'H'), [c, s]);
    });

    // Ngoài phạm vi (§4.6.1 chỉ liệt kê: trực hệ <=4 đời, anh chị em ruột, họ cùng đời, anh chị em của cha mẹ
    // và vợ chồng của họ, dâu, rể, cha mẹ vợ/chồng). Hai cặp dưới đây chắc chắn không thuộc danh sách đó.
    test('AC#3 TC-ngoài-phạm-vi: anh em họ của cha (khác đời) -> OutOfScopeKinship', () {
      final k = sampleFinder();
      // Thu là con của Mai, em Khang, tức anh em họ của Minh (cha An): lệch một đời với An.
      expectOutOfScope(k.findPath(anId, thuId));
    });

    test(
      'AC#3 TC-ngoài-phạm-vi: vợ của anh em họ của cha -> OutOfScopeKinship',
      () {
        final k = sampleFinder();
        expectOutOfScope(k.findPath(anId, yenId));
      },
    );
  });

  group('AC#3 bổ sung QA: biên phạm vi', () {
    final k = KinshipPathFinder(
      synth(
        [
          p('Cha', g: Gender.male),
          p('Chu', father: 'Cha', order: 2, g: Gender.male),
          p('Thim'),
          p('An', father: 'Cha', order: 1, g: Gender.male),
          p('Con', father: 'An'),
          p('Chau', father: 'Chu'),
          p('ChiVo', father: 'VF'),
          p('VF'),
          p('Vo', father: 'VF'),
          p('Anh', father: 'VF'),
          p('ConAnh', father: 'Anh'),
          p('ConAn', father: 'An'),
          p('ChauRuot', father: 'Anh2'),
          p('Anh2', father: 'An'),
        ],
        [mar('Chu', 'Thim'), mar('An', 'Vo')],
      ),
    );

    test('AC#3 TC-USP: thím (vợ của chú) trong phạm vi', () {
      expect(pathOf(k, 'Con', 'Thim'), [f, y, s]);
    });

    // Đổi ở story 4.2 (AC1 "hai chiều"): chiều ngược của mọi quan hệ trong phạm vi §4.6.1 cũng nằm trong phạm vi.
    // Trước đây hai ca này kỳ vọng OutOfScopeKinship; nay là đường đi của chiều ngược (chú -> cháu, thím -> cháu).
    test('AC#3 TC-SD: cháu ruột (con của anh chị em) là chiều ngược của chú/bác -> trong phạm vi (4.2)', () {
      // An (order 1) là anh của Chu (order 2): Chu -> An (anh) -> ConAn (con).
      expect(pathOf(k, 'Chu', 'ConAn'), [o, c]);
    });

    test('AC#3 TC-PSD: cháu của vợ/chồng là chiều ngược của thím/mợ -> trong phạm vi (4.2)', () {
      // Vo ~ Anh cùng cha VF (không birthOrder -> sibling): An -> Vo -> Anh -> ConAnh.
      expect(pathOf(k, 'An', 'ConAnh'), [s, KinshipStep.sibling, c]);
    });

    test('AC#3 TC-PSD thím: thím (vợ của chú) gọi cháu ruột của chồng -> [spouse, olderSibling, child]', () {
      expect(pathOf(k, 'Thim', 'Con'), [s, o, c]);
    });

    test('AC#3 TC-ngoài-phạm-vi-vẫn-ngoài: chắt của anh chị em (SDD) vẫn -> OutOfScopeKinship', () {
      expectOutOfScope(k.findPath('Chu', 'ChauRuot'));
    });
  });

  group('AC#4 vai vế ngược tuổi', () {
    test('AC#4 TC-em-họ-lớn-tuổi-hơn: Thu (1960) lớn tuổi hơn Minh (1962) nhưng là em họ', () {
      // Tiền đề lấy từ chính fixture: Thu sinh trước Minh, mẹ Thu (Mai, order 2) là em của Khang (order 1).
      final snap = sampleFamily();
      expect(
        snap.personById(thuId)!.birthYear,
        lessThan(snap.personById(minhId)!.birthYear!),
      );
      expect(
        snap.personById(maiId)!.birthOrder,
        greaterThan(snap.personById(khangId)!.birthOrder!),
      );

      final k = KinshipPathFinder(snap);
      expect(pathOf(k, minhId, thuId), [f, y, c]); // Thu là em họ của Minh
      expect(pathOf(k, thuId, minhId), [m, o, c]); // Minh là anh họ của Thu
    });

    test('AC#4 TC-con-của-chú-nhiều-tuổi-hơn: tổng hợp, con của chú (1970) hơn con của anh (1980)', () {
      final k = KinshipPathFinder(
        synth([
          p('P', g: Gender.male),
          p('Anh', father: 'P', order: 1, year: 1940),
          p('Chu', father: 'P', order: 2, year: 1945),
          p('ConAnh', father: 'Anh', year: 1980),
          p('ConChu', father: 'Chu', year: 1970),
        ]),
      );
      expect(pathOf(k, 'ConAnh', 'ConChu'), [
        f,
        y,
        c,
      ]); // em họ dù nhiều tuổi hơn
      expect(pathOf(k, 'ConChu', 'ConAnh'), [f, o, c]);
    });
  });
}
