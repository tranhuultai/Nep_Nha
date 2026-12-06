import 'package:nepnha/domain/repositories/media_storage.dart';
import 'package:nepnha/domain/services/media_path_rules.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:uuid/uuid.dart';

final _extensionPattern = RegExp(r'^[A-Za-z0-9]{1,10}$');

/// Bản trong bộ nhớ cho checkpoint 1 và test; bản trên đĩa làm ở bước sau.
final class InMemoryMediaStorage implements MediaInventory {
  static const _uuid = Uuid();
  final Map<String, List<int>> _files = {};
  final Map<String, List<int>> _sources = {};

  /// Các tệp đang có (chỉ đọc), khóa là đường dẫn tương đối.
  Map<String, List<int>> get files => Map.unmodifiable(_files);

  @override
  Future<Result<List<String>>> listStoredMediaPaths() async =>
      Ok(List<String>.unmodifiable(_files.keys));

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
