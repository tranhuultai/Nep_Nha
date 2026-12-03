# nepnha_tools

Công cụ lúc dựng (story 6.1). Dart thuần, chạy trên máy dev/CI, không nằm trong ứng dụng.

```
cd Code/tools && dart pub get
cd Code && dart run tools/build_content_db.dart      # ghi app/assets/content.db
cd Code/tools && dart test
```

Bản dựng đọc `content/sources.yaml`, `content/sources/*.yaml`, `content/cards/**`, chạy cổng phát hành
(`PublishGate`: ít nhất một nguồn bậc A/B, `reviewed_by` khác `author`, không còn `TODO(`) và in danh sách thẻ bị loại.
Chỉ thẻ đạt cổng được ghi vào `card`, `citation`, `sample_question`, `revision`, `card_fts`
(mỗi câu hỏi mẫu một dòng và tiêu đề thẻ một dòng).

Trước khi ghi, mọi YAML thẻ (`cards/**`), nguồn (`sources.yaml`, `sources/*.yaml`) và mẫu văn khấn (`rituals/*.yaml`)
được kiểm theo `content/schema/{card,source,ritual}.schema.json` (thư mục đổi được bằng `schemaDir`; kiểu theo đúng gói `yaml` trả).
Tập con JSON Schema hỗ trợ: `type`, `required`, `properties`, `additionalProperties: false`, `items`, `enum`, `minLength`, `minItems`,
`pattern`; từ khóa chú thích bị bỏ qua, từ khóa ràng buộc khác là lỗi. Mọi lỗi của mọi tệp được gom vào một `Err`
(tệp, đường dẫn trường như `sources[0].tier`, lý do); có lỗi thì `build_content_db.dart` in ra stderr, thoát mã 1 và không đụng `content.db`.
Thẻ hoặc mẫu còn `TODO(` vẫn hợp schema, chỉ không được nạp (mẫu còn `TODO(` hoặc chưa có nguồn không vào `ritual_template`).

Ngoài ra: `refusal_term` nạp từ `content/refusal_terms.yaml` (thiếu tệp thì bảng rỗng, sai dạng là lỗi);
`ritual_citation` ghi nguồn, trang của từng mẫu văn khấn đã nạp (nguồn cũng vào `source`).
CI: `.github/workflows/content.yml` chạy format, analyze, test của `tools` và dựng lại `content.db`.
