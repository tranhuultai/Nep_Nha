// Story 8.3 · ghép tệp "Gửi họ hàng" vào dữ liệu trên máy (AC4). Dữ liệu hư cấu.
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/data/stores/family_integrity.dart';
import 'package:nepnha/features/export/nepnha/nepnha_merge.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

/// Máy của một người họ hàng: chỉ có chính họ, nhà và nếp nhà riêng.
FamilySnapshot relativePhone() => FamilySnapshot(
  household: const Household(
    id: 'nha-khac',
    name: 'Nhà họ Lê',
    regionDefault: Region.south,
  ),
  persons: const [
    Person(id: 'toi', fullName: 'Lê Văn Tư', gender: Gender.male, isSelf: true),
  ],
  marriages: const [],
  deathDates: const [],
  dateSources: const [],
  recordings: const [],
  familyRules: FamilyRules(
    householdId: 'nha-khac',
    tienThuongEnabled: false,
    reminderHour: 6,
    holidaysEnabled: const [],
  ),
  customRules: const [],
);

FamilySnapshot forRelatives() => ExportPolicy.forRelatives(sampleFamily());

void main() {
  var n = 0;
  String seqId() => 'moi-${n++}';
  setUp(() => n = 0);

  test('máy khác, không ai trùng: thêm cả cây, giữ nhà và nếp nhà của máy', () {
    final local = relativePhone();
    final incoming = forRelatives();
    final out = mergeIncoming(local, incoming, sameAs: {}, mediaPath: {});
    expect(integrityProblem(out), isNull);
    expect(out.persons.length, 1 + incoming.persons.length);
    expect(out.household, local.household);
    expect(out.familyRules, local.familyRules);
    expect(out.customRules, isEmpty);
    expect(out.persons.where((p) => p.isSelf).map((p) => p.id), ['toi']);
    expect(out.personById(minhId)!.fatherId, khangId);
    expect(out.marriages.length, incoming.marriages.length);
    expect(out.deathDates.length, incoming.deathDates.length);
    expect(out.recordings, isEmpty, reason: 'ghi âm chưa có tệp media');
  });

  test(
    'cùng gia đình, gộp theo id: không nhân đôi, giữ bản ghi đầy đủ trên máy',
    () {
      final local = sampleFamily();
      final incoming = forRelatives();
      final out = mergeIncoming(
        local,
        incoming,
        sameAs: {for (final p in incoming.persons) p.id: p.id},
        mediaPath: {},
      );
      expect(integrityProblem(out), isNull);
      expect(out.persons.toSet(), local.persons.toSet());
      expect(
        out.personById(hoaId)!.birthYear,
        1940,
        reason: 'không bị bản rút gọn ghi đè',
      );
      expect(out.marriages, local.marriages);
      expect(out.deathDates, local.deathDates);
      expect(out.dateSources, local.dateSources);
    },
  );

  test(
    'trùng id nhưng chọn giữ riêng: đổi id mới, quan hệ trỏ đúng người mới',
    () {
      final local = sampleFamily();
      final incoming = forRelatives();
      final out = mergeIncoming(
        local,
        incoming,
        sameAs: {},
        mediaPath: {},
        newId: seqId,
      );
      expect(integrityProblem(out), isNull);
      expect(out.persons.length, local.persons.length * 2);
      final ids = {
        for (final p in out.persons.skip(local.persons.length)) p.fullName: p,
      };
      final minh = ids['Trần Văn Minh']!;
      expect(minh.id, startsWith('moi-'));
      expect(out.personById(minh.fatherId!)!.fullName, 'Trần Văn Khang');
      expect(minh.fatherId, isNot(khangId));
    },
  );

  test(
    'người đã gộp được điền các trường còn trống từ tệp, media đổi đường dẫn',
    () {
      final local = relativePhone().copyWith(
        persons: [
          ...relativePhone().persons,
          const Person(
            id: 'ong-khang',
            fullName: 'Trần Văn Khang',
            gender: Gender.male,
            isLiving: false,
          ),
        ],
      );
      final incoming = forRelatives().copyWith(
        persons: [
          for (final p in forRelatives().persons)
            p.id == khangId
                ? p.copyWith(
                    photoPath: 'media/anh/khang.jpg',
                    biography: 'Ông nội.',
                  )
                : p,
        ],
      );
      final out = mergeIncoming(
        local,
        incoming,
        sameAs: {khangId: 'ong-khang'},
        mediaPath: {'media/anh/khang.jpg': 'media/moi.jpg'},
      );
      expect(integrityProblem(out), isNull);
      final khang = out.personById('ong-khang')!;
      expect(khang.birthYear, 1935);
      expect(khang.biography, 'Ông nội.');
      expect(khang.photoPath, 'media/moi.jpg');
      expect(khang.fatherId, locId);
      expect(out.personById(khangId), isNull);
      expect(out.personById(minhId)!.fatherId, 'ong-khang');
      expect(
        out.deathDates.where((d) => d.personId == 'ong-khang'),
        hasLength(1),
      );
    },
  );

  test('một người trên máy chỉ gộp với một người trong tệp', () {
    final local = sampleFamily();
    final incoming = forRelatives();
    final out = mergeIncoming(
      local,
      incoming,
      sameAs: {minhId: minhId, namId: minhId},
      mediaPath: {},
      newId: seqId,
    );
    expect(integrityProblem(out), isNull);
    expect(
      out.persons.where((p) => p.fullName == 'Trần Văn Nam'),
      hasLength(2),
    );
  });

  test('remapMedia đổi ảnh và ghi âm sang đường dẫn mới', () {
    final s = sampleFamily();
    final out = remapMedia(s, {'media/ghi-am/16fa222f.m4a': 'media/abc.m4a'});
    expect(out.recordings.single.filePath, 'media/abc.m4a');
    expect(out.persons, s.persons);
  });
}
