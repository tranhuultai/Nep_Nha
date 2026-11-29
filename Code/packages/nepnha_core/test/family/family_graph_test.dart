// Story 2.5 (RED): FamilyGraph, planAddRelative.
// Nguồn: story 2.5 (AC1-4, Testing); ThuyetMinhChiTiet_2 §4.6.1 và TC07 (Bảng 5.x: "Gia phả chưa có bố của
// người dùng; thêm nhanh ông nội; tạo bố chưa rõ tên; ông nội ở đúng đời +2").
//
// Quy ước (chốt trong báo cáo RED, dev phải theo):
// - generation: số nguyên so với người is_self; tổ tiên DƯƠNG (bố +1, ông +2), con cháu ÂM, cùng đời 0.
//   Vợ/chồng cùng đời với người kia. Không có is_self: generation == null cho mọi người.
// - Bảng đời của gia phả mẫu tính tay từ cây trong lib/testing/sample_family.dart (An là is_self).
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';
import 'package:test/test.dart';

/// Đời mong đợi (An = 0). Suy từ liên kết fatherId/motherId và Marriage của sample_family.dart:
/// Lộc, bà cố: +3; Khang, Hòa, Mai, Phúc, Sen, Định: +2;
/// Minh, Lan, Hạnh, Tùng, Nam, Thu, Quang, Yến, Bảo: +1; An, Bình, Cường, Dung, Duy, Khôi, Ngọc, Phong: 0.
final _expectedGeneration = <String, int>{
  locId: 3,
  baCoId: 3,
  khangId: 2,
  hoaId: 2,
  maiId: 2,
  phucId: 2,
  senId: 2,
  dinhId: 2,
  minhId: 1,
  lanId: 1,
  hanhId: 1,
  tungId: 1,
  namId: 1,
  thuId: 1,
  quangId: 1,
  yenId: 1,
  baoId: 1,
  anId: 0,
  binhId: 0,
  cuongId: 0,
  dungId: 0,
  duyId: 0,
  khoiId: 0,
  ngocId: 0,
  phongId: 0,
};

FamilySnapshot _withPersons(
  FamilySnapshot s,
  List<Person> persons, {
  List<DeathDate>? deaths,
  List<Marriage>? marriages,
}) => s.copyWith(
  persons: persons,
  deathDates: deaths ?? s.deathDates,
  marriages: marriages ?? s.marriages,
);

/// TC07: gia phả mẫu nhưng An (is_self) chưa có bố (Minh vẫn tồn tại, không nối với An).
FamilySnapshot _anWithoutFather() {
  final s = sampleFamily();
  final persons = [
    for (final p in s.persons)
      if (p.id == anId)
        Person(
          id: anId,
          fullName: p.fullName,
          gender: p.gender,
          motherId: lanId,
          birthOrder: 1,
          birthYear: 1990,
          isSelf: true,
        )
      else
        p,
  ];
  return _withPersons(s, persons);
}

/// Áp kế hoạch vào snapshot để dựng lại đồ thị (kiểm tra bằng kết quả, không bằng chi tiết cài đặt).
FamilySnapshot _apply(FamilySnapshot s, AddRelativePlan plan) {
  final updated = {for (final p in plan.update) p.id: p};
  return s.copyWith(
    persons: [for (final p in s.persons) updated[p.id] ?? p, ...plan.create],
    marriages: [...s.marriages, ...plan.marriages],
  );
}

int _n = 0;
String _newId() => 'new-${_n++}';

/// 200 người sinh tại chỗ: cây nhị phân, người i có cha là (i-1)~/2; người 199 là is_self.
FamilySnapshot _generated200() {
  final s = sampleFamily();
  final persons = [
    for (var i = 0; i < 200; i++)
      Person(
        id: 'gen-$i',
        fullName: 'Người $i',
        gender: i.isEven ? Gender.female : Gender.male,
        fatherId: i == 0 ? null : 'gen-${(i - 1) ~/ 2}',
        isLiving: i > 20,
        isSelf: i == 199,
      ),
  ];
  return _withPersons(s, persons, deaths: const [], marriages: const []);
}

void main() {
  group('AC#1 FamilyGraph.build: đời và nhánh', () {
    final graph = FamilyGraph.build(sampleFamily());

    test('AC#1 dựng đủ 25 nút, không có lỗi dữ liệu', () {
      expect(graph.nodes, hasLength(25));
      expect(graph.issues, isEmpty);
    });

    test(
      'AC#1 đời của từng người khớp bảng mong đợi (gia phả mẫu 25 người)',
      () {
        for (final e in _expectedGeneration.entries) {
          expect(
            graph.node(e.key)?.generation,
            e.value,
            reason: 'đời của ${e.key}',
          );
        }
      },
    );

    test('AC#1 người dùng (is_self) đời 0 và selfId trỏ đúng An', () {
      expect(graph.selfId, anId);
      expect(graph.node(anId)!.generation, 0);
      expect(graph.node(anId)!.person.isSelf, isTrue);
    });

    test('AC#1 node(id) với id lạ trả null', () {
      expect(graph.node('khong-co'), isNull);
    });

    test(
      'AC#1 nhánh: con cháu của Khang cùng nhánh, kể cả dâu rể và con qua mẹ',
      () {
        final b = graph.node(khangId)!.branch;
        for (final id in [
          hoaId, // vợ vào nhà
          minhId, lanId, anId, binhId, cuongId,
          hanhId, tungId, dungId, duyId, // Tùng là rể, Dung/Duy theo mẹ Hạnh
          namId, khoiId, // Khôi chỉ có cha
        ]) {
          expect(graph.node(id)!.branch, b, reason: id);
        }
      },
    );

    test(
      'AC#1 nhánh: con cháu của Phúc cùng nhánh, khác nhánh Khang và Mai',
      () {
        final b = graph.node(phucId)!.branch;
        for (final id in [senId, quangId, yenId, baoId, ngocId, phongId]) {
          expect(graph.node(id)!.branch, b, reason: id);
        }
        expect(b, isNot(graph.node(khangId)!.branch));
        expect(b, isNot(graph.node(maiId)!.branch));
      },
    );

    test(
      'AC#1 nhánh: Mai, chồng Định và con Thu cùng nhánh, khác nhánh Khang',
      () {
        final b = graph.node(maiId)!.branch;
        expect(graph.node(dinhId)!.branch, b);
        expect(graph.node(thuId)!.branch, b);
        expect(b, isNot(graph.node(khangId)!.branch));
      },
    );

    test(
      'AC#1 không có is_self: build không lỗi, generation null cho mọi người',
      () {
        final s = sampleFamily();
        final noSelf = _withPersons(s, [
          for (final p in s.persons) p.copyWith(isSelf: false),
        ]);
        final g = FamilyGraph.build(noSelf);
        expect(g.selfId, isNull);
        expect(g.nodes.every((n) => n.generation == null), isTrue);
      },
    );
  });

  group('AC#3 needsInfo', () {
    final graph = FamilyGraph.build(sampleFamily());

    test('AC#3 người mất thiếu ngày mất âm lịch (chỉ có năm ước) bị đánh needsInfo', () {
      // Lộc: có quê Nam Định nhưng DeathDate chỉ có estimatedYear.
      expect(graph.node(locId)!.needsInfo, isTrue);
    });

    test(
      'AC#3 người mất có ngày âm nhưng thiếu quê quán bị đánh needsInfo',
      () {
        expect(sampleFamily().personById(khangId)!.hometown, isNull);
        expect(graph.node(khangId)!.needsInfo, isTrue);
        expect(graph.node(maiId)!.needsInfo, isTrue);
      },
    );

    test('AC#3 người chưa rõ tên và cờ needsInfo đã lưu được giữ', () {
      expect(graph.node(baCoId)!.needsInfo, isTrue);
      expect(graph.node(khoiId)!.needsInfo, isTrue);
    });

    test(
      'AC#3 người mất đủ ngày mất âm lịch và quê quán thì KHÔNG needsInfo',
      () {
        final s = sampleFamily();
        final persons = [
          for (final p in s.persons)
            if (p.id == khangId) p.copyWith(hometown: 'Nam Định') else p,
        ];
        final g = FamilyGraph.build(_withPersons(s, persons));
        expect(g.node(khangId)!.needsInfo, isFalse);
      },
    );

    test('AC#3 người mất chỉ có ngày dương, đủ quê quán, vẫn needsInfo', () {
      final s = sampleFamily();
      final persons = [
        for (final p in s.persons)
          if (p.id == phucId) p.copyWith(hometown: 'Sài Gòn') else p,
      ];
      final g = FamilyGraph.build(_withPersons(s, persons));
      // Phúc chỉ có solarDate 1972-03-10, chưa có lunarDate.
      expect(g.node(phucId)!.needsInfo, isTrue);
    });

    test('AC#3 quê quán rỗng ("") tính là thiếu', () {
      final s = sampleFamily();
      final persons = [
        for (final p in s.persons)
          if (p.id == khangId) p.copyWith(hometown: '') else p,
      ];
      final g = FamilyGraph.build(_withPersons(s, persons));
      expect(g.node(khangId)!.needsInfo, isTrue);
    });
  });

  group('AC#2 planAddRelative', () {
    setUp(() => _n = 0);

    test('AC#2 TC07 thêm "ông nội" khi chưa có bố: tạo bố chưa rõ tên và ông nội ở đời +2', () {
      final s = _anWithoutFather();
      final plan = FamilyGraph.build(s).planAddRelative(anId, [
        RelativeStep.father,
        RelativeStep.father,
      ], newId: _newId).valueOrFail();

      expect(plan.create, hasLength(2));
      final father = plan.create[0];
      final grandfather = plan.create[1];
      expect(father.isUnknownName, isTrue);
      expect(father.fullName, isEmpty);
      expect(father.needsInfo, isTrue);
      expect(father.gender, Gender.male);
      expect(grandfather.gender, Gender.male);
      expect(plan.targetId, grandfather.id);

      // Quan hệ cha-con nối đúng qua người trung gian.
      expect(father.fatherId, grandfather.id);
      final anUpdated = plan.update.singleWhere((p) => p.id == anId);
      expect(anUpdated.fatherId, father.id);
      expect(anUpdated.motherId, lanId, reason: 'giữ nguyên mẹ');

      // Dựng lại đồ thị: bố đời +1, ông nội đời +2.
      final g = FamilyGraph.build(_apply(s, plan));
      expect(g.issues, isEmpty);
      expect(g.node(father.id)!.generation, 1);
      expect(g.node(grandfather.id)!.generation, 2);
      expect(g.node(anId)!.generation, 0);
    });

    test('AC#2 TC07 id mới không trùng id đã có và không trùng nhau', () {
      final s = _anWithoutFather();
      final plan = FamilyGraph.build(s).planAddRelative(anId, [
        RelativeStep.father,
        RelativeStep.father,
      ], newId: _newId).valueOrFail();
      final existing = s.persons.map((p) => p.id).toSet();
      final ids = plan.create.map((p) => p.id).toList();
      expect(ids.toSet(), hasLength(ids.length));
      expect(ids.any(existing.contains), isFalse);
    });

    test(
      'AC#2 đã có bố và ông nội: không tạo ai, targetId là người có sẵn',
      () {
        final plan = FamilyGraph.build(sampleFamily()).planAddRelative(anId, [
          RelativeStep.father,
          RelativeStep.father,
        ], newId: _newId).valueOrFail();
        expect(plan.create, isEmpty);
        expect(plan.update, isEmpty);
        expect(plan.targetId, khangId);
      },
    );

    // Sửa test (QA): path 2 bước chỉ tới Khang (đã là ông nội); cần 3 bước để thành 'cụ' (đời +3).
    test('AC#2 đã có bố và ông nhưng chưa có cụ: path 3 bước chỉ tạo cụ, nối vào Khang có sẵn', () {
      final s = sampleFamily();
      // Bỏ cha mẹ của Khang để Khang chưa có bố.
      final persons = [
        for (final p in s.persons)
          if (p.id == khangId)
            Person(
              id: khangId,
              fullName: p.fullName,
              gender: p.gender,
              isLiving: false,
            )
          else
            p,
      ];
      final base = _withPersons(s, persons);
      final plan = FamilyGraph.build(base).planAddRelative(anId, [
        RelativeStep.father,
        RelativeStep.father,
        RelativeStep.father,
      ], newId: _newId).valueOrFail();
      expect(plan.create, hasLength(1));
      expect(plan.create.single.gender, Gender.male);
      expect(plan.update.single.id, khangId);
      expect(plan.update.single.fatherId, plan.create.single.id);
      expect(
        FamilyGraph.build(_apply(base, plan)).node(plan.targetId)!.generation,
        3,
      );
    });

    test(
      'AC#2 thêm "bà ngoại" (mẹ của mẹ): Lan chưa có mẹ, tạo 1 người nữ đời +2',
      () {
        final s = sampleFamily();
        final plan = FamilyGraph.build(s).planAddRelative(anId, [
          RelativeStep.mother,
          RelativeStep.mother,
        ], newId: _newId).valueOrFail();
        expect(plan.create, hasLength(1));
        expect(plan.create.single.gender, Gender.female);
        expect(plan.update.single.id, lanId);
        expect(plan.update.single.motherId, plan.create.single.id);
        final g = FamilyGraph.build(_apply(s, plan));
        expect(g.node(plan.targetId)!.generation, 2);
      },
    );

    test('AC#2 thêm "cháu" (con của con): tạo người con trung gian và cháu ở đời -2', () {
      final s = sampleFamily();
      final plan = FamilyGraph.build(s).planAddRelative(anId, [
        RelativeStep.child,
        RelativeStep.child,
      ], newId: _newId).valueOrFail();
      expect(plan.create, hasLength(2));
      final child = plan.create[0];
      final grandchild = plan.create[1];
      expect(child.isUnknownName, isTrue);
      expect(child.fatherId, anId, reason: 'An là nam nên là cha');
      expect(
        {grandchild.fatherId, grandchild.motherId}.contains(child.id),
        isTrue,
      );
      expect(plan.targetId, grandchild.id);
      final g = FamilyGraph.build(_apply(s, plan));
      expect(g.issues, isEmpty);
      expect(g.node(child.id)!.generation, -1);
      expect(g.node(grandchild.id)!.generation, -2);
    });

    test('AC#2 thêm con cho người nữ: mẹ là người đó', () {
      final plan = FamilyGraph.build(sampleFamily())
          .planAddRelative(lanId, [RelativeStep.child], newId: _newId)
          .valueOrFail();
      expect(plan.create.single.motherId, lanId);
      expect(plan.create.single.fatherId, isNull);
    });

    test('AC#2 thêm vợ/chồng: tạo người và một Marriage nối hai người', () {
      final s = sampleFamily();
      final plan = FamilyGraph.build(s)
          .planAddRelative(anId, [RelativeStep.spouse], newId: _newId)
          .valueOrFail();
      expect(plan.create, hasLength(1));
      expect(plan.marriages, hasLength(1));
      expect(
        {plan.marriages.single.personAId, plan.marriages.single.personBId},
        {anId, plan.create.single.id},
      );
      expect(plan.marriages.single.orderIndex, 1);
      final g = FamilyGraph.build(_apply(s, plan));
      expect(g.node(plan.targetId)!.generation, 0);
    });

    test('AC#2 fromId không tồn tại: trả Err (không ném exception)', () {
      final r = FamilyGraph.build(sampleFamily())
          .planAddRelative('khong-co', [RelativeStep.father], newId: _newId);
      expect(r, isA<Err<AddRelativePlan>>());
    });

    test('AC#2 kế hoạch không sửa snapshot gốc', () {
      final s = _anWithoutFather();
      final before = s.persons.length;
      FamilyGraph.build(s).planAddRelative(anId, [
        RelativeStep.father,
        RelativeStep.father,
      ], newId: _newId);
      expect(s.persons, hasLength(before));
      expect(s.personById(anId)!.fatherId, isNull);
    });
  });

  group('Ca biên: dữ liệu lỗi (Testing: vòng lặp, cha là chính mình)', () {
    test('AC#1 cha là chính mình: bỏ qua liên kết đó và báo selfParent', () {
      final s = sampleFamily();
      final persons = [
        for (final p in s.persons)
          if (p.id == namId) p.copyWith(fatherId: namId) else p,
      ];
      final g = FamilyGraph.build(_withPersons(s, persons));
      final issue = g.issues.singleWhere((i) => i.personId == namId);
      expect(issue.kind, FamilyIssueKind.selfParent);
      expect(g.node(namId), isNotNull);
      expect(
        g.node(namId)!.generation,
        isNotNull,
        reason: 'Nam vẫn nối qua mẹ Hòa',
      );
      expect(g.nodes, hasLength(25));
    });

    test(
      'AC#1 vòng cha-con (A cha của B, B cha của A): kết thúc và báo cycle',
      () {
        final s = sampleFamily();
        final persons = [
          ...s.persons,
          const Person(id: 'x-a', fullName: 'A', fatherId: 'x-b'),
          const Person(id: 'x-b', fullName: 'B', fatherId: 'x-a'),
        ];
        final g = FamilyGraph.build(_withPersons(s, persons));
        expect(
          g.issues.where((i) => i.kind == FamilyIssueKind.cycle),
          isNotEmpty,
        );
        expect(g.node('x-a'), isNotNull);
        expect(g.node('x-b'), isNotNull);
        // Phần còn lại của gia phả không bị ảnh hưởng.
        expect(g.node(anId)!.generation, 0);
        expect(g.node(locId)!.generation, 3);
      },
    );

    test(
      'AC#1 fatherId trỏ tới người không có trong snapshot: báo danglingParent',
      () {
        final s = sampleFamily();
        final persons = [
          for (final p in s.persons)
            if (p.id == namId) p.copyWith(fatherId: 'khong-co') else p,
        ];
        final g = FamilyGraph.build(_withPersons(s, persons));
        expect(
          g.issues.map((i) => i.kind),
          contains(FamilyIssueKind.danglingParent),
        );
        expect(g.nodes, hasLength(25));
      },
    );
  });

  group('AC#4 hiệu năng (NFR-007)', () {
    test('AC#4 dựng đồ thị 200 người trong < 50 ms (trung vị 11 lần, sau khởi động)', () {
      final s = _generated200();
      expect(s.persons, hasLength(200));
      // Khởi động: để JIT/cache ổn định trước khi đo.
      for (var i = 0; i < 30; i++) {
        FamilyGraph.build(s);
      }
      final micros = <int>[];
      for (var i = 0; i < 11; i++) {
        final sw = Stopwatch()..start();
        final g = FamilyGraph.build(s);
        sw.stop();
        expect(g.nodes, hasLength(200));
        micros.add(sw.elapsedMicroseconds);
      }
      micros.sort();
      final median = micros[micros.length ~/ 2];
      expect(median, lessThan(50 * 1000), reason: 'trung vị ${median}us');
    });

    test('AC#4 đồ thị 200 người tính đúng đời (người 199 là is_self, người 0 là gốc)', () {
      final g = FamilyGraph.build(_generated200());
      // Người 199: 199 -> 99 -> 49 -> 24 -> 11 -> 5 -> 2 -> 0: 7 bước lên tới gốc.
      expect(g.node('gen-0')!.generation, 7);
      expect(g.node('gen-199')!.generation, 0);
    });
  });
}

extension on Result<AddRelativePlan> {
  AddRelativePlan valueOrFail() => switch (this) {
    Ok<AddRelativePlan>(:final value) => value,
    Err<AddRelativePlan>(:final failure) => throw TestFailure('Err: $failure'),
  };
}
