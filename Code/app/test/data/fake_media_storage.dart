// PKG-D1 CP1 vòng sửa 1 · fake MediaStorage cho test D1-02/D1-03/D1-05.
// Vòng sửa 2: thêm cổng chặn theo path ([DeleteGate]) để điều khiển chính xác thứ tự
// "đã vào delete" / "cho phép xóa" bằng Completer (không dùng Future.delayed).
// Không phải file test (không có hậu tố _test), chỉ được import.
import 'dart:async';

import 'package:nepnha/domain/repositories/media_storage.dart';
import 'package:nepnha/infrastructure/storage/in_memory_media_storage.dart';
import 'package:nepnha_core/nepnha_core.dart';

/// Cổng chặn `delete(path)` của [FakeMediaStorage].
///
/// Khi `delete(path)` được gọi: ghi lượt gọi, hoàn tất [entered], rồi chờ [release]
/// trước khi xử lý `throwOn` / `failOn` / xóa thật.
final class DeleteGate {
  final Completer<void> _entered = Completer<void>();
  final Completer<void> _allow = Completer<void>();

  /// Hoàn tất khi `delete(path)` được gọi lần đầu.
  Future<void> get entered => _entered.future;

  /// `delete(path)` đã được gọi chưa.
  bool get isEntered => _entered.isCompleted;

  /// Cho phép mọi lượt `delete(path)` đang/ sẽ chờ tiếp tục. Gọi lại là no-op.
  void release() {
    if (!_allow.isCompleted) _allow.complete();
  }

  Future<void> _pass() {
    if (!_entered.isCompleted) _entered.complete();
    return _allow.future;
  }
}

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

  final Map<String, DeleteGate> _gates = <String, DeleteGate>{};

  /// Cổng chặn cho [path] (tạo nếu chưa có). Gọi `addTearDown(media.releaseAll)`.
  DeleteGate gate(String path) => _gates.putIfAbsent(path, DeleteGate.new);

  /// Mở mọi cổng (dùng trong tearDown/finally để không treo Future).
  void releaseAll() {
    for (final g in _gates.values) {
      g.release();
    }
  }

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
    final g = _gates[relativePath];
    if (g != null) await g._pass();
    if (throwOn.contains(relativePath)) {
      throw StateError('giả lập ngoại lệ khi xóa $relativePath');
    }
    if (failOn.contains(relativePath)) {
      return Err(Unknown('giả lập lỗi xóa $relativePath'));
    }
    return inner.delete(relativePath);
  }
}
