import 'package:nepnha/domain/entities/media_cleanup_incomplete.dart';
import 'package:nepnha/domain/repositories/media_storage.dart';
import 'package:nepnha/domain/services/media_path_rules.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:uuid/uuid.dart';

export 'package:nepnha/domain/entities/media_cleanup_incomplete.dart'
    show MediaCleanupIncomplete;
export 'package:nepnha/domain/repositories/media_storage.dart'
    show MediaStorage;
export 'package:nepnha/domain/services/media_path_rules.dart'
    show isValidMediaPath;

part 'media_storage.g.dart';

final _extensionPattern = RegExp(r'^[A-Za-z0-9]{1,10}$');

/// Xóa các tệp trong [candidates] mà snapshot [after] không còn tham chiếu
/// (mọi `Person.photoPath`, `Recording.filePath`); mỗi path gọi xóa tối đa một lần.
///
/// Thử xóa hết, không dừng ở lỗi đầu; `Err` hoặc ngoại lệ của [media] được gom
/// thành `Err(Unknown(MediaCleanupIncomplete(...)))`. Lỗi khi chuẩn bị (duyệt
/// [candidates]…) → `Err(Unknown(cause))`, không xóa gì.
///
/// Helper mức thấp theo snapshot cố định, không phối hợp với ghi đồng thời —
/// repository dùng `InMemoryFamilyStore.cleanUpUnreferencedMedia`.
Future<Result<void>> deleteUnreferencedMedia(
  MediaStorage media,
  Iterable<String> candidates,
  FamilySnapshot after,
) async {
  final Set<String> toDelete;
  try {
    final inUse = <String>{
      for (final p in after.persons) ?p.photoPath,
      for (final r in after.recordings) r.filePath,
    };
    toDelete = candidates.toSet().difference(inUse);
  } catch (e) {
    return Err(Unknown(e));
  }
  final failed = <String>[];
  for (final path in toDelete) {
    try {
      if (await media.delete(path) is Err<void>) failed.add(path);
    } catch (_) {
      failed.add(path);
    }
  }
  if (failed.isEmpty) return const Ok(null);
  return Err(Unknown(MediaCleanupIncomplete(List.unmodifiable(failed))));
}

/// Bản trong bộ nhớ cho checkpoint 1 và test; bản trên đĩa làm ở bước sau.
final class InMemoryMediaStorage implements MediaStorage {
  static const _uuid = Uuid();
  final Map<String, List<int>> _files = {};
  final Map<String, List<int>> _sources = {};

  /// Các tệp đang có (chỉ đọc), khóa là đường dẫn tương đối.
  Map<String, List<int>> get files => Map.unmodifiable(_files);

  /// Giả lập một tệp nguồn bên ngoài kho để [importFile] đọc.
  void seedSource(String path, List<int> bytes) {
    _sources[path] = List.unmodifiable(bytes);
  }

  @override
  Future<Result<String>> saveBytes(
    List<int> bytes, {
    required String extension,
  }) async {
    try {
      if (!_extensionPattern.hasMatch(extension)) {
        return Err(Unknown('Phần mở rộng không hợp lệ: $extension'));
      }
      final path = '$mediaPrefix${_uuid.v4()}.$extension';
      _files[path] = List.unmodifiable(bytes);
      return Ok(path);
    } catch (e) {
      return Err(Unknown(e));
    }
  }

  @override
  Future<Result<String>> importFile(String sourcePath) async {
    final bytes = _sources[sourcePath];
    if (bytes == null) {
      return Err(Unknown('Không tìm thấy tệp nguồn: $sourcePath'));
    }
    final name = sourcePath.split(RegExp(r'[\\/]')).last;
    final dot = name.lastIndexOf('.');
    final extension = dot > 0 ? name.substring(dot + 1) : 'bin';
    return saveBytes(bytes, extension: extension);
  }

  @override
  Future<Result<String>> absolutePath(String relativePath) async {
    if (!isValidMediaPath(relativePath)) {
      return Err(Unknown('Đường dẫn media không hợp lệ: $relativePath'));
    }
    return Ok('memory://$relativePath');
  }

  @override
  Future<bool> exists(String relativePath) async =>
      isValidMediaPath(relativePath) && _files.containsKey(relativePath);

  @override
  Future<Result<void>> delete(String relativePath) async {
    if (!isValidMediaPath(relativePath)) {
      return Err(Unknown('Đường dẫn media không hợp lệ: $relativePath'));
    }
    _files.remove(relativePath);
    return const Ok(null);
  }
}

/// Kho media dùng chung trong app (checkpoint 1: bản trong bộ nhớ).
@Riverpod(keepAlive: true)
MediaStorage mediaStorage(Ref ref) => InMemoryMediaStorage();
