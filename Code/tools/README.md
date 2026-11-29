# nepnha_tools

Công cụ lúc dựng (story 6.1). Dart thuần, chạy trên máy dev/CI, không nằm trong ứng dụng.

```
cd Code/tools && dart pub get
cd Code && dart run tools/build_content_db.dart      # ghi app/assets/content.db
cd Code/tools && dart test
```

Bản dựng đọc `content/sources.yaml`, `content/sources/*.yaml`, `content/cards/**`, chạy cổng phát hành
(`PublishGate`: ít nhất một nguồn bậc A/B, `reviewed_by` khác `author`) và in danh sách thẻ bị loại.
Chỉ thẻ đạt cổng được ghi vào `card`, `citation`, `sample_question`, `revision`, `card_fts`.

Chưa làm: nạp `content/rituals/` (bảng `ritual_template` tạo rỗng), bộ kiểm YAML theo `content/schema/`
và workflow CI `.github/workflows/content.yml`.
