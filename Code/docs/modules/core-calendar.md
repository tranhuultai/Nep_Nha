# core-calendar: lịch âm dương

Story 2.1-2.4, tài liệu theo story 10.8 (AC #1). Mã: `packages/nepnha_core/lib/src/calendar/`. Lõi Dart thuần (ADR-002), lỗi nghiệp vụ trả `Result` (ADR-006). Ghi công thuật toán: `lib/src/calendar/README.md` (ADR-009).

## Mục đích

Đổi dương lịch và âm lịch trong 1/1/1900-31/12/2100 theo múi giờ lịch (UTC+7 hoặc UTC+8), tính can chi, tiết khí, và chọn lịch theo thời kỳ và miền để đổi ngày mất.

## Tệp

| Tệp | Vai trò |
|---|---|
| `astro.dart` | Nội bộ, không export ở barrel. Số ngày Julian (`julianDayNumber`, `civilFromJulianDayNumber`), ΔT (`deltaTSeconds`), sóc (`newMoonIndexNear`, `newMoonJdUt`, Meeus ch.49), kinh độ Mặt Trời (`sunLongitudeDeg`, Meeus ch.25). |
| `lunar_converter.dart` | `toLunar`, `toSolar`. Bảng tháng tính một lần mỗi múi giờ rồi lưu đệm. |
| `can_chi.dart` | `CanChi`, `canChiOfYear`, `canChiOfMonth`, `canChiOfDay`. |
| `solar_term.dart` | `solarTermDate`. |
| `era_rules.dart` | `EraRules.rulingFor`, `EraRuling` (Bảng 2.3). |
| `lunar_calendar_service.dart` | `convertDeathDate`, `ConversionOutcome`. |

## API

Import: `import 'package:nepnha_core/nepnha_core.dart';` (barrel hiện chưa export `astro.dart`).

```dart
LunarDate toLunar(SolarDate d, CalendarTz tz);              // ngoài 1900-2100: ném RangeError
Result<SolarDate> toSolar(LunarDate l, CalendarTz tz);      // Err(InvalidLunarDate(reason))
CanChi canChiOfYear(int lunarYear);
CanChi canChiOfMonth(int lunarYear, int lunarMonth);        // tháng 1..12, tháng nhuận dùng chung số tháng
CanChi canChiOfDay(SolarDate d);
SolarDate solarTermDate(int year, int longitudeDeg);        // bội của 15, 0..345; UTC+7 cố định
EraRuling EraRules.rulingFor(SolarDate date, Region? region);   // .tzs, .verified
Result<ConversionOutcome> convertDeathDate({SolarDate? solar, LunarDate? lunar, int? year, Region? region});
```

- `InvalidLunarDateReason`: `leapMonthNotInYear`, `dayNotInMonth`, `outOfSupportedRange`.
- `ConversionOutcome`: `options` (`ConversionOption(tz, lunarDate)`), `needsFamilyChoice`, `verified`, `estimated`.
- `CanChi.toString()` ra dạng "Giáp Thìn".

Ví dụ (đáp án từ `test/calendar/converter_test.dart`: Tết Đinh Hợi 2007 khác nhau theo múi giờ):

```dart
toLunar(const SolarDate(2007, 2, 17), CalendarTz.utc7); // 1/1/2007 âm
toLunar(const SolarDate(2007, 2, 17), CalendarTz.utc8); // ngày âm khác (cuối năm Bính Tuất, chưa chạy kiểm giá trị cụ thể)
canChiOfDay(const SolarDate(2000, 1, 1));               // Mậu Ngọ
canChiOfYear(1968);                                     // Mậu Thân
```

## Quy tắc

- Tháng âm bắt đầu từ ngày chứa sóc theo múi giờ; tháng 11 chứa Đông chí; năm có 13 tháng thì nhuận là tháng đầu tiên sau tháng 11 không có trung khí (README thư mục).
- Múi giờ là tham số, không mặc định: cùng ngày dương có thể ra hai ngày âm (Tết 2007, Tết 1985).
- Bảng 2.3 (`EraRules`), kiểm theo `test/calendar/era_rules_test.dart`:
  - từ 1/1/1976: UTC+7, `verified: true`;
  - trước 1/1/1968: UTC+8;
  - 1/1/1968 đến trước 30/4/1975: miền Bắc UTC+7, miền Nam UTC+8, chưa rõ miền thì hỏi (`tzs` = [utc7, utc8]);
  - 30/4-31/12/1975: miền Bắc UTC+7, còn lại hỏi;
  - trước 1976 luôn `verified: false`.
- `convertDeathDate`: đúng một trong `solar`, `lunar`, `year`, sai thì ném `ArgumentError` (lỗi lập trình). Chỉ có `year` -> `estimated: true`, không có phương án. Hai phương án khác nhau -> `needsFamilyChoice: true`, không tự chọn (BR-02). Hai lịch ra cùng ngày âm thì gộp một. Dương ngoài 1900-2100 -> `Err(InvalidLunarDate(outOfSupportedRange))`. Âm -> dương kiểm hợp lệ trên mọi lịch áp dụng cho năm đó và gắn nhãn lịch đầu tiên hợp lệ: năm âm 1968-1975 thì miền Nam thử UTC+8 trước, miền khác UTC+7 trước (K15); `verified` khi năm âm >= 1976.
- Can chi: năm (năm-4) mod 10/12; tháng 1 chi Dần, can theo can năm; ngày theo chu kỳ 60 từ số ngày Julian.

## Giới hạn và việc chờ xác nhận

- Kết quả trước 1945 và quy tắc nhóm trước 1976 chưa đối chiếu độc lập (`verified: false`); xem `test/calendar/fixtures/reference_dates.yaml`.
- Ca trong bộ đáp án 2.4 đánh `rule_only` không tính vào thống kê độ đúng (AC #4 story 2.4).
- Hỏi gia đình khi `needsFamilyChoice` là việc của tầng giao diện, lõi không chọn hộ.
- TODO(người soạn): xác nhận nguồn đối chiếu độc lập cho giai đoạn 1900-1975 và đáp án miền Nam 1968-1975; đối chiếu số hiệu BR và Bảng với thuyết minh bản chính thức.
- pending: `astro.dart` chưa export ở barrel; phiên chính quyết định có export không.

## Chạy test

```
cd Code/packages/nepnha_core
dart test test/calendar
dart analyze lib/src/calendar test/calendar
```

Gồm `converter_test` (AC story 2.1), `can_chi_test` (2.2), `era_rules_test` (2.3, Bảng 2.3), `answer_key_test` và `sweep_test` (2.4: bộ ca có đáp án, quét hàng loạt đổi lịch), `solar_term_test`. Tên test chứa mã AC/TC (`AC#2 TC...`).
