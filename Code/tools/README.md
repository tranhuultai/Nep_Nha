# nepnha_tools

Công cụ lúc dựng (story 6.1). Dart thuần, chạy trên máy dev/CI, không nằm trong ứng dụng.

```
cd Code/tools && dart pub get
cd Code && dart run tools/build_content_db.dart      # ghi app/assets/content.db
cd Code/tools && dart test
```

Bản dựng đọc `content/sources.yaml`, `content/sources/*.yaml`, `content/cards/**`, chạy cổng phát hành
(`PublishGate`: ít nhất một nguồn bậc A/B, `reviewed_by` khác `author`, không còn `TODO(`) và in danh sách thẻ bị loại.
Chỉ thẻ đạt cổng được ghi vào `card`, `citation`, `sample_question`, `revision`, `card_fts`.

Mẫu văn khấn `content/rituals/*.yaml` được kiểm khóa bắt buộc, khóa thừa, bậc nguồn (bám `content/schema/ritual.schema.json`,
kiểm bằng mã); mẫu còn `TODO(` hoặc chưa có nguồn không được nạp vào `ritual_template`.
CI: `.github/workflows/content.yml` chạy format, analyze, test của `tools` và dựng lại `content.db`.

Chưa làm (story 6.1, AC1 mới đạt một phần): kiểm thẻ và nguồn theo `content/schema/card.schema.json`,
`source.schema.json`. Hiện bản dựng chỉ kiểm trường bắt buộc, bậc nguồn, định dạng ngày và id trùng; khóa lạ trong thẻ, nguồn chưa bị báo.
