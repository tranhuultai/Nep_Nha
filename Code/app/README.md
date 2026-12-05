# nepnha (ứng dụng Flutter)

Ứng dụng Android của Nếp Nhà: lịch giỗ âm dương, gia phả, xưng hô, phong tục, ghi lời kể, sao lưu.
Lõi nghiệp vụ nằm ở gói Dart thuần `../packages/nepnha_core`.

Cách cài môi trường, chạy trên trình giả lập và phát hành: xem [README ở gốc repo](../../README.md).

## Lệnh hay dùng

```
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # sinh *.g.dart (không commit)
flutter analyze
flutter test
flutter run                                                 # bản debug nạp gia đình mẫu hư cấu
```

## Tài liệu mô-đun

| Tài liệu | Nội dung |
|---|---|
| [app-data.md](../docs/modules/app-data.md) | Lớp domain, data, infrastructure; `family.db`; media; khởi động |
| [app-services.md](../docs/modules/app-services.md) | Firebase, tài khoản, sao lưu, `.nepnha`, PDF, nhắc giỗ, `.ics` |
| [app-features.md](../docs/modules/app-features.md) | Màn hình, điều hướng, giao diện cho người lớn tuổi, test |
