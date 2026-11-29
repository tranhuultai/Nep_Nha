// RED cho story 8.2 (MergeDetector). Chưa có mã: file lỗi biên dịch cho tới khi
// lib/src/export/merge_detector.dart được cài và export từ package:nepnha_core/nepnha_core.dart.
//
// API cần cài (Dev Notes: ADR-014, ADR-010):
//   enum MergeConfidence { sameId, probable }
//   final class MergeCandidate extends Equatable {
//     const MergeCandidate({required Person local, required Person incoming, required MergeConfidence confidence});
//   }
//   abstract final class MergeDetector {
//     static List<MergeCandidate> find(FamilySnapshot local, FamilySnapshot incoming);
//   }
// Không có lỗi nghiệp vụ nên trả List thẳng, không bọc Result (ADR-006 chỉ áp dụng khi có lỗi).
//
// Quy tắc test dựa trên (AC #1 chỉ nêu "họ tên đã chuẩn hóa, năm sinh, cha mẹ"; chi tiết là quy ước
// của QA, dev báo lại nếu muốn đổi):
//  - Cùng id -> sameId, luôn, kể cả khác tên/năm sinh (AC #2).
//  - Khác id: probable khi TextNormalizer.plain(fullName) bằng nhau VÀ
//      * cả hai có birthYear thì phải bằng nhau (khác năm sinh -> không trùng);
//      * thiếu birthYear ở một bên thì cần tên cha hoặc tên mẹ (chuẩn hóa, tra trong snapshot
//        của mỗi bên) cùng có ở hai bên và bằng nhau.
//    Hai bên cùng có tên cha mà khác nhau, hoặc tên mẹ mà khác nhau -> không trùng.
//  - isUnknownName == true: không bao giờ ghép theo tên (chỉ ghép theo id).
//  - Mỗi cặp (local, incoming) xuất hiện nhiều nhất một lần. Không đổi đầu vào (AC #3).
// Dữ liệu là hư cấu do test tự dựng, không phải nội dung phong tục.
import 'package:nepnha_core/nepnha_core.dart';
import 'package:test/test.dart';

FamilySnapshot _snap(List<Person> persons) => FamilySnapshot(
  household: const Household(id: 'H', name: 'Nhà', regionDefault: Region.north),
  persons: persons,
  marriages: const [],
  deathDates: const [],
  dateSources: const [],
  recordings: const [],
  familyRules: FamilyRules(
    householdId: 'H',
    tienThuongEnabled: false,
    reminderHour: 8,
    holidaysEnabled: const [],
  ),
  customRules: const [],
);

List<(String, String, MergeConfidence)> _pairs(List<MergeCandidate> r) => [
  for (final c in r) (c.local.id, c.incoming.id, c.confidence),
];

void main() {
  group('AC#2 trùng id', () {
    test('AC#2 TC01 cùng UUID là cùng người, dù khác tên và năm sinh', () {
      final local = _snap([
        const Person(id: 'u-1', fullName: 'Nguyễn Văn A', birthYear: 1950),
      ]);
      final incoming = _snap([
        const Person(id: 'u-1', fullName: 'Trần Thị B', birthYear: 1999),
      ]);
      expect(_pairs(MergeDetector.find(local, incoming)), [
        ('u-1', 'u-1', MergeConfidence.sameId),
      ]);
    });

    test('AC#2 TC02 cùng id với người chưa rõ tên vẫn là sameId', () {
      final local = _snap([
        const Person(id: 'u-2', fullName: '', isUnknownName: true),
      ]);
      final incoming = _snap([
        const Person(id: 'u-2', fullName: '', isUnknownName: true),
      ]);
      expect(_pairs(MergeDetector.find(local, incoming)), [
        ('u-2', 'u-2', MergeConfidence.sameId),
      ]);
    });
  });

  group('AC#1 nghi trùng theo tên, năm sinh, cha mẹ', () {
    test('AC#1 TC03 khác id, cùng tên và năm sinh -> probable', () {
      final local = _snap([
        const Person(id: 'a', fullName: 'Nguyễn Văn An', birthYear: 1950),
      ]);
      final incoming = _snap([
        const Person(id: 'b', fullName: 'Nguyễn Văn An', birthYear: 1950),
      ]);
      expect(_pairs(MergeDetector.find(local, incoming)), [
        ('a', 'b', MergeConfidence.probable),
      ]);
    });

    test('AC#1 TC04 tên so khớp sau chuẩn hóa (dấu, hoa thường, khoảng trắng, NFD)', () {
      final local = _snap([
        const Person(id: 'a', fullName: 'Nguyễn  Văn An', birthYear: 1950),
      ]);
      final incoming = _snap([
        // "Nguyễn" dạng tổ hợp NFD (e + U+0302 + U+0303), khác dạng dựng sẵn.
        const Person(id: 'b', fullName: ' NGUYỄN van an ', birthYear: 1950),
      ]);
      expect(_pairs(MergeDetector.find(local, incoming)), [
        ('a', 'b', MergeConfidence.probable),
      ]);
    });

    test('AC#1 TC05 cùng tên khác năm sinh -> không nghi trùng', () {
      final local = _snap([
        const Person(id: 'a', fullName: 'Lê Văn Bình', birthYear: 1950),
      ]);
      final incoming = _snap([
        const Person(id: 'b', fullName: 'Lê Văn Bình', birthYear: 1975),
      ]);
      expect(MergeDetector.find(local, incoming), isEmpty);
    });

    test('AC#1 TC06 khác tên cùng năm sinh -> không nghi trùng', () {
      final local = _snap([
        const Person(id: 'a', fullName: 'Lê Văn Bình', birthYear: 1950),
      ]);
      final incoming = _snap([
        const Person(id: 'b', fullName: 'Lê Văn Cường', birthYear: 1950),
      ]);
      expect(MergeDetector.find(local, incoming), isEmpty);
    });

    test('AC#1 TC07 thiếu năm sinh, cha cùng tên -> probable', () {
      final local = _snap([
        const Person(id: 'f1', fullName: 'Phạm Văn Cha'),
        const Person(id: 'a', fullName: 'Phạm Văn Con', fatherId: 'f1'),
      ]);
      final incoming = _snap([
        const Person(id: 'f9', fullName: 'pham van cha'),
        const Person(id: 'b', fullName: 'Phạm Văn Con', fatherId: 'f9'),
      ]);
      final r = _pairs(MergeDetector.find(local, incoming));
      expect(r, contains(('a', 'b', MergeConfidence.probable)));
    });

    test(
      'AC#1 TC08 thiếu năm sinh, không có thông tin cha mẹ -> không nghi trùng',
      () {
        final local = _snap([const Person(id: 'a', fullName: 'Phạm Văn Con')]);
        final incoming = _snap([
          const Person(id: 'b', fullName: 'Phạm Văn Con'),
        ]);
        expect(MergeDetector.find(local, incoming), isEmpty);
      },
    );

    test('AC#1 TC09 cùng tên, cùng năm sinh nhưng cha khác tên -> không nghi trùng', () {
      final local = _snap([
        const Person(id: 'f1', fullName: 'Hồ Văn Một'),
        const Person(
          id: 'a',
          fullName: 'Hồ Văn Con',
          birthYear: 1980,
          fatherId: 'f1',
        ),
      ]);
      final incoming = _snap([
        const Person(id: 'f2', fullName: 'Hồ Văn Hai'),
        const Person(
          id: 'b',
          fullName: 'Hồ Văn Con',
          birthYear: 1980,
          fatherId: 'f2',
        ),
      ]);
      final r = _pairs(MergeDetector.find(local, incoming));
      expect(r.where((p) => p.$1 == 'a' && p.$2 == 'b'), isEmpty);
    });

    test('AC#1 TC10 mẹ khác tên cũng loại trừ', () {
      final local = _snap([
        const Person(id: 'm1', fullName: 'Vũ Thị Một'),
        const Person(
          id: 'a',
          fullName: 'Vũ Văn Con',
          birthYear: 1980,
          motherId: 'm1',
        ),
      ]);
      final incoming = _snap([
        const Person(id: 'm2', fullName: 'Vũ Thị Hai'),
        const Person(
          id: 'b',
          fullName: 'Vũ Văn Con',
          birthYear: 1980,
          motherId: 'm2',
        ),
      ]);
      final r = _pairs(MergeDetector.find(local, incoming));
      expect(r.where((p) => p.$1 == 'a' && p.$2 == 'b'), isEmpty);
    });

    test('AC#1 TC11 người chưa rõ tên không ghép theo tên', () {
      final local = _snap([
        const Person(
          id: 'a',
          fullName: '',
          isUnknownName: true,
          birthYear: 1940,
        ),
      ]);
      final incoming = _snap([
        const Person(
          id: 'b',
          fullName: '',
          isUnknownName: true,
          birthYear: 1940,
        ),
      ]);
      expect(MergeDetector.find(local, incoming), isEmpty);
    });

    test('AC#1 TC12 snapshot rỗng -> danh sách rỗng', () {
      expect(MergeDetector.find(_snap([]), _snap([])), isEmpty);
    });

    test(
      'AC#1 TC13 nhiều cặp: mỗi cặp một lần, cặp sameId và probable cùng có',
      () {
        final local = _snap([
          const Person(id: 'x', fullName: 'Đỗ Văn X', birthYear: 1960),
          const Person(id: 'y', fullName: 'Đỗ Văn Y', birthYear: 1962),
        ]);
        final incoming = _snap([
          const Person(id: 'x', fullName: 'Đỗ Văn X', birthYear: 1960),
          const Person(id: 'y2', fullName: 'Đỗ Văn Y', birthYear: 1962),
          const Person(id: 'z', fullName: 'Đỗ Văn Z', birthYear: 1970),
        ]);
        final r = _pairs(MergeDetector.find(local, incoming));
        expect(r, hasLength(2));
        expect(
          r,
          containsAll([
            ('x', 'x', MergeConfidence.sameId),
            ('y', 'y2', MergeConfidence.probable),
          ]),
        );
      },
    );
  });

  group('AC#3 không tự gộp', () {
    test('AC#3 TC14 find không đổi hai snapshot đầu vào', () {
      final local = _snap([
        const Person(id: 'a', fullName: 'Ngô Văn D', birthYear: 1950),
      ]);
      final incoming = _snap([
        const Person(id: 'b', fullName: 'Ngô Văn D', birthYear: 1950),
        const Person(id: 'a', fullName: 'Ngô Văn D', birthYear: 1950),
      ]);
      final localBefore = _snap(List.of(local.persons));
      final incomingBefore = _snap(List.of(incoming.persons));
      MergeDetector.find(local, incoming);
      expect(local, localBefore);
      expect(incoming, incomingBefore);
    });

    test(
      'AC#3 TC15 kết quả chỉ là đề xuất: giữ nguyên cả hai bản ghi của cặp',
      () {
        const l = Person(
          id: 'a',
          fullName: 'Ngô Văn D',
          birthYear: 1950,
          hometown: 'Quê L',
        );
        const i = Person(
          id: 'b',
          fullName: 'Ngô Văn D',
          birthYear: 1950,
          hometown: 'Quê I',
        );
        final r = MergeDetector.find(_snap([l]), _snap([i]));
        expect(r, hasLength(1));
        expect(r.single.local, l);
        expect(r.single.incoming, i);
      },
    );

    test('AC#3 TC16 gọi lặp lại cho cùng kết quả (không có trạng thái ẩn)', () {
      final local = _snap([
        const Person(id: 'a', fullName: 'Ngô Văn D', birthYear: 1950),
      ]);
      final incoming = _snap([
        const Person(id: 'b', fullName: 'Ngô Văn D', birthYear: 1950),
      ]);
      expect(
        MergeDetector.find(local, incoming),
        MergeDetector.find(local, incoming),
      );
    });
  });
}
