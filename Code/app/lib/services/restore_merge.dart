import 'package:nepnha/data/stores/family_integrity.dart';
import 'package:nepnha_core/nepnha_core.dart';

/// Kết quả lập kế hoạch khôi phục (Story 9.1 recovery safety).
///
/// [merged] là bản sẽ ghi vào kho: bản sao lưu cộng với ghi âm/ảnh hiện có còn
/// tham chiếu được. Các bộ đếm phục vụ cảnh báo trước khi khôi phục.
final class RestorePlan {
  const RestorePlan({
    required this.original,
    required this.merged,
    required this.integrityProblem,
    required this.keptRecordings,
    required this.keptPhotos,
    required this.atRiskRecordings,
    required this.atRiskPhotos,
  });

  final FamilySnapshot original;
  final FamilySnapshot merged;
  bool get wouldLoseLinks => atRiskPhotos > 0 || atRiskRecordings > 0;

  /// Đường dẫn trong backup chưa xác định thuộc đúng người trên máy này.
  Iterable<String> get unverifiedPaths sync* {
    final sameFamily = original.household.id == merged.household.id;
    final photos = {for (final p in original.persons) (p.id, p.photoPath)};
    final recordings = {
      for (final r in original.recordings)
        (r.id, r.tellerId, r.subjectId, r.filePath),
    };
    for (final p in merged.persons) {
      final path = p.photoPath;
      if (path != null && !(sameFamily && photos.contains((p.id, path)))) {
        yield path;
      }
    }
    for (final r in merged.recordings) {
      if (!(sameFamily &&
          recordings.contains((r.id, r.tellerId, r.subjectId, r.filePath)))) {
        yield r.filePath;
      }
    }
  }

  final String? integrityProblem;

  /// Số ghi âm HIỆN TẠI được giữ trong [merged].
  final int keptRecordings;

  /// Số ảnh HIỆN TẠI được giữ trong [merged].
  final int keptPhotos;

  /// Số ghi âm hiện tại không giữ được (thiếu người kể hoặc người được kể).
  final int atRiskRecordings;

  /// Số ảnh hiện tại không giữ được (người không có trong bản sao lưu).
  final int atRiskPhotos;
}

/// Lập kế hoạch khôi phục. Hàm thuần, không I/O.
///
/// - Mọi thứ lấy theo [restored] (kể cả tên người).
/// - Ghi âm hiện tại có CẢ tellerId và subjectId thuộc người của [restored]
///   được giữ; trùng id thì bản hiện tại thắng (giữ filePath).
/// - Ảnh hiện tại (photoPath) được giữ cho người trùng id.
RestorePlan planRestore(FamilySnapshot current, FamilySnapshot restored) {
  final sameFamily = current.household.id == restored.household.id;
  final restoredIds = {for (final p in restored.persons) p.id};
  final currentPersons = {for (final p in current.persons) p.id: p};

  var keptPhotos = 0;
  final persons = <Person>[];
  for (final p in restored.persons) {
    final photo = sameFamily ? currentPersons[p.id]?.photoPath : null;
    if (photo != null) {
      keptPhotos++;
      persons.add(p.copyWith(photoPath: photo));
    } else {
      persons.add(p);
    }
  }
  final atRiskPhotos = current.persons
      .where(
        (p) =>
            (!sameFamily || !restoredIds.contains(p.id)) && p.photoPath != null,
      )
      .length;

  final keptById = <String, Recording>{
    for (final r in current.recordings)
      if (sameFamily &&
          restoredIds.contains(r.tellerId) &&
          restoredIds.contains(r.subjectId))
        r.id: r,
  };
  final restoredRecIds = {for (final r in restored.recordings) r.id};
  final recordings = <Recording>[
    for (final r in restored.recordings) keptById[r.id] ?? r,
    for (final r in keptById.values)
      if (!restoredRecIds.contains(r.id)) r,
  ];

  final merged = restored.copyWith(persons: persons, recordings: recordings);
  return RestorePlan(
    original: current,
    merged: merged,
    integrityProblem: integrityProblem(merged),
    keptRecordings: keptById.length,
    keptPhotos: keptPhotos,
    atRiskRecordings: current.recordings.length - keptById.length,
    atRiskPhotos: atRiskPhotos,
  );
}

/// Một đường dẫn trong backup trỏ tới tệp cục bộ chưa xác minh chủ sở hữu.
final class RestoreFileConflict {
  const RestoreFileConflict();
}
