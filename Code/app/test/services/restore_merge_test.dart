// Story 9.1 recovery safety · RED (06/12) · (g) planRestore thuần.
// Chính sách chủ dự án: P1 không mất ghi âm/ảnh hiện có; P2 đếm số lượng bị ảnh hưởng.
// Giao diện GREEN (lib/services/restore_merge.dart):
//   final class RestorePlan { merged, keptRecordings, keptPhotos, atRiskRecordings, atRiskPhotos }
//   RestorePlan planRestore(FamilySnapshot current, FamilySnapshot restored)
// Quy tắc: merged = restored; recordings = restored ∪ (current có CẢ tellerId và subjectId ∈ restored.persons),
// trùng id → bản hiện tại thắng; person trùng id mà current.photoPath != null → merged dùng photoPath current.
// Test đỏ vì thiếu restore_merge.dart (lỗi biên dịch URI) cho tới khi developer cài đặt.
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/data/stores/family_integrity.dart';
import 'package:nepnha/services/restore_merge.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

const _r1 = '10000000-0000-4000-8000-0000000000a1';
const _r2 = '10000000-0000-4000-8000-0000000000a2';
const _r3 = '10000000-0000-4000-8000-0000000000a3';
const _r4 = '10000000-0000-4000-8000-0000000000a4';
const _xId = '20000000-0000-4000-8000-000000000001';
const _yId = '20000000-0000-4000-8000-000000000002';

Recording _rec(
  String id, {
  String teller = hoaId,
  String subject = khangId,
  String? path,
  int seconds = 60,
}) => Recording(
  id: id,
  tellerId: teller,
  subjectId: subject,
  filePath: path ?? 'media/$id.m4a',
  consentRecorded: true,
  durationSeconds: seconds,
  createdAt: DateTime.utc(2026, 12, 1, 8),
);

Person _newPerson(String id, {String? photo}) =>
    Person(id: id, fullName: 'Người mới $id', photoPath: photo);

FamilySnapshot _base() => sampleFamily().copyWith(recordings: const []);

FamilySnapshot _withPhoto(FamilySnapshot s, String personId, String path) =>
    s.copyWith(
      persons: [
        for (final p in s.persons)
          p.id == personId ? p.copyWith(photoPath: path) : p,
      ],
    );

void main() {
  test('Hai gia đình trùng ID người: giữ liên kết cũ bằng cách chặn restore', () {
    final current = _withPhoto(_base(), khangId, 'media/local.jpg');
    final other = _base().copyWith(household: current.household.copyWith(id: _xId));
    final plan = planRestore(current, other);
    expect(plan.wouldLoseLinks, isTrue);
    expect(plan.atRiskPhotos, 1);
    expect(plan.merged.personById(khangId)!.photoPath, isNot('media/local.jpg'));
  });
  group('(g) planRestore: ghi âm', () {
    test('AC#g1 current rỗng → merged == restored, mọi bộ đếm = 0', () {
      final restored = _base().copyWith(recordings: [_rec(_r1)]);
      final plan = planRestore(_base(), restored);
      expect(plan.merged, restored);
      expect(plan.keptRecordings, 0);
      expect(plan.keptPhotos, 0);
      expect(plan.atRiskRecordings, 0);
      expect(plan.atRiskPhotos, 0);
    });

    test('AC#g2 hợp nhất: restored {R1}, current {R1,R2} → merged có cả R1, R2; kept = 2', () {
      final restored = _base().copyWith(recordings: [_rec(_r1)]);
      final current = _base().copyWith(recordings: [_rec(_r1), _rec(_r2)]);
      final plan = planRestore(current, restored);
      expect(plan.merged.recordings.map((r) => r.id).toSet(), {_r1, _r2});
      expect(plan.merged.recordings, hasLength(2), reason: 'không nhân đôi R1');
      expect(plan.keptRecordings, 2);
      expect(plan.atRiskRecordings, 0);
    });

    test('AC#g3 trùng id → bản hiện tại thắng, giữ nguyên filePath hiện tại', () {
      final restored = _base().copyWith(
        recordings: [_rec(_r1, path: 'media/ban-sao-luu.m4a', seconds: 10)],
      );
      final current = _base().copyWith(
        recordings: [_rec(_r1, path: 'media/hien-tai.m4a', seconds: 99)],
      );
      final plan = planRestore(current, restored);
      final r = plan.merged.recordings.single;
      expect(r.id, _r1);
      expect(r.filePath, 'media/hien-tai.m4a');
      expect(r.durationSeconds, 99);
      expect(plan.keptRecordings, 1);
    });

    test('AC#g4 ghi âm chỉ có ở bản sao lưu vẫn nằm trong merged (restored ⊆ merged)', () {
      final restored = _base().copyWith(recordings: [_rec(_r1), _rec(_r3)]);
      final current = _base().copyWith(recordings: [_rec(_r2)]);
      final plan = planRestore(current, restored);
      expect(plan.merged.recordings.map((r) => r.id).toSet(), {_r1, _r2, _r3});
      expect(plan.keptRecordings, 1, reason: 'chỉ đếm ghi âm HIỆN TẠI được giữ');
    });

    test('AC#g5 teller không có trong restored → dòng bị bỏ, atRisk=1, tệp không bị đòi xóa', () {
      final restored = _base();
      final current = _base().copyWith(
        persons: [..._base().persons, _newPerson(_xId)],
        recordings: [_rec(_r1, teller: _xId)],
      );
      final plan = planRestore(current, restored);
      expect(plan.merged.recordings, isEmpty);
      expect(plan.atRiskRecordings, 1);
      expect(plan.keptRecordings, 0);
    });

    test('AC#g6 subject không có trong restored (teller có) → bị bỏ, atRisk=1', () {
      final restored = _base();
      final current = _base().copyWith(
        persons: [..._base().persons, _newPerson(_xId)],
        recordings: [_rec(_r1, subject: _xId)],
      );
      final plan = planRestore(current, restored);
      expect(plan.merged.recordings, isEmpty);
      expect(plan.atRiskRecordings, 1);
    });

    test('AC#g7 cả teller lẫn subject vắng → tính MỘT lần (không đếm đôi)', () {
      final restored = _base();
      final current = _base().copyWith(
        persons: [..._base().persons, _newPerson(_xId), _newPerson(_yId)],
        recordings: [_rec(_r1, teller: _xId, subject: _yId)],
      );
      expect(planRestore(current, restored).atRiskRecordings, 1);
    });

    test('AC#g8 trộn: R1 giữ, R2 (teller mới) at-risk, R3 (subject mới) at-risk, R4 giữ', () {
      final restored = _base();
      final current = _base().copyWith(
        persons: [..._base().persons, _newPerson(_xId)],
        recordings: [
          _rec(_r1),
          _rec(_r2, teller: _xId),
          _rec(_r3, subject: _xId),
          _rec(_r4, teller: khangId, subject: hoaId),
        ],
      );
      final plan = planRestore(current, restored);
      expect(plan.merged.recordings.map((r) => r.id).toSet(), {_r1, _r4});
      expect(plan.keptRecordings, 2);
      expect(plan.atRiskRecordings, 2);
    });
  });

  group('(g) planRestore: ảnh', () {
    test('AC#g9 cùng người, current có ảnh → merged dùng ảnh current; keptPhotos=1', () {
      final restored = _withPhoto(_base(), khangId, 'media/anh-cu.jpg');
      final current = _withPhoto(_base(), khangId, 'media/anh-moi.jpg');
      final plan = planRestore(current, restored);
      expect(plan.merged.personById(khangId)!.photoPath, 'media/anh-moi.jpg');
      expect(plan.keptPhotos, 1);
      expect(plan.atRiskPhotos, 0);
    });

    test('AC#g10 current không có ảnh, restored có → giữ ảnh của bản sao lưu; kept=0', () {
      final restored = _withPhoto(_base(), khangId, 'media/anh-cu.jpg');
      final plan = planRestore(_base(), restored);
      expect(plan.merged.personById(khangId)!.photoPath, 'media/anh-cu.jpg');
      expect(plan.keptPhotos, 0);
    });

    test('AC#g11 người chỉ có ở current kèm ảnh → ảnh at-risk, người bị bỏ khỏi merged', () {
      final current = _base().copyWith(
        persons: [..._base().persons, _newPerson(_xId, photo: 'media/x.jpg')],
      );
      final plan = planRestore(current, _base());
      expect(plan.merged.personById(_xId), isNull);
      expect(plan.atRiskPhotos, 1);
      expect(plan.keptPhotos, 0);
    });

    test('AC#g12 người chỉ có ở current KHÔNG ảnh → không tính ảnh at-risk', () {
      final current = _base().copyWith(persons: [..._base().persons, _newPerson(_xId)]);
      expect(planRestore(current, _base()).atRiskPhotos, 0);
    });

    test('AC#g13 chỉ ảnh của người thuộc cả hai bản mới đổi; người khác giữ nguyên bản khôi phục', () {
      final restored = _withPhoto(
        _withPhoto(_base(), khangId, 'media/k-cu.jpg'),
        hoaId,
        'media/h-cu.jpg',
      );
      final current = _withPhoto(_base(), khangId, 'media/k-moi.jpg');
      final plan = planRestore(current, restored);
      expect(plan.merged.personById(khangId)!.photoPath, 'media/k-moi.jpg');
      expect(plan.merged.personById(hoaId)!.photoPath, 'media/h-cu.jpg');
    });
  });

  group('(g) planRestore: toàn vẹn và phần còn lại đúng bản khôi phục', () {
    FamilySnapshot divergentCurrent() {
      final b = _base();
      return b.copyWith(
        persons: [
          for (final p in b.persons)
            p.id == khangId ? p.copyWith(photoPath: 'media/k.jpg', fullName: 'Tên đã sửa') : p,
          _newPerson(_xId, photo: 'media/x.jpg'),
        ],
        marriages: const [],
        deathDates: const [],
        dateSources: const [],
        customRules: const [],
        familyRules: b.familyRules.copyWith(tienThuongEnabled: !b.familyRules.tienThuongEnabled),
        household: b.household.copyWith(name: 'Nhà hiện tại'),
        recordings: [_rec(_r1), _rec(_r2, teller: _xId)],
      );
    }

    test('AC#g14 merged qua integrityProblem (không dòng treo FK) với current phân kỳ', () {
      final plan = planRestore(divergentCurrent(), _base().copyWith(recordings: [_rec(_r3)]));
      expect(integrityProblem(plan.merged), isNull);
    });

    test('AC#g15 household/persons(trừ photoPath)/marriages/deathDates/dateSources/rules = bản khôi phục', () {
      final restored = _base();
      final plan = planRestore(divergentCurrent(), restored);
      final m = plan.merged;
      expect(m.household, restored.household);
      expect(m.marriages, restored.marriages);
      expect(m.deathDates, restored.deathDates);
      expect(m.dateSources, restored.dateSources);
      expect(m.familyRules, restored.familyRules);
      expect(m.customRules, restored.customRules);
      expect(m.persons.map((p) => p.id), restored.persons.map((p) => p.id));
      expect(m.personById(khangId)!.fullName, restored.personById(khangId)!.fullName,
          reason: 'tên là dữ liệu gia phả: lấy theo bản khôi phục');
      expect(m.personById(_xId), isNull);
    });

    test('AC#g16 restored tự vi phạm toàn vẹn → merged cũng vi phạm (không che giấu lỗi)', () {
      final bad = _base().copyWith(recordings: [_rec(_r1, teller: _xId)]);
      final plan = planRestore(_base(), bad);
      expect(integrityProblem(plan.merged), isNotNull);
    });

    test('AC#g17 hàm thuần: không đổi current/restored, gọi hai lần cho cùng kết quả', () {
      final current = divergentCurrent();
      final restored = _base().copyWith(recordings: [_rec(_r3)]);
      final a = planRestore(current, restored);
      final b = planRestore(current, restored);
      expect(a.merged, b.merged);
      expect(a.keptRecordings, b.keptRecordings);
      expect(a.atRiskRecordings, b.atRiskRecordings);
      expect(current, divergentCurrent());
    });
  });
}
