import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';
import 'package:test/test.dart';

final _uuidV4 = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
);

int generationOf(FamilySnapshot s, String id) {
  final p = s.personById(id)!;
  final parents = [p.fatherId, p.motherId].whereType<String>();
  return parents.isEmpty
      ? 1
      : 1 +
            parents
                .map((x) => generationOf(s, x))
                .reduce((a, b) => a > b ? a : b);
}

void main() {
  final s = sampleFamily();

  test('gia phả mẫu có 25 người, 4 đời', () {
    expect(s.persons.length, 25);
    final gens = {for (final p in s.persons) generationOf(s, p.id)};
    expect(gens, {1, 2, 3, 4});
  });

  test('mọi id là UUID v4 dạng chuỗi và không trùng (ADR-007)', () {
    final ids = [
      s.household.id,
      ...s.persons.map((p) => p.id),
      ...s.marriages.map((m) => m.id),
      ...s.dateSources.map((d) => d.id),
      ...s.recordings.map((r) => r.id),
      ...s.customRules.map((c) => c.id),
    ];
    expect(ids.every(_uuidV4.hasMatch), isTrue);
    expect(ids.toSet().length, ids.length);
  });

  test('mọi tham chiếu (cha mẹ, hôn nhân, ngày mất, nguồn, ghi âm) trỏ tới người có thật', () {
    final known = s.persons.map((p) => p.id).toSet();
    for (final p in s.persons) {
      for (final parent in [p.fatherId, p.motherId].whereType<String>()) {
        expect(known, contains(parent), reason: p.fullName);
      }
    }
    for (final m in s.marriages) {
      expect(known, containsAll([m.personAId, m.personBId]));
    }
    expect(s.deathDates.every((d) => known.contains(d.personId)), isTrue);
    expect(s.dateSources.every((d) => known.contains(d.personId)), isTrue);
    expect(
      s.recordings.every(
        (r) => known.contains(r.tellerId) && known.contains(r.subjectId),
      ),
      isTrue,
    );
    expect(s.familyRules.householdId, s.household.id);
  });

  test(
    'chỉ người đã mất mới có ngày mất; người còn sống không có ngày mất',
    () {
      final dead = s.persons.where((p) => !p.isLiving).map((p) => p.id).toSet();
      expect(s.deathDates.map((d) => d.personId).toSet(), dead);
    },
  );

  test('có đủ ca biên cho các story sau', () {
    expect(
      s.persons.where((p) => p.isSelf).length,
      1,
      reason: 'đúng một người là "tôi"',
    );
    expect(
      s.persons.any((p) => p.isUnknownName),
      isTrue,
      reason: 'người chưa rõ tên',
    );
    expect(
      s.deathDates.any((d) => d.lunarDate?.isLeap ?? false),
      isTrue,
      reason: 'mất trong tháng nhuận (BR-06)',
    );
    expect(
      s.deathDates.any(
        (d) => d.status == DateStatus.estimated && d.estimatedYear != null,
      ),
      isTrue,
    );
    expect(s.deathDates.any((d) => d.status == DateStatus.variant), isTrue);
    expect(
      s.deathDates.any(
        (d) =>
            d.status == DateStatus.needsConfirmation &&
            d.region == Region.south,
      ),
      isTrue,
      reason: 'mất 1968–1975 ở miền Nam, cần đổi theo Bảng 2.3',
    );
    expect(
      s.persons.where((p) => p.fatherId != null && p.motherId == null),
      isNotEmpty,
      reason: 'thiếu mẹ',
    );
  });

  test('nhân vật hư cấu của mục 5.1.4 thuyết minh có mặt', () {
    final names = s.persons.map((p) => p.fullName).join('|');
    expect(names, allOf(contains('Lộc'), contains('Khang'), contains('Hòa')));
  });
}
