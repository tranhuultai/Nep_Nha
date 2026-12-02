import 'package:nepnha_core/nepnha_core.dart';

/// Tiền tố bắt buộc của mọi đường dẫn media tương đối (ADR-003).
const mediaPrefix = 'media/';

/// Đường dẫn tương đối hợp lệ: bắt đầu `media/`, không `..`, không `\`,
/// không `:` (ổ đĩa), không đoạn rỗng.
bool isValidMediaPath(String path) {
  if (!path.startsWith(mediaPrefix)) return false;
  if (path.contains(r'\') || path.contains(':')) return false;
  final segments = path.split('/');
  if (segments.length < 2) return false;
  for (final s in segments) {
    if (s.isEmpty || s == '.' || s == '..') return false;
  }
  return true;
}

/// Mọi đường dẫn media mà [s] tham chiếu (`Person.photoPath` khác null,
/// `Recording.filePath`).
Iterable<String> mediaPathsOf(FamilySnapshot s) => [
  for (final p in s.persons) ?p.photoPath,
  for (final r in s.recordings) r.filePath,
];
