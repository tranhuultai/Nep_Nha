# core-prompts: gợi ý câu hỏi ghi âm

Story 5.1. Import: `package:nepnha_core/nepnha_core.dart`.

## Mục đích

Giúp con cháu biết hỏi ông bà gì khi ghi âm: bộ câu hỏi theo 3 chủ đề, câu về điều nhà còn thiếu đứng đầu, người trong câu được gọi theo cách xưng hô (chưa có thì dùng họ tên).

## Tệp

| Tệp | Mục đích |
|---|---|
| `lib/src/prompts/prompt_question.dart` | `PromptQuestion`, `PromptTheme`, `MissingItem`; đọc một mục YAML đã parse |
| `lib/src/prompts/prompt_service.dart` | `PromptService`: xếp và điền câu hỏi cho cặp (người kể, người được kể) |
| `Code/content/prompts.yaml` | Nội dung câu hỏi, chép từ thuyết minh Phụ lục C, Bảng C.1 (16 câu) |

## API

```dart
enum PromptTheme { ritual, lifeAndAdvice, genealogy }   // key: ritual, life_advice, genealogy
enum MissingItem { deathLunarDate, lifeStory, advice, worshipCustom, burialPlace, homeland }  // 6 mục Bảng C.1; .key dạng snake_case

Result<PromptQuestion> PromptQuestion.fromMap(Map<String, Object?> m); // khóa: id, theme, missing_item, text; khóa lạ hoặc sai kiểu -> Err(Unknown)

final svc = PromptService(
  family: familyReader,          // FamilyReader
  questions: questions,          // List<PromptQuestion>
  clock: clock,                  // Clock
  addressResolver: resolver,     // PromptAddressResolver? : termFor({fromId, toId}) -> String?
);
Result<List<PromptSuggestion>> out = svc.promptsFor(tellerId, subjectId);
// PromptSuggestion: id, theme, missingItem, text (đã thay ô), fillsMissing
```

## Quy tắc

- Ô trong câu: `{{doi_tuong}}` (người được kể), `{{nguoi_ke}}` (người kể). Thay bằng cách gọi từ `PromptAddressResolver` (người `is_self` gọi họ); không có thì dùng `fullName`. Đứng đầu câu thì viết hoa chữ đầu.
- Câu lấp mục còn thiếu của người được kể (`fillsMissing: true`) xếp trước; thứ tự gốc được giữ trong mỗi nhóm.
- Mục thiếu: ngày mất âm lịch (đã khuất, chưa có DeathDate xác nhận có âm lịch), tiểu sử, quê quán, nơi an táng (đã khuất), lời dặn, tục thờ cúng (đã khuất). Bản ghi âm của chính người được kể gắn `promptId` coi như đã lấp mục của câu đó.
- Người kể dưới 7 tuổi (theo `birthYear` và `Clock`): trả `Ok([])`.
- Không có người: `Err(Unknown)`; mọi exception bị bắt thành `Err`.

## Giới hạn và việc chờ người xác nhận

- Lõi chưa có lớp nối `PromptAddressResolver` với `KinshipService`; bước nối thuộc tầng ứng dụng.
- Lõi không đọc tệp (ADR-002): tầng ứng dụng parse YAML rồi gọi `fromMap`.
- TODO(người soạn): đối chiếu từng câu với Bảng C.1; quyết định `missing_item` cho câu 14, 15 (Bảng C.1 ghi "Thứ bậc trong gia phả", "Nguồn của gia phả", không thuộc 6 mục) và câu 7, 8 (gốc "[Ông] bà"). Các TODO nằm trong `content/prompts.yaml`.

## Chạy test

```
cd Code/packages/nepnha_core
dart test test/prompts
dart analyze lib/src/prompts test/prompts
```

`prompts_content_test.dart` đọc `../../content/prompts.yaml` nên phải chạy từ `Code/packages/nepnha_core`. Các test còn lại dùng `prompt_fixtures.dart`, không phụ thuộc YAML.
