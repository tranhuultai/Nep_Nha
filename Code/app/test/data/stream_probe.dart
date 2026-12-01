// PKG-D1 CP1 vòng sửa 3 · finding D1-09: đồng bộ stream bằng tín hiệu xác định (event/done + Completer),
// không dùng lượt timer (`flush()` / `Future.delayed`). Không phải file test (không có hậu tố _test).
//
// Cách khẳng định "không có event": đóng store (dispose) rồi chờ [StreamProbe.done]; mọi event phát
// trước khi đóng được giao trước tín hiệu done, nên [StreamProbe.values] lúc đó là chuỗi ĐẦY ĐỦ.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

/// Thời gian chờ tối đa cho một tín hiệu stream (hữu hạn, nhỏ hơn timeout 5 s của test).
const probeWait = Duration(seconds: 2);

/// Nghe [stream] ngay khi tạo; ghi lại mọi giá trị/lỗi và tín hiệu done.
final class StreamProbe<T> {
  StreamProbe(Stream<T> stream) {
    _sub = stream.listen(_onData, onError: errors.add, onDone: _onDone);
    addTearDown(() => _sub.cancel());
  }

  late final StreamSubscription<T> _sub;
  final List<T> values = <T>[];
  final List<Object> errors = <Object>[];
  final Completer<void> _done = Completer<void>();
  final List<(int, Completer<void>)> _waiters = <(int, Completer<void>)>[];

  /// Stream đã phát done chưa.
  bool get isDone => _done.isCompleted;

  /// Hoàn tất khi stream phát done (hết [probeWait] → TimeoutException).
  Future<void> get done => _done.future.timeout(probeWait);

  /// Hoàn tất khi đã nhận ít nhất [count] giá trị (hết [probeWait] → TimeoutException).
  Future<void> untilCount(int count) {
    if (values.length >= count) return Future<void>.value();
    final c = Completer<void>();
    _waiters.add((count, c));
    return c.future.timeout(probeWait);
  }

  void _onData(T v) {
    values.add(v);
    _waiters.removeWhere((w) {
      if (values.length < w.$1) return false;
      w.$2.complete();
      return true;
    });
  }

  void _onDone() {
    if (!_done.isCompleted) _done.complete();
  }
}
