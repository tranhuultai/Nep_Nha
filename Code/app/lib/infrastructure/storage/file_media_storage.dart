import 'dart:io';

import 'package:nepnha/domain/repositories/media_storage.dart';
import 'package:nepnha/domain/services/media_path_rules.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:uuid/uuid.dart';

final _extensionPattern = RegExp(r'^[A-Za-z0-9]{1,10}$');

/// Ký tự không được có trong tên tệp trên Windows và ký tự điều khiển.
final _unsafeChars = RegExp(r'[<>"|?*\x00-\x1f]');

/// Kho ảnh/ghi âm trên đĩa (ADR-003): tệp ở `<root>/media/<uuid v4>.<ext>`.
///
/// Chỉ nhận và trả đường dẫn tương đối `media/...`; đường dẫn đi qua
/// [isValidMediaPath] trước khi chạm đĩa. Mọi lỗi IO thành `Err(Unknown)`.
final class FileMediaStorage implements MediaInventory {
  /// [root] là thư mục gốc dữ liệu của app. Hàm tạo không làm IO; `<root>/media`
  /// (và [root] nếu chưa có) được tạo đệ quy khi ghi lần đầu.
  FileMediaStorage(this.root);

  final Directory root;

  static const _uuid = Uuid();

  String get _mediaDirPath => '${root.absolute.path}${Platform.pathSeparator}media';

  /// Đường dẫn tuyệt đối của [relative] (đã hợp lệ).
  String _resolve(String relative) =>
      '${root.absolute.path}${Platform.pathSeparator}${relative.replaceAll('/', Platform.pathSeparator)}';

  static bool _isSafe(String relative) =>
      isValidMediaPath(relative) && !_unsafeChars.hasMatch(relative);

  @override
  Future<Result<String>> saveBytes(
    List<int> bytes, {
    required String extension,
  }) async {
    if (!_extensionPattern.hasMatch(extension)) {
      return Err(Unknown('Phần mở rộng không hợp lệ: $extension'));
    }
    File? temp;
    try {
      final name = '${_uuid.v4()}.$extension';
      await Directory(_mediaDirPath).create(recursive: true);
      // Ghi tệp tạm rồi đổi tên: tệp đích hoặc có đủ nội dung hoặc không có.
      temp = File('$_mediaDirPath${Platform.pathSeparator}.$name.tmp');
      await temp.writeAsBytes(bytes, flush: true);
      await temp.rename('$_mediaDirPath${Platform.pathSeparator}$name');
      return Ok('$mediaPrefix$name');
    } catch (e) {
      if (temp != null) {
        try {
          if (await temp.exists()) await temp.delete();
        } catch (_) {
          // Không dọn được tệp tạm thì không còn gì để làm; vẫn trả lỗi gốc.
        }
      }
      return Err(Unknown(e));
    }
  }

  @override
  Future<Result<String>> importFile(String sourcePath) async {
    try {
      if (sourcePath.isEmpty) return const Err(Unknown('Đường dẫn nguồn rỗng'));
      final name = sourcePath.split(RegExp(r'[\\/]')).last;
      final dot = name.lastIndexOf('.');
      final extension = dot > 0 ? name.substring(dot + 1) : 'bin';
      if (!_extensionPattern.hasMatch(extension)) {
        return Err(Unknown('Phần mở rộng không hợp lệ: $extension'));
      }
      final bytes = await File(sourcePath).readAsBytes();
      return await saveBytes(bytes, extension: extension);
    } catch (e) {
      return Err(Unknown(e));
    }
  }

  /// Liệt kê mọi tệp thường dưới `<root>/media`, kể cả tệp tạm còn lại sau khi
  /// tiến trình bị dừng giữa lúc ghi. Không theo symlink; chỉ trả path tương đối
  /// hợp lệ. Bootstrap gọi trước runApp rồi đối chiếu với snapshot để dọn mồ côi.
  @override
  Future<Result<List<String>>> listStoredMediaPaths() async {
    try {
      final directory = Directory(_mediaDirPath);
      if (!await directory.exists()) return const Ok(<String>[]);

      final rootPath = root.absolute.path;
      final prefix = rootPath.endsWith(Platform.pathSeparator)
          ? rootPath
          : '$rootPath${Platform.pathSeparator}';
      final paths = <String>[];
      await for (final entity in directory.list(recursive: true, followLinks: false)) {
        if (await FileSystemEntity.type(entity.path, followLinks: false) !=
            FileSystemEntityType.file) {
          continue;
        }
        if (!entity.path.startsWith(prefix)) continue;
        final relative = entity.path
            .substring(prefix.length)
            .replaceAll(Platform.pathSeparator, '/');
        if (_isSafe(relative)) paths.add(relative);
      }
      paths.sort();
      return Ok(List<String>.unmodifiable(paths));
    } catch (e) {
      return Err(Unknown(e));
    }
  }

  @override
  Future<Result<String>> absolutePath(String relativePath) async {
    if (!_isSafe(relativePath)) {
      return Err(Unknown('Đường dẫn media không hợp lệ: $relativePath'));
    }
    return Ok(_resolve(relativePath));
  }

  @override
  Future<bool> exists(String relativePath) async {
    if (!_isSafe(relativePath)) return false;
    try {
      return await FileSystemEntity.type(
            _resolve(relativePath),
            followLinks: false,
          ) ==
          FileSystemEntityType.file;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<Result<void>> delete(String relativePath) async {
    if (!_isSafe(relativePath)) {
      return Err(Unknown('Đường dẫn media không hợp lệ: $relativePath'));
    }
    final path = _resolve(relativePath);
    try {
      final type = await FileSystemEntity.type(path, followLinks: false);
      switch (type) {
        case FileSystemEntityType.notFound:
          return const Ok(null);
        case FileSystemEntityType.directory:
          return Err(Unknown('Đường dẫn media là thư mục: $relativePath'));
        default:
          await File(path).delete();
          return const Ok(null);
      }
    } catch (e) {
      // Tệp biến mất giữa lúc kiểm và xóa vẫn coi là đã xóa.
      try {
        if (await FileSystemEntity.type(path, followLinks: false) ==
            FileSystemEntityType.notFound) {
          return const Ok(null);
        }
      } catch (_) {}
      return Err(Unknown(e));
    }
  }
}
