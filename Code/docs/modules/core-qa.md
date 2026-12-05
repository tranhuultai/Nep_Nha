# Mô-đun lõi: qa (hỏi đáp có nguồn)

Story 6.1 (dựng content.db, cổng phát hành), 6.3 (QaService, RefusalFilter). Tài liệu thuộc story 10.8, AC#1.
Mã: `Code/packages/nepnha_core/lib/src/qa/`. Dart thuần (ADR-002), lỗi trả `Result` (ADR-006).
Import: `package:nepnha_core/nepnha_core.dart`.

## Mục đích

Trả lời câu hỏi chỉ bằng thẻ đã qua cổng phát hành, kèm nguồn; từ chối bói toán, xem ngày; không đoán khi không khớp (BR-08, BR-09, BR-10). Luồng theo Hình 4.6 của thuyết minh (mục 4.4).

## Tệp và API

| Tệp | Nội dung |
|---|---|
| `text_normalizer.dart` | `TextNormalizer.plain(String) -> String`: chữ thường, bỏ dấu (cả NFC và NFD), `đ` thành `d`, gộp khoảng trắng, cắt hai đầu. Dùng chung cho FTS bỏ dấu (ADR-010), bộ lọc từ chối và công cụ dựng DB. |
| `publish_gate.dart` | `PublishGate.isPublishable(Card)`, `rejections(Card) -> List<PublishRejection>`, `partition(Iterable<Card>) -> PublishReport(published, rejected)`. Lý do: `noQualifiedSource`, `noReviewer`, `selfReviewed`, `unresolvedTodo`. |
| `refusal_filter.dart` | `RefusalFilter(Iterable<String> terms)`, `refuses(String) -> bool`, hằng `RefusalFilter.boundaryCardId = 'ranh-gioi-noi-dung'`. |
| `qa_service.dart` | `QaService(ContentReader, RefusalFilter)`, `ask(String) -> Result<QaReply>`; `QaReply` kín: `Answer(card)`, `Suggestions(questions)`, `Refused(boundaryCardId)`. Hằng `answerThreshold = 0.6`, `suggestThreshold = 0.34`. |

Cổng đọc dữ liệu: `ContentReader` (`lib/src/ports/content_reader.dart`) với `search(plain, accented, {limit = 20}) -> List<FtsHit>` và `card(id) -> Card`. `FtsHit.score` thuộc 0..1 do adapter chuẩn hóa. Adapter SQLite nằm ngoài lõi.

Ví dụ:

```dart
final qa = QaService(reader, RefusalFilter(refusalTerms));
switch (qa.ask('Bàn thờ đặt hướng nào?')) {
  case Ok(value: Answer(:final card)): /* hiện card.answer + card.citations */
  case Ok(value: Suggestions(:final questions)): /* tối đa 3 câu gợi ý */
  case Ok(value: Refused(:final boundaryCardId)): /* mở thẻ ranh giới */
  case Err(): /* NoSourcedAnswer: "Chưa có giải đáp có nguồn" */
}
```

## Quy tắc

- Cổng phát hành (BR-08): thẻ cần >= 1 nguồn bậc A/B, `reviewed_by` khác rỗng và khác `author` (so sau `TextNormalizer.plain`, nên khác hoa thường, dấu hay NFC/NFD vẫn tính là cùng người), và không còn từ `TODO` đứng riêng ở title, answer, câu hỏi mẫu, ghi chú vùng, người soạn, người duyệt, vị trí trích, tên và nhà xuất bản nguồn. Thẻ chỉ có nguồn bậc C/D không phát hành (TC13).
- Tự duyệt (nhóm 2 người, decision-log 05/12/2026): `reviewed_by: <tên> (tự duyệt)` được nhận (`PublishGate.selfReviewMark`); ghi trùng tên người soạn mà không có dấu này vẫn bị loại (`selfReviewed`).
- `ask`: chuỗi rỗng sau `trim` trả `Err(NoSourcedAnswer())`. Câu bị `RefusalFilter` giữ lại trả `Ok(Refused)` trước mọi tra cứu (TC14, BR-10).
- Độ khớp cao nhất >= 0,6: `Answer` (thẻ của hit điểm cao nhất). Từ 0,34 đến dưới 0,6: `Suggestions` tối đa 3 câu, giảm dần theo điểm. Dưới 0,34 hoặc không có hit: `Err(NoSourcedAnswer())` (BR-09). Ngưỡng là giá trị khởi đầu của nhóm (thuyết minh 4.4), sẽ chỉnh theo bộ câu hỏi thử mục 5.1.3.
- `RefusalFilter` so trọn từ (không so chuỗi con, K1): từ gõ không dấu khớp mọi dạng có dấu; từ có dấu phải đúng dấu ("xem sổ" khác "xem số", "cậu có" khác "cầu cơ"), không phụ thuộc vị trí đặt dấu thanh ("thuỷ" = "thủy") hay NFC/NFD. Danh sách từ khóa do nơi gọi nạp, lõi không tự soạn.

## Công cụ dựng nội dung (story 6.1)

- `Code/tools/lib/content_builder.dart`: `buildContentDb({contentDir, outPath, log, builtAt, contentVersion}) -> Result<BuildReport>`; `BuildReport.publish` là `PublishReport`. Đọc `content/sources.yaml`, `content/sources/*.yaml`, `content/cards/**`, `content/rituals/`; chỉ thẻ qua `PublishGate` được ghi vào `card`, `citation`, `sample_question`, `revision`, `card_fts`; mẫu văn khấn đạt schema, có nguồn, không còn từ `TODO` vào `ritual_template`. Thẻ bị loại được in ra `log` kèm lý do (không làm lỗi dựng). YAML hỏng, thiếu trường bắt buộc, sai bậc nguồn hoặc sai định dạng ngày trả `Err`, không ném.
- Chạy: `cd Code && dart run tools/build_content_db.dart [đường_ra]` (mặc định `app/assets/content.db`; thoát mã 1 khi `Err`).
- CI: `.github/workflows/content.yml` chạy khi đổi `Code/content/**`, `Code/tools/**`, `lib/src/qa/**`: `dart format --set-exit-if-changed`, `dart analyze --fatal-infos`, `dart test`, dựng lại content.db và tải lên artifact. Thẻ bị loại không làm job đỏ; bản dựng trả `Err` thì đỏ.

## Cách chạy test

```
cd Code/packages/nepnha_core && dart test test/qa
cd Code/tools && dart pub get && dart test
```

Test lõi: `test/qa/{text_normalizer,publish_gate,refusal_filter,qa_service}_test.dart`. Test công cụ: `tools/test/{content_builder,content_errors,content_files,ritual_todo}_test.dart`.

## Giới hạn và việc còn chờ

- Danh sách từ khóa từ chối và nội dung thẻ ranh giới do người soạn cung cấp; lõi không tự có.
- Bộ ít nhất 60 câu hỏi thử có đáp án (6.2, TV2) chưa có; ngưỡng 0,6/0,34 chưa hiệu chỉnh, giá trị cuối phải ghi vào decision-log. Hiện test AC#3 của QaService chỉ dùng bộ câu giả mức đơn vị.
- `ContentReader` chưa có adapter thật trong lõi (đặt ở app); cách chuẩn hóa `score` do adapter quyết định.
- Thẻ, nguồn, mẫu văn khấn được kiểm theo `content/schema/*.schema.json` trong công cụ dựng (`tools/lib/schema_validator.dart`).
