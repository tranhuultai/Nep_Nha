# Mô-đun app: tính năng và màn hình

Tài liệu thuộc story 10.9, AC#2.

## Nơi đặt mã

| Thư mục | Nội dung |
|---|---|
| `Code/app/lib/features/<f>/` | TV1 và phần lịch, nhắc, nếp nhà, xuất |
| `Code/app/lib/presentation/<f>/` | Tài khoản, gia phả, hồ sơ, sao lưu, ngày mất, ghi âm |

## Cấu trúc một tính năng (ADR-007, ADR-018)

| Thành phần | Nội dung |
|---|---|
| `routes.dart` | Danh sách `GoRoute` của tính năng. `app/router.dart` ghép sẵn 15 danh sách; story không sửa router. |
| `controller/` | Provider Riverpod (codegen, `*.g.dart` không commit), gọi lõi `nepnha_core` và repository. |
| `ui/` | Widget Material 3. Chuỗi tiếng Việt đặt trong `ui/strings_vi.dart`. |

Mỗi màn có key `stub-<feature>` để test điều hướng tìm thấy.

Giao diện cho người lớn tuổi (`app/theme.dart`):
- chữ thân tối thiểu 18 sp;
- vùng chạm tối thiểu 48 dp;
- không vỡ khung khi phóng chữ 200 % ở độ rộng 360 (`test/app/text_scale_360_test.dart`).

## Điều hướng

`ShellScaffold` có 5 thẻ dưới: Hôm nay, Lịch, Gia phả, Phong tục, Nếp nhà. Các màn còn lại mở từ các thẻ này.

Lần đầu mở app phải đăng nhập (`authRedirect`, ADR-004).

Một số màn con mở bằng `Navigator.push`, không thêm path:
- chi tiết thẻ, hỏi đáp;
- `.nepnha`, PDF;
- văn khấn.

Lý do: test của TV2 khóa cây route.

## Màn hình

Dòng ghi "PR #67": trên `main` màn này còn là màn tạm (stub), bản thật nằm trong PR #67.

| Path | Thư mục | Story | Việc chính |
|---|---|---|---|
| `/auth`, `/auth/sign-in`, `/auth/sign-up` | `presentation/auth` | 1.4 | Khởi động, đăng nhập, tạo tài khoản, đặt lại mật khẩu. |
| `/today` | `features/today` | 3.2 | Ngày dương, ngày âm, năm can chi. Giỗ và lễ tết sắp tới. Mục "Cần xem": ngày cần xác nhận, thiếu thông tin, quy tắc nhà, thông báo đang tắt. |
| `/calendar` | `features/calendar` | 3.2, 3.4 | Lịch tháng: ngày âm dưới ngày dương, giỗ, lễ tết. Hỏi quy tắc ngày 30 và tháng nhuận khi lõi trả `NeedsFamilyRule`. Năm xem kẹp trong 1901–2099. |
| `/family-tree` | `presentation/family_tree` | 2.6 | Danh sách lồng theo đời (gọi theo cửu tộc) hoặc theo nhánh. |
| `/person?id=` | `presentation/person` | 2.7 | Hồ sơ người đủ trường FR-005. Thêm nhanh cha, mẹ, vợ, chồng, con. |
| `/death-date?id=` | `presentation/death_date` | 2.8 (PR #67) | Nhập ngày mất theo dương lịch, âm lịch hoặc chỉ năm. Hỏi nơi mất cho ngày 1968–1975 (lịch UTC+7/UTC+8). Ghi nguồn, người xác nhận. |
| `/kinship?from=&to=` | `features/kinship` | 4.3 | Xưng hô Bắc, Nam qua `KinshipService`, kèm câu giải thích. |
| `/customs` | `features/customs` | 6.4 | Tra thẻ phong tục theo chủ đề, hỏi đáp (`QaService`), chi tiết thẻ kèm nguồn. Câu bói toán, xem ngày thì mở thẻ ranh giới. |
| `/ritual` | `features/ritual` | 7.3 | Chọn mẫu văn khấn, người khấn, người được cúng. Ô tự điền tô màu, sửa tay được. Chỉ mẫu đã qua cổng nội dung. |
| `/family-rules` | `features/family_rules` | 3.4, 5.2 | Nếp nhà: tiên thường, ngày 30, tháng nhuận, lễ tết nhà làm, giờ nhắc, quy tắc riêng; danh sách lời kể đã ghi (PR #67). |
| `/reminders` | `features/reminders` | 3.3 | Bật nhắc, hướng dẫn tắt tối ưu pin, thêm giỗ vào lịch (`.ics`), gửi lời mời. Đặt lại nhắc mỗi lần mở hoặc quay lại app. |
| `/recording?subject=` | `presentation/recording` | 5.2 (PR #67) | Câu hỏi gợi ý từ `PromptService`. Xin lời đồng ý trước lần ghi đầu, xin micro khi bấm Ghi. Lưu vào `media/`, nghe lại. |
| `/backup` | `presentation/backup` | 9.1 | Danh sách bản trên máy chủ, sao lưu, khôi phục. |
| `/export` | `features/export` | 8.3, 8.4 | Sổ gia phả PDF; tệp `.nepnha` hai chế độ, nhập và gộp người nghi trùng (`MergeDetector`). |
| `/account` | `presentation/account` | 9.3 | Thông tin tài khoản, xóa tài khoản. Có thể chọn xóa luôn dữ liệu trên máy. |

## Dữ liệu cho màn hình

- Controller đọc gia phả qua `familyReaderProvider`, hoặc `watch()` của repository. Dữ liệu đổi thì màn tự cập nhật.
- Giờ "hôm nay" lấy từ `familyClockProvider`; test thay bằng `FixedClock`.
- Nội dung phong tục và văn khấn đọc từ `assets/content.db` (chỉ đọc) qua `ContentRepository` (`features/customs/data/`). Asset này dựng bằng `tools/build_content_db.dart`, không sửa tay.
- Câu gợi ý ghi âm nằm ở `assets/prompts.yaml`, chép từ `Code/content/prompts.yaml`. Test kiểm hai bản phải giống nhau.

## Test

| Nhóm | Thư mục | Ghi chú |
|---|---|---|
| Widget | `test/features/<f>/`, `test/presentation/<f>/` | Mở cả app tại một path bằng `pumpNepNha` (`test/features/today/today_harness.dart`). Dữ liệu mẫu hư cấu từ `sampleFamily()`. |
| Điều hướng, cây route, giao diện người lớn tuổi | `test/app/` | — |
| Ranh giới lớp | `test/architecture/` | — |
