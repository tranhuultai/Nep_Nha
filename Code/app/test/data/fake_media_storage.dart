// PKG-D1 CP1 vòng sửa 1 · fake MediaStorage cho test D1-02/D1-03/D1-05.
// Không phải file test (không có hậu tố _test), chỉ được import.
import 'package:nepnha/data/media_storage.dart';
import 'package:nepnha_core/nepnha_core.dart';

/// Bọc [InMemoryMediaStorage]: đếm mọi lần gọi `delete`, và có thể giả lập
/// lỗi (trả `Err`) hoặc ném ngoại lệ khi xóa một số đường dẫn chỉ định.
final class FakeMediaStorage implements MediaStorage {
  FakeMediaStorage({Set<String>? failOn, Set<String>? throwOn})
    : failOn = failOn ?? <String>{},
      throwOn = throwOn ?? <String>{};

  final InMemoryMediaStorage inner = InMemoryMediaStorage();

  /// Xóa các path này → trả `Err(Unknown(...))`, tệp KHÔNG bị xóa.
  final Set<String> failOn;

  /// Xóa các path này → ném [StateError], tệp KHÔNG bị xóa.
  final Set<String> throwOn;

  /// Mọi đối số đã truyền vào `delete`, theo thứ tự gọi.
  final List<String> deleteCalls = <String>[];

  /// Số lần `delete` được gọi với [path].
  int deleteCount(String path) => deleteCalls.where((p) => p == path).length;

  @override
  Future<Result<String>> saveBytes(List<int> bytes, {required String extension}) =>
      inner.saveBytes(bytes, extension: extension);

  @override
  Future<Result<String>> importFile(String sourcePath) => inner.importFile(sourcePath);

  @override
  Future<Result<String>> absolutePath(String relativePath) => inner.absolutePath(relativePath);

  @override
  Future<bool> exists(String relativePath) => inner.exists(relativePath);

  @override
  Future<Result<void>> delete(String relativePath) async {
    deleteCalls.add(relativePath);
    if (throwOn.contains(relativePath)) {
      throw StateError('giả lập ngoại lệ khi xóa $relativePath');
    }
    if (failOn.contains(relativePath)) {
      return Err(Unknown('giả lập lỗi xóa $relativePath'));
    }
    return inner.delete(relativePath);
  }
}
