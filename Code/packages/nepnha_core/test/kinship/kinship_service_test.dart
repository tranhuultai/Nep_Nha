// Story 4.2 (RED): KinshipService.address, luật xưng hô Bắc/Nam.
// Nguồn đáp án: ThuyetMinhChiTiet_2 Bảng 5.2, §5.1.2, §4.6.1, Bảng 5.5 TC11 (chi tiết trong fixtures/kinship_pairs.yaml).
// Đáp án miền Nam trong fixture CHƯA đối chiếu sách bậc B (pending_crosscheck, story 7.1).
// Từ thân tộc miền Bắc ngoài Bảng 5.2 kiểm theo Nguyễn Văn Khang 2014 tr. 40 (nhóm "7.1 AC2 … tr. 40");
// miền Nam ngoài Bảng 5.2 chỉ kiểm "có trả lời, không rỗng", chờ TODO(người soạn) cung cấp nguồn.
//
// API dev phải cài (export trong lib/nepnha_core.dart):
//   lib/src/kinship/kinship_service.dart
//     final class KinshipAddress {
//       const KinshipAddress({required String fromCallsTo, required String toCallsFrom, required String explanation});
//       final String fromCallsTo;   // `from` gọi `to` là gì (vd "mợ Út")
//       final String toCallsFrom;   // `to` gọi `from` là gì (vd "cháu")
//       final String explanation;   // vd "vợ của em trai mẹ" (quan hệ của `to` đối với `from`)
//     }
//     final class KinshipService {
//       KinshipService(FamilySnapshot snapshot);
//       Result<KinshipAddress> address(String fromId, String toId, Region region);
//     }
//   lib/src/kinship/rules_north.dart, rules_south.dart: luật theo vùng (nội bộ, test qua KinshipService).
// Quy ước:
// - Dùng KinshipPathFinder.findPath; lỗi của nó (Unknown, OutOfScopeKinship) trả nguyên, không ném exception.
// - Miền Bắc không kèm thứ. Miền Nam kèm thứ của người bên huyết thống (birthOrder n -> thứ n+1: 1=Hai, 2=Ba,
//   3=Tư, 4=Năm) và "Út" khi người đó có birthOrder lớn nhất trong các anh chị em ruột của họ (từ 2 người trở lên).
// - Không biết birthOrder (của người đó hoặc anh chị em) -> bỏ thứ, vẫn gọi trơn ("mợ", "thím", "dượng").
// - Giải thích viết theo hướng from -> to; anh/chị/em/trai/gái theo birthOrder và giới tính.
import 'dart:io';

import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

const _fixturePath = 'test/kinship/fixtures/kinship_pairs.yaml';

Person _person(Map p) => Person(
  id: p['id'] as String,
  fullName: p['id'] as String,
  gender: p['g'] == 'm' ? Gender.male : Gender.female,
  fatherId: p['f'] as String?,
  motherId: p['m'] as String?,
  birthOrder: p['o'] as int?,
);

FamilySnapshot _snapshot(YamlMap family) => sampleFamily().copyWith(
  persons: [for (final p in family['persons'] as YamlList) _person(p as Map)],
  marriages: [
    for (final (i, m) in (family['marriages'] as YamlList).indexed)
      Marriage(
        id: 'm$i',
        personAId: (m as YamlList)[0] as String,
        personBId: m[1] as String,
        orderIndex: 1,
      ),
  ],
  deathDates: const [],
  dateSources: const [],
  recordings: const [],
);

KinshipAddress _ok(Result<KinshipAddress> r, String reason) {
  expect(r, isA<Ok<KinshipAddress>>(), reason: reason);
  return (r as Ok<KinshipAddress>).value;
}

void main() {
  final doc = loadYaml(File(_fixturePath).readAsStringSync()) as YamlMap;
  final families = doc['families'] as YamlMap;
  final pairs = (doc['pairs'] as YamlList).cast<YamlMap>();
  KinshipService service(String family) =>
      KinshipService(_snapshot(families[family] as YamlMap));

  group('AC#4 bộ cặp đáp án', () {
    test('AC#4 TC-fixture: mọi cặp có nguồn (bảng, mục); chỉ bỏ pending_crosscheck khi đối chiếu đủ hai miền', () {
      expect(pairs, isNotEmpty);
      for (final p in pairs) {
        final both =
            p['north_crosscheck'] != null && p['south_crosscheck'] != null;
        expect(p['pending_crosscheck'], !both, reason: '${p['id']}');
        final src = p['source'] as YamlMap;
        expect(src['doc'], isNotEmpty, reason: '${p['id']}');
        expect(src['table'], isNotEmpty, reason: '${p['id']}');
        expect(src['section'], isNotEmpty, reason: '${p['id']}');
      }
    });

    test('7.1 AC2: đáp án đã đối chiếu (Bắc, Nam) khớp fixture, nguồn bậc B có trong sources.yaml', () {
      final registry = {
        for (final s
            in (loadYaml(File('../../content/sources.yaml').readAsStringSync())
                    as YamlMap)['sources']
                as YamlList)
          s['id'] as String: s['tier'] as String,
      };
      var north = 0, south = 0;
      for (final p in pairs) {
        for (final region in ['north', 'south']) {
          final x = p['${region}_crosscheck'] as YamlMap?;
          if (x == null) continue;
          region == 'north' ? north++ : south++;
          expect(
            x['answer'],
            (p[region] as YamlMap)['from_calls_to'],
            reason: '${p['id']} $region',
          );
          final sources = x['sources'] as YamlList;
          expect(sources, isNotEmpty, reason: '${p['id']}');
          for (final s in sources.cast<YamlMap>()) {
            expect(registry[s['id']], 'B', reason: '${p['id']} ${s['id']}');
            expect(s['locator'], isNotEmpty, reason: '${p['id']}');
          }
        }
      }
      expect(north, pairs.length);
      expect(
        south,
        2,
      ); // thím Năm, dượng Tư (06/12); mợ Út, dượng Út còn chờ sách
    });

    test('AC#4 TC-tỉ-lệ-đúng: 100 % cặp x vùng x chiều khớp fixture', () {
      var total = 0;
      final wrong = <String>[];
      for (final p in pairs) {
        final svc = service(p['family'] as String);
        for (final (key, region) in [
          ('north', Region.north),
          ('south', Region.south),
        ]) {
          final exp = p[key] as YamlMap;
          final r = svc.address(p['from'] as String, p['to'] as String, region);
          final got = r is Ok<KinshipAddress> ? r.value : null;
          void check(String what, Object? want, Object? have) {
            if (want == null) return; // chưa có đáp án có nguồn: bỏ qua
            total++;
            if (want != have)
              wrong.add('${p['id']} $key $what: muốn "$want", có "$have"');
          }

          check('from_calls_to', exp['from_calls_to'], got?.fromCallsTo);
          check('to_calls_from', exp['to_calls_from'], got?.toCallsFrom);
        }
        // Giải thích không phụ thuộc vùng.
        total++;
        final ex = service(p['family'] as String)
            .address(p['from'] as String, p['to'] as String, Region.south);
        final have = ex is Ok<KinshipAddress> ? ex.value.explanation : null;
        if (have != p['explanation'])
          wrong.add(
            '${p['id']} explanation: muốn "${p['explanation']}", có "$have"',
          );
      }
      expect(total, greaterThan(0));
      expect(wrong, isEmpty, reason: 'đúng ${total - wrong.length}/$total');
    });
  });

  group('AC#1 hai chiều và giải thích', () {
    test('AC#1 TC-giải-thích: "vợ của em trai mẹ"', () {
      final a = _ok(service('cau').address('c', 'w', Region.north), 'c->w');
      expect(a.explanation, 'vợ của em trai mẹ');
    });

    test(
      'AC#1 TC-hai-chiều: chiều ngược đủ trả lời, không rỗng (cả hai vùng)',
      () {
        for (final region in Region.values) {
          final svc = service('cau');
          final fwd = _ok(svc.address('c', 'w', region), 'c->w $region');
          final back = _ok(svc.address('w', 'c', region), 'w->c $region');
          expect(fwd.fromCallsTo, isNotEmpty);
          expect(
            back.fromCallsTo,
            fwd.toCallsFrom,
            reason: 'chiều ngược khớp toCallsFrom',
          );
          expect(back.toCallsFrom, fwd.fromCallsTo);
          expect(back.explanation, isNotEmpty);
        }
      },
    );

    test('AC#1 TC-trực-hệ-dâu-rể: có trả lời không rỗng (đáp án cụ thể chờ TODO(người soạn))', () {
      final svc = service('cau');
      // c -> m (mẹ), m -> c (con), c -> gf (ông ngoại), w -> m (cháu dâu... qua chồng; chỉ kiểm có kết quả)
      for (final (a, b) in [
        ('c', 'm'),
        ('m', 'c'),
        ('c', 'gf'),
        ('gf', 'c'),
        ('cau', 'w'),
        ('w', 'cau'),
      ]) {
        final r = _ok(svc.address(a, b, Region.north), '$a->$b');
        expect(r.fromCallsTo.trim(), isNotEmpty, reason: '$a->$b');
        expect(r.toCallsFrom.trim(), isNotEmpty, reason: '$a->$b');
        expect(r.explanation.trim(), isNotEmpty, reason: '$a->$b');
      }
    });

    test('AC#1 TC-không-có-người: Err(Unknown), không ném exception', () {
      final r = service('cau').address('c', 'khong-co', Region.south);
      expect(r, isA<Err<KinshipAddress>>());
      expect((r as Err<KinshipAddress>).failure, isA<Unknown>());
    });

    test('AC#1 TC-ngoài-phạm-vi: trả OutOfScopeKinship ("chưa hỗ trợ")', () {
      final r = KinshipService(sampleFamily())
          .address(anId, thuId, Region.south);
      expect(r, isA<Err<KinshipAddress>>());
      expect((r as Err<KinshipAddress>).failure, isA<OutOfScopeKinship>());
    });
  });

  group('AC#2 luật Bắc/Nam (Bảng 5.2)', () {
    test('AC#2 TC-Bắc: không kèm thứ, kể cả khi biết thứ tự sinh', () {
      expect(
        _ok(service('chu').address('c', 'w', Region.north), 'chu').fromCallsTo,
        'thím',
      );
      expect(
        _ok(service('cau').address('c', 'w', Region.north), 'cau').fromCallsTo,
        'mợ',
      );
      expect(
        _ok(service('di').address('c', 'h', Region.north), 'di').fromCallsTo,
        'chú',
      );
      expect(
        _ok(service('co').address('c', 'h', Region.north), 'co').fromCallsTo,
        'chú',
      );
    });

    test(
      'AC#2 TC-Nam-thứ: thím Năm (thứ 4 -> Năm), dượng Tư (thứ 3 -> Tư)',
      () {
        expect(
          _ok(
            service('chu').address('c', 'w', Region.south),
            'chu',
          ).fromCallsTo,
          'thím Năm',
        );
        expect(
          _ok(service('di').address('c', 'h', Region.south), 'di').fromCallsTo,
          'dượng Tư',
        );
      },
    );

    test('AC#2 TC-Nam-Út: người út gọi kèm Út (mợ Út, dượng Út)', () {
      expect(
        _ok(service('cau').address('c', 'w', Region.south), 'cau').fromCallsTo,
        'mợ Út',
      );
      expect(
        _ok(service('co').address('c', 'h', Region.south), 'co').fromCallsTo,
        'dượng Út',
      );
    });

    test('AC#2 TC-thứ-theo-thứ-tự-sinh-không-theo-tuổi: đổi birthOrder đổi thứ dù năm sinh không đổi', () {
      // Cùng cây "chu" nhưng chú là người út (z chuyển lên thứ 4, chú xuống thứ 5): thím Út.
      final snap = _snapshot(families['chu'] as YamlMap);
      final swapped = snap.copyWith(
        persons: [
          for (final p in snap.persons)
            if (p.id == 'chu')
              p.copyWith(birthOrder: 5)
            else if (p.id == 'z')
              p.copyWith(birthOrder: 4)
            else
              p,
        ],
      );
      expect(
        _ok(
          KinshipService(swapped).address('c', 'w', Region.south),
          'swapped',
        ).fromCallsTo,
        'thím Út',
      );
    });
  });

  group('AC#3 TC11 mức đơn vị', () {
    test('AC#3 TC11: miền Nam, vợ của cậu -> "mợ" kèm thứ ("mợ Út"); chiều ngược lại "cháu"', () {
      final svc = service('cau');
      final a = _ok(svc.address('c', 'w', Region.south), 'c->w');
      expect(a.fromCallsTo, 'mợ Út');
      expect(a.toCallsFrom, 'cháu');
      expect(a.explanation, 'vợ của em trai mẹ');
      final back = _ok(svc.address('w', 'c', Region.south), 'w->c');
      expect(back.fromCallsTo, 'cháu');
      expect(back.toCallsFrom, 'mợ Út');
    });

    test('AC#3 TC11 biên: không biết thứ tự sinh -> bỏ thứ, vẫn gọi "mợ"', () {
      final a = _ok(
        service('cau_khong_thu').address('c', 'w', Region.south),
        'khong thu',
      );
      expect(a.fromCallsTo, 'mợ');
      expect(a.explanation, contains('vợ của'));
      expect(a.explanation, contains('mẹ'));
    });
  });

  // K1 bao-cao-danh-gia 30/11 (K2): thiếu thứ sinh hoặc giới tính thì không đoán một cách gọi.
  group('K2 thiếu dữ liệu thì nêu đủ các khả năng', () {
    FamilySnapshot chu(Person Function(Person) edit) {
      final snap = _snapshot(families['chu'] as YamlMap);
      return snap.copyWith(
        persons: [for (final p in snap.persons) p.id == 'chu' ? edit(p) : p],
      );
    }

    test('không biết thứ sinh của em/anh cha: "bác/chú", vợ là "bác/thím"', () {
      // copyWith không xóa được giá trị (null giữ nguyên) nên dựng lại người.
      final snap = chu(
        (p) => Person(
          id: p.id,
          fullName: p.fullName,
          gender: p.gender,
          fatherId: p.fatherId,
        ),
      );
      for (final region in Region.values) {
        final svc = KinshipService(snap);
        expect(
          _ok(svc.address('c', 'chu', region), 'chu $region').fromCallsTo,
          'bác/chú',
        );
        expect(
          _ok(svc.address('c', 'w', region), 'w $region').fromCallsTo,
          'bác/thím',
        );
      }
    });

    test('không biết giới tính của em cha: "chú/cô"', () {
      final snap = chu((p) => p.copyWith(gender: Gender.unknown));
      expect(
        _ok(
          KinshipService(snap).address('c', 'chu', Region.north),
          'chu',
        ).fromCallsTo,
        'chú/cô',
      );
    });
  });

  // PKG-K QA độc lập (4.2 AC#1, AC#2, K2): hai miền, chiều ngược, thứ miền Nam khi thiếu dữ liệu.
  group('PKG-K K2 ca biên', () {
    // Person.copyWith(x: null) không xóa giá trị nên dựng lại người khi cần bỏ birthOrder.
    Person rebuild(Person p, {bool dropOrder = false, Gender? gender}) =>
        Person(
          id: p.id,
          fullName: p.fullName,
          gender: gender ?? p.gender,
          fatherId: p.fatherId,
          motherId: p.motherId,
          birthOrder: dropOrder ? null : p.birthOrder,
        );
    KinshipService svc(String family, Map<String, Person Function(Person)> e) {
      final snap = _snapshot(families[family] as YamlMap);
      return KinshipService(
        snap.copyWith(
          persons: [for (final p in snap.persons) e[p.id]?.call(p) ?? p],
        ),
      );
    }

    String calls(KinshipService s, String a, String b, Region r) =>
        _ok(s.address(a, b, r), '$a->$b $r').fromCallsTo;

    test('AC#1 K2 chiều ngược (cháu gọi lại) giữ đủ khả năng, cả hai miền', () {
      final s = svc('chu', {'chu': (p) => rebuild(p, dropOrder: true)});
      for (final region in Region.values) {
        final back = _ok(s.address('chu', 'c', region), 'chu->c $region');
        expect(back.fromCallsTo, 'cháu', reason: '$region');
        expect(back.toCallsFrom, 'bác/chú', reason: '$region');
        final backW = _ok(s.address('w', 'c', region), 'w->c $region');
        expect(backW.fromCallsTo, 'cháu', reason: '$region');
        expect(backW.toCallsFrom, 'bác/thím', reason: '$region');
      }
    });

    test('AC#2 K2 thiếu thứ sinh của cha (chú biết thứ): "bác/chú", miền Nam bỏ thứ', () {
      final s = svc('chu', {'f': (p) => rebuild(p, dropOrder: true)});
      for (final region in Region.values) {
        expect(calls(s, 'c', 'chu', region), 'bác/chú', reason: '$region');
        expect(calls(s, 'c', 'w', region), 'bác/thím', reason: '$region');
      }
    });

    test('AC#2 K2 thiếu cả thứ sinh lẫn giới tính: nêu bác, chú, cô; Nam không thứ', () {
      final s = svc('chu', {
        'chu': (p) => rebuild(p, dropOrder: true, gender: Gender.unknown),
      });
      for (final region in Region.values) {
        expect(calls(s, 'c', 'chu', region).split('/').toSet(), {
          'bác',
          'chú',
          'cô',
        }, reason: '$region');
      }
    });

    test(
      'AC#2 K2 biết thứ, thiếu giới tính: Bắc "chú/cô", Nam "chú/cô Năm"',
      () {
        final s = svc('chu', {
          'chu': (p) => rebuild(p, gender: Gender.unknown),
        });
        expect(calls(s, 'c', 'chu', Region.north), 'chú/cô');
        expect(calls(s, 'c', 'chu', Region.south), 'chú/cô Năm');
        expect(
          _ok(s.address('chu', 'c', Region.south), 'chu->c').toCallsFrom,
          'chú/cô Năm',
        );
      },
    );

    test(
      'AC#2 K2 anh của cha, thiếu giới tính: Bắc "bác/cô", Nam "bác/cô Năm"',
      () {
        // Cha f thành thứ 6 nên người thứ 4 là anh/chị của cha.
        final s = svc('chu', {
          'f': (p) => p.copyWith(birthOrder: 6),
          'chu': (p) => rebuild(p, gender: Gender.unknown),
        });
        expect(calls(s, 'c', 'chu', Region.north), 'bác/cô');
        expect(calls(s, 'c', 'chu', Region.south), 'bác/cô Năm');
      },
    );

    test(
      'AC#2 K2 bên ngoại thiếu giới tính: Bắc "cậu/dì", Nam "cậu/dì Út"',
      () {
        final s = svc('cau', {
          'cau': (p) => rebuild(p, gender: Gender.unknown),
        });
        expect(calls(s, 'c', 'cau', Region.north), 'cậu/dì');
        expect(calls(s, 'c', 'cau', Region.south), 'cậu/dì Út');
      },
    );

    test('AC#2 K2 thứ sinh không đổi cách gọi thì không ghép "/" (cậu, mợ, cô, dượng)', () {
      final cau = KinshipService(
        _snapshot(families['cau_khong_thu'] as YamlMap),
      );
      final co = svc('co', {'co': (p) => rebuild(p, dropOrder: true)});
      for (final region in Region.values) {
        expect(calls(cau, 'c', 'cau', region), 'cậu', reason: '$region');
        expect(calls(cau, 'c', 'w', region), 'mợ', reason: '$region');
        expect(calls(co, 'c', 'co', region), 'cô', reason: '$region');
      }
      expect(calls(co, 'c', 'h', Region.north), 'chú');
      expect(calls(co, 'c', 'h', Region.south), 'dượng');
    });
  });

  group('7.1 AC2: từ thân tộc miền Bắc theo nnds-228-2014 tr. 40', () {
    // Nguyễn Văn Khang, "Giao tiếp xưng hô tiếng Việt bằng từ thân tộc…", Ngôn ngữ & Đời sống
    // số 10 (228), 2014, tr. 40: "trên tôi có bố, mẹ, ông…, bà…, cụ…, kị"; "cùng đời với bố mẹ có
    // bác, chú, cô (đằng bố), cậu, gì (đằng mẹ)"; "bậc trên và bậc dưới, ví dụ: bác / chú";
    // "anh họ, chị họ, em họ"; "con dâu, con rể"; "cháu". Phần từ dùng để xưng hô cùng trang:
    // "Từ kị (trên cụ) và chắt (dưới cháu) không dùng để xưng hô mà gộp vào, cụ thể, thay vì
    // xưng hô bằng kị gộp vào cụ; chắt gộp vào cháu." Cây là của test, không lấy từ bài.
    const source = 'nnds-228-2014';
    Person p(String id, Gender g, {String? f, String? m, int? o}) => Person(
      id: id,
      fullName: id,
      gender: g,
      fatherId: f,
      motherId: m,
      birthOrder: o,
    );
    const male = Gender.male, female = Gender.female;
    final snap = sampleFamily().copyWith(
      persons: [
        p('ky', male),
        p('cu', female, f: 'ky'),
        p('ong', male, m: 'cu'),
        p('bac', male, f: 'ong', o: 1),
        p('bo', male, f: 'ong', o: 2),
        p('chu', male, f: 'ong', o: 3),
        p('co', female, f: 'ong', o: 4),
        p('anhHo', male, f: 'bac'),
        p('ongNgoai', male),
        p('me', female, f: 'ongNgoai', o: 1),
        p('cau', male, f: 'ongNgoai', o: 2),
        p('di', female, f: 'ongNgoai', o: 3),
        p('toi', male, f: 'bo', m: 'me'),
        p('vo', female),
      ],
      marriages: const [
        Marriage(id: 'm0', personAId: 'bo', personBId: 'me', orderIndex: 1),
        Marriage(id: 'm1', personAId: 'toi', personBId: 'vo', orderIndex: 1),
      ],
      deathDates: const [],
      dateSources: const [],
      recordings: const [],
    );
    final svc = KinshipService(snap);

    test('nguồn $source có trong sources.yaml, bậc B', () {
      final tiers = {
        for (final s
            in (loadYaml(File('../../content/sources.yaml').readAsStringSync())
                    as YamlMap)['sources']
                as YamlList)
          s['id'] as String: s['tier'] as String,
      };
      expect(tiers[source], 'B');
    });

    for (final (from, to, want) in [
      ('toi', 'bo', 'cha'),
      ('toi', 'ong', 'ông'),
      ('toi', 'ongNgoai', 'ông'),
      ('toi', 'cu', 'cụ'),
      ('toi', 'ky', 'cụ'), // kị gộp vào cụ khi xưng hô
      ('toi', 'bac', 'bác'),
      ('toi', 'chu', 'chú'),
      ('toi', 'co', 'cô'),
      ('toi', 'cau', 'cậu'),
      ('toi', 'di', 'dì'),
      ('toi', 'anhHo', 'anh họ'),
      ('vo', 'bo', 'bố'),
      ('bo', 'vo', 'con dâu'),
      ('bac', 'toi', 'cháu'),
    ]) {
      test('$from gọi $to là "$want"', () {
        expect(
          _ok(svc.address(from, to, Region.north), '$from->$to').fromCallsTo,
          want,
        );
      });
    }

    test(
      'miền Nam chưa có nguồn cho cụ, kỵ: giữ ông/bà, không dùng từ miền Bắc',
      () {
        expect(
          _ok(svc.address('toi', 'cu', Region.south), 'cu').fromCallsTo,
          'bà',
        );
        expect(
          _ok(svc.address('toi', 'ky', Region.south), 'ky').fromCallsTo,
          'ông',
        );
      },
    );
  });
}
