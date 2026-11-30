# Mô-đun lõi: ritual (tự điền văn khấn)

Story 7.2 (RitualService); mẫu văn khấn thuộc 7.1. Tài liệu thuộc story 10.8, AC#1.
Mã: `Code/packages/nepnha_core/lib/src/ritual/`. Dart thuần (ADR-002), lỗi trả `Result` (ADR-006).
Import: `package:nepnha_core/nepnha_core.dart`.

## Mục đích

Điền các chỗ trống `{{khóa}}` của mẫu văn khấn: ngày âm, can chi, tín chủ, danh xưng, người được cúng. Ô nào không chắc thì để trống và ghi chú, không đoán (BR-09, FR-17, thuyết minh 4.6.5; TC18, TC19).

## Tệp và API

| Tệp | Nội dung |
|---|---|
| `ritual_service.dart` | `RitualService(FamilySnapshot)`; `fillRitual(RitualTemplate template, String worshipperId, String deceasedId, SolarDate today) -> Result<RitualFill>`. |
| `honorific_rules.dart` | `honorificFor(List<KinshipStep> steps, Gender deceasedGender) -> String?`: danh xưng hoặc `null` khi ngoài phạm vi đã kiểm. |

Kiểu kết quả: `RitualFill(text, fields: Map<String, RitualField>)`; `RitualField(key, value, autoFilled, note)`. `RitualTemplate` (`models/content.dart`) có `id, title, occasion, body, citations, author, reviewedBy`; `body` chứa `{{khóa}}`.

Các ô: `ngay_am`, `can_chi`, `tin_chu`, `noi_o`, `danh_xung`, `ho_ten_nguoi_duoc_cung`.

```dart
final r = RitualService(snapshot).fillRitual(template, chauId, ongNoiId, SolarDate(2025, 1, 29));
if (r case Ok(:final value)) {
  value.text;                       // body đã thay chỗ trống
  value.fields['danh_xung']!.note;  // 'cần người am hiểu xác nhận' khi để trống
}
```

## Quy tắc

- Ngày âm lấy từ `toLunar(today, CalendarTz.utc7)`, dạng `ngày D tháng M` (thêm ` nhuận` nếu tháng nhuận). Can chi lấy từ `canChiOfYear(lunar.year)`. Ngoài 1900..2100: `Err(InvalidLunarDate(outOfSupportedRange))`. Không dùng ngày mất của người được cúng.
- Id không có trong gia đình: `Err(Unknown('Không có người ...'))`.
- Danh xưng (4.6.5, TC18): đường quan hệ từ `KinshipPathFinder.findPath(tín chủ, người được cúng)`; chỉ cha mẹ, ông bà nội, cụ nội theo bên nội: `Hiển khảo/tỷ`, `Hiển tổ khảo/tỷ`, `Hiển tằng tổ khảo/tỷ`. Còn lại (bên ngoại, dâu/rể, từ cụ kỵ trở lên, không có quan hệ, giới tính chưa rõ) để trống, `autoFilled = false`, `note = 'cần người am hiểu xác nhận'` (TC19, BR-09).
- Người chưa rõ tên: `tin_chu`/`ho_ten_nguoi_duoc_cung` để trống. `noi_o` luôn trống vì `Person` chưa có trường nơi ở.
- Khóa không thuộc sáu ô trên được giữ nguyên `{{...}}` trong `text`. Ô `autoFilled` để UI tô màu, cho sửa tay.

## Cách chạy test

```
cd Code/packages/nepnha_core && dart test test/ritual
```

`test/ritual/ritual_service_test.dart` (AC#1 ô tự điền, mùng 1 Tết Ất Tỵ 29/1/2025, tháng nhuận 23/5/2020, AC#2 bảng danh xưng, AC#3 và TC19 để trống). Phía dựng: `Code/tools/test/ritual_todo_test.dart` (mẫu có TODO không nạp vào content.db). Chạy kèm `dart analyze` trong từng gói.

## Giới hạn và việc còn chờ

- Bảng danh xưng chưa đối chiếu sách bậc B (story 7.1); nội dung mẫu văn khấn (`content/rituals/`, nguyên văn từ nguồn bậc B) do người soạn cung cấp, chưa có thì ghi `TODO(người soạn)` và công cụ dựng bỏ qua mẫu đó.
- Đáp án danh xưng cho thêm trường hợp (bên ngoại, dâu/rể) chờ người am hiểu; hiện cố ý để trống.
- `noi_o` cần thêm trường vào `Person` (đổi mô hình của story khác).
