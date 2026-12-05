# core-export: xuất cho họ hàng và phát hiện trùng

Story 8.1 (ExportPolicy), 8.2 (MergeDetector); ADR-014 (riêng tư khi chia sẻ, người dùng tự quyết khi ghép). Import: `package:nepnha_core/nepnha_core.dart`. Cả hai là hàm thuần: không đổi đầu vào, không ném exception, không ghi gì.

## Mục đích

Họ hàng nhận gia phả mà không lộ thông tin của người còn sống: một bộ lọc duy nhất chỉ giữ họ tên, giới tính và quan hệ của họ (8.1). Khi nhập bản chia sẻ, ứng dụng chỉ ra những người có thể đã có sẵn để người dùng quyết định có gộp không, tránh nhân đôi người (8.2).

## Tệp

| Tệp (`lib/src/export/`) | Mục đích |
|---|---|
| `export_policy.dart` | `ExportPolicy.forRelatives`: bỏ dữ liệu nhạy cảm của người còn sống |
| `merge_detector.dart` | `MergeDetector.find`: tìm người nghi trùng khi nhập bản chia sẻ |

## API

```dart
FamilySnapshot out = ExportPolicy.forRelatives(snapshot, includeLivingMedia: false);

List<MergeCandidate> c = MergeDetector.find(localSnapshot, incomingSnapshot);
// MergeCandidate: local, incoming (Person), confidence = MergeConfidence.sameId | probable
```

## Quy tắc

ExportPolicy:
- Người còn sống chỉ giữ `id`, `fullName`, `gender`, `fatherId`, `motherId`; `Marriage` giữ nguyên. Person dựng mới từ các trường được giữ (trường thêm sau mặc định bị bỏ, fail-closed).
- Người đã khuất giữ đủ, trừ chữ tự do: họ tên đầy đủ của người còn sống xuất hiện trong tiểu sử, quê quán, nơi an táng (người đã khuất), ghi chú nguồn ngày, tiêu đề và nội dung quy tắc riêng được thay bằng `ExportPolicy.hiddenName` = "(đã ẩn)" (K16), không phân biệt hoa thường.
- `DeathDate`, `DateSource` của người còn sống luôn bị bỏ, kể cả khi `includeLivingMedia: true`.
- `Recording` liên quan người còn sống (người kể hoặc người được kể) bị bỏ; `includeLivingMedia: true` giữ mọi `Recording` và thêm `photoPath` của người còn sống.
- `Household`, `FamilyRules` giữ nguyên; `CustomRule` giữ nguyên trừ phần ẩn tên ở trên.

MergeDetector:
- `sameId`: cùng id (kể cả người chưa rõ tên).
- `probable`: khác id, tên khớp sau `TextNormalizer.plain` (bỏ dấu, hoa thường, khoảng trắng); không phải người chưa rõ tên; năm sinh không mâu thuẫn; tên cha, tên mẹ không khác nhau. Khi một bên thiếu năm sinh thì cần cha hoặc mẹ cùng tên.
- Chỉ đề xuất, không tự gộp (ADR-014); người dùng quyết định.

## Giới hạn

- Ẩn tên chỉ bắt đúng họ tên đầy đủ đã nhập (có ít nhất 2 chữ); tên gọi tắt, biệt danh hay chữ khác dạng chuẩn hóa Unicode không bị bắt.
- Độ so khớp là heuristic theo tên, năm sinh, tên cha mẹ; không dùng quê quán hay ngày mất. Việc ghép thật và giao diện xác nhận thuộc tầng ứng dụng.
- So sánh từng cặp O(n*m); đủ cho gia phả cỡ gia đình.

## Chạy test

```
cd Code/packages/nepnha_core
dart test test/export
dart analyze lib/src/export test/export
```
