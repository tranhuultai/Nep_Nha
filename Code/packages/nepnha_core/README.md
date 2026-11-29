# nepnha_core

Lõi nghiệp vụ Dart thuần của Nếp Nhà (ADR-002): không phụ thuộc Flutter, Firebase, drift. Story 1.2 tạo hợp đồng dùng chung giữa TV1 và TV2: model, port, `Result`/`NepNhaFailure` (ADR-006), bản giả và gia phả mẫu trong `lib/testing/`.

## Lựa chọn so sánh theo giá trị

Dùng `equatable`, không dùng `freezed` (Dev Notes story 1.2): không cần sinh mã nên `dart test` chạy ngay sau khi clone, CI không phải chạy `build_runner` cho lõi, và mã model đọc được trực tiếp khi bảo vệ. `copyWith` viết tay; tham số null nghĩa là giữ nguyên, muốn xóa một trường tùy chọn thì tạo đối tượng mới.

## Chạy kiểm tra

```
cd Code/packages/nepnha_core
dart pub get
dart format --output=none --set-exit-if-changed lib test
dart analyze
dart test
dart pub deps --no-dev
```

Môi trường: Flutter 3.50.1 (Dart 3.14.0), cùng bản với TV2.
