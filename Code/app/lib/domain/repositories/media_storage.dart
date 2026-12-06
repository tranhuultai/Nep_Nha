import 'package:nepnha_core/nepnha_core.dart';

/// Kho tệp ảnh/ghi âm của gia đình (ADR-003).
///
/// Chỉ nhận và trả đường dẫn tương đối dạng `media/...`; đường dẫn chứa `..`,
/// đường dẫn tuyệt đối, ký tự ổ đĩa hoặc `\` bị từ chối (chặn path traversal).
abstract interface class MediaStorage {
  /// Lưu [bytes] thành tệp mới, trả `media/<uuid>.<extension>`.
  ///
  /// [extension] không có dấu chấm, ví dụ `m4a`, `jpg`.
  Future<Result<String>> saveBytes(
    List<int> bytes, {
    required String extension,
  });

  /// Chép tệp ở [sourcePath] vào kho, trả đường dẫn tương đối mới.
  Future<Result<String>> importFile(String sourcePath);

  /// Đường dẫn tuyệt đối của [relativePath] để mở/phát tệp.
  Future<Result<String>> absolutePath(String relativePath);

  /// Tệp có tồn tại không; đường dẫn không hợp lệ trả `false`.
  Future<bool> exists(String relativePath);

  /// Xóa tệp; không có tệp vẫn trả `Ok`.
  Future<Result<void>> delete(String relativePath);
}

/// Kho có thể liệt kê mọi tệp media do ứng dụng quản lý, kể cả tệp mồ côi.
/// Dùng khi người dùng yêu cầu xóa dữ liệu máy, không dùng để tự xóa khi restore.
abstract interface class MediaInventory implements MediaStorage {
  Future<Result<List<String>>> listStoredMediaPaths();
}
