# core-gio: lịch giỗ, lễ tết, nhắc

Story 3.1, tài liệu theo story 10.8 (AC #1). Mã: `packages/nepnha_core/lib/src/gio/`. Lõi Dart thuần (ADR-002). Phụ thuộc `core-calendar` (`toLunar`, `toSolar`, `solarTermDate`).

## Mục đích

Từ ngày mất đã xác nhận và "nếp nhà" (`FamilyRules`) sinh lịch giỗ 20 năm âm, ngày lễ trong năm, và các mốc nhắc.

## Tệp

| Tệp | Vai trò |
|---|---|
| `gio_scheduler.dart` | `gioSchedule`, `GioOccurrence`, `GioKind`, `GioScheduleResult` (`GioScheduled`, `NeedsFamilyRule`), `FamilyRuleKind`. |
| `holiday_calendar.dart` | `holidays`, `HolidayOccurrence`. |
| `reminder_planner.dart` | `planReminders`, `PlannedReminder`. |
| `solar_math.dart` | Nội bộ: `addDays(SolarDate, int)`. |

## API

Import: `import 'package:nepnha_core/nepnha_core.dart';`

```dart
GioScheduleResult gioSchedule(Person p, DeathDate d, FamilyRules r,
    {required Clock clock, int years = 20});
List<HolidayOccurrence> holidays(int lunarYear, FamilyRules r);
List<PlannedReminder> planReminders(List<GioOccurrence> gio, List<HolidayOccurrence> holidays,
    {required SolarDate from, required FamilyRules rules, int days = 60});
```

- `GioScheduled.occurrences`: mỗi năm một `GioOccurrence(personId, kind, lunarYear, lunarDate, solarDate)`, kèm bản `GioKind.tienThuong` (hôm trước) nếu `tienThuongEnabled` (BR-07).
- `NeedsFamilyRule(kind, lunarYear, suggested)`: gia đình chưa chọn `day30Rule` hoặc `leapMonthRule`; `kind` là `FamilyRuleKind.day30` hay `leapMonth`.
- `HolidayOccurrence(id, solarDate, lunarDate?)`; `lunarDate` null với `thanh-minh`.
- `PlannedReminder(refId, eventDate, offsetDays, notifyDate, hour)`.

Ví dụ:

```dart
switch (gioSchedule(person, death, rules, clock: clock)) {
  case GioScheduled(:final occurrences): /* dùng lịch */
  case NeedsFamilyRule(:final kind, :final suggested): /* hỏi gia đình */
}
final lich = holidays(2025, rules);
final nhac = planReminders(occurrences, lich, from: const SolarDate(2025, 1, 1), rules: rules);
```

## Quy tắc

- Chỉ ngày mất `confirmed` hoặc `variant` có ngày âm mới sinh lịch; trạng thái khác trả `GioScheduled([])` (BR-03).
- Âm sang dương luôn UTC+7, bỏ qua `DeathDate.calendarTz` (BR-04). "Hôm nay" tính theo UTC+7 từ `Clock`; ngoài 1900-2100 trả rỗng.
- Ngày 30 tháng thiếu (BR-05): `Day30Rule.lastDayOfMonth` lùi về 29; `firstDayOfNextMonth` sang mùng 1 tháng kế (kể tháng nhuận, tháng 12 sang mùng 1 tháng 1 năm sau); chưa chọn -> `NeedsFamilyRule(day30, ...)`.
- Mất tháng nhuận (BR-06): `leapMonthRule` null và năm đó có tháng nhuận đó -> `NeedsFamilyRule(leapMonth, ...)`; `regularMonth` dùng tháng thường; `leapMonthWhenPresent` dùng tháng nhuận khi có.
- Lễ (`holidaysEnabled`, id lạ bị bỏ): `tet-nguyen-dan`, `thanh-minh` (tiết khí kinh độ 15), `tat-nien` (ngày cuối tháng Chạp), `ong-cong-ong-tao` (23 tháng Chạp), `mung-1`, `ram` (mọi tháng, kể tháng nhuận).
- Nhắc: trước 7, 3, 1 ngày và đúng ngày; giữ `notifyDate` trong [from, from + days); tiên thường không nhắc; sắp theo ngày nhắc, rồi mốc xa trước; giờ nhắc `reminderHour`.

## Giới hạn và việc chờ xác nhận

- Danh mục lễ chỉ gồm 6 id trên; danh sách chính thức do người soạn quyết. TODO(người soạn): xác nhận danh mục lễ và đối chiếu BR-03..07 với thuyết minh (Bảng nghiệp vụ).
- Kết quả thừa hưởng giới hạn của `core-calendar` (trước 1976 chưa đối chiếu độc lập).
- Năm âm nằm ngoài phạm vi hỗ trợ bị bỏ qua lặng lẽ (không sinh bản ghi).
- pending: `solar_math.dart` không export ở barrel.

## Chạy test

```
cd Code/packages/nepnha_core
dart test test/gio
dart analyze lib/src/gio test/gio
```

Gồm `gio_test` (AC/TC story 3.1) và `gio_edge_test` (ca biên).
