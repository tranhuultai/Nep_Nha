import '../models/family.dart';
import '../models/family_snapshot.dart';

/// Chính sách riêng tư khi xuất cho họ hàng (story 8.1, ADR-014).
///
/// Người còn sống chỉ giữ id, fullName, gender và cạnh quan hệ (fatherId, motherId,
/// Marriage). Người đã khuất giữ đủ. Hàm thuần, không đổi bản gốc, không ném exception.
abstract final class ExportPolicy {
  /// Trả [FamilySnapshot] mới đã bỏ dữ liệu nhạy cảm của người còn sống.
  ///
  /// [includeLivingMedia] = true: người còn sống giữ thêm `photoPath`, và mọi
  /// [Recording] được giữ nguyên. DeathDate và DateSource của người còn sống luôn bị bỏ.
  static FamilySnapshot forRelatives(
    FamilySnapshot snapshot, {
    bool includeLivingMedia = false,
  }) {
    final living = <String>{
      for (final p in snapshot.persons)
        if (p.isLiving) p.id,
    };

    return FamilySnapshot(
      household: snapshot.household,
      persons: [
        for (final p in snapshot.persons)
          p.isLiving ? _stripLiving(p, includeLivingMedia) : p,
      ],
      marriages: snapshot.marriages,
      deathDates: [
        for (final d in snapshot.deathDates)
          if (!living.contains(d.personId)) d,
      ],
      dateSources: [
        for (final s in snapshot.dateSources)
          if (!living.contains(s.personId)) s,
      ],
      recordings: [
        for (final r in snapshot.recordings)
          if (includeLivingMedia ||
              !(living.contains(r.tellerId) || living.contains(r.subjectId)))
            r,
      ],
      familyRules: snapshot.familyRules,
      customRules: snapshot.customRules,
    );
  }

  // Dựng Person mới từ các trường được giữ để trường thêm sau này mặc định bị bỏ (fail-closed).
  static Person _stripLiving(Person p, bool keepPhoto) => Person(
    id: p.id,
    fullName: p.fullName,
    gender: p.gender,
    fatherId: p.fatherId,
    motherId: p.motherId,
    photoPath: keepPhoto ? p.photoPath : null,
  );
}
