// PKG-D1 checkpoint 1 · tiện ích dùng chung cho test lớp dữ liệu (story 1.3).
// Không phải file test (không có hậu tố _test), chỉ được import.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha_core/nepnha_core.dart';

/// Container mới cho mỗi test, tự dispose.
ProviderContainer makeContainer() {
  final container = ProviderContainer();
  addTearDown(container.dispose);
  return container;
}

/// Chạy hết microtask và timer 0 đang chờ, để stream kịp phát.
Future<void> flush() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

/// Ghi lại mọi giá trị stream phát ra; tự hủy đăng ký khi test kết thúc.
final class Recorder<T> {
  Recorder(Stream<T> stream) {
    _sub = stream.listen(values.add, onError: errors.add);
    addTearDown(() => _sub.cancel());
  }

  final List<T> values = <T>[];
  final List<Object> errors = <Object>[];
  late final StreamSubscription<T> _sub;
}

/// Bắt buộc kết quả là Ok rồi trả giá trị bên trong.
T okValue<T>(Result<T> result) {
  expect(result, isA<Ok<T>>(), reason: 'mong đợi Ok, nhận $result');
  return (result as Ok<T>).value;
}

/// Matcher: Err mang failure Unknown (ADR-006, hợp đồng PKG-D1: lỗi không có loại riêng → Unknown).
Matcher isErrUnknown() => isA<Err<Object?>>().having(
  (e) => e.failure,
  'failure',
  isA<Unknown>(),
);

/// Bản sao [p] với fatherId/motherId đặt lại theo ý (copyWith không xóa được null).
Person rebuildPerson(
  Person p, {
  required String? fatherId,
  required String? motherId,
}) => Person(
  id: p.id,
  fullName: p.fullName,
  isUnknownName: p.isUnknownName,
  gender: p.gender,
  fatherId: fatherId,
  motherId: motherId,
  birthOrder: p.birthOrder,
  birthYear: p.birthYear,
  hometown: p.hometown,
  burialPlace: p.burialPlace,
  biography: p.biography,
  photoPath: p.photoPath,
  isLiving: p.isLiving,
  isSelf: p.isSelf,
  needsInfo: p.needsInfo,
);

/// Id UUID v4 cố định cho dữ liệu thêm trong test (không trùng sampleFamily()).
const newPersonId = '0b8f3c6e-5d1a-4c2b-9e7f-1a2b3c4d5e6f';
const newPerson2Id = '1c9a4d7f-6e2b-4d3c-8f80-2b3c4d5e6f70';
const missingId = '99999999-9999-4999-8999-999999999999';
