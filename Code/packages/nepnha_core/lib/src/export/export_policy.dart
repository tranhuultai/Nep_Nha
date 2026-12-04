import '../models/family.dart';
import '../models/family_snapshot.dart';

/// Chính sách riêng tư khi xuất cho họ hàng (story 8.1, ADR-014).
///
/// Người còn sống chỉ giữ id, fullName, gender và cạnh quan hệ (fatherId, motherId,
/// Marriage). Người đã khuất giữ đủ, trừ chữ tự do (tiểu sử, quê, nơi an táng,
/// ghi chú nguồn ngày, quy tắc riêng): họ tên đầy đủ của người còn sống trong đó
/// được thay bằng [hiddenName] (K16). Hàm thuần, không đổi bản gốc, không ném exception.
abstract final class ExportPolicy {
  /// Chữ thay cho họ tên người còn sống trong chữ tự do.
  static const hiddenName = '(đã ẩn)';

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
    final hide = _redactor(snapshot.persons);

    return FamilySnapshot(
      household: snapshot.household,
      persons: [
        for (final p in snapshot.persons)
          p.isLiving
              ? _stripLiving(p, includeLivingMedia)
              : p.copyWith(
                  hometown: hide(p.hometown),
                  burialPlace: hide(p.burialPlace),
                  biography: hide(p.biography),
                ),
      ],
      marriages: snapshot.marriages,
      deathDates: [
        for (final d in snapshot.deathDates)
          if (!living.contains(d.personId)) d,
      ],
      dateSources: [
        for (final s in snapshot.dateSources)
          if (!living.contains(s.personId)) s.copyWith(note: hide(s.note)),
      ],
      recordings: [
        for (final r in snapshot.recordings)
          if (includeLivingMedia ||
              !(living.contains(r.tellerId) || living.contains(r.subjectId)))
            r,
      ],
      familyRules: snapshot.familyRules,
      customRules: [
        for (final c in snapshot.customRules)
          c.copyWith(title: hide(c.title), body: hide(c.body)),
      ],
    );
  }

  /// Thay họ tên đầy đủ của người còn sống (không phân biệt hoa thường) trong chữ.
  /// shortcut: chỉ bắt đúng họ tên đầy đủ đã nhập, không bắt tên gọi tắt, biệt
  /// danh hay chữ khác dạng chuẩn hóa Unicode; cần thêm thì so theo TextNormalizer.
  static String? Function(String?) _redactor(List<Person> persons) {
    final names = {
      for (final p in persons)
        if (p.isLiving && !p.isUnknownName && p.fullName.trim().contains(' '))
          p.fullName.trim(),
    }.toList()..sort((a, b) => b.length.compareTo(a.length));
    if (names.isEmpty) return (t) => t;
    final pattern = RegExp(
      names.map(RegExp.escape).join('|'),
      caseSensitive: false,
      unicode: true,
    );
    return (t) => t?.replaceAll(pattern, hiddenName);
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
