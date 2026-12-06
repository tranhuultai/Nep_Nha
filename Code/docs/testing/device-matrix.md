# Ma trận thiết bị — Story 10.2 (BẢN NHÁP, TV2)

> Người thực hiện: TV2 (Claude Code). Bằng chứng gốc: thư mục planning cục bộ `evidence-20261206/`; ảnh/tệp được dẫn đã sao vào `Code/docs/testing/evidence/`.
> **Baseline kết luận: `b9a2d3b`** (main sau PR #86). `b69f4ac`, `548e741` chỉ là mốc lịch sử nêu ở cột "Bản" và mục "Lịch sử cập nhật".

## Trạng thái story
- **10.2 AC1, AC2 (3 máy thật): BLOCKED** — chưa có xác nhận 3 máy thật và người cầm máy (quyết định D03). Kết quả emulator **không** thay thế máy thật; không tự miễn.
- Ca TC16/TC21 đo ở APK debug `b69f4ac` (sha256 `f97d55c40b925724…`). Đối chiếu tới `b9a2d3b`: PR #83–86 theo diff không đổi mã nhắc giỗ, sao lưu, offline nên giữ kết quả, **không chạy lại** (suy từ diff, không phải đo lại ở `b9a2d3b`). APK debug `b9a2d3b` sha256 `b713c69a33a34219…` đã cài đè, chỉ chạy tay màn Văn khấn (xem `report-tv1-features.md`).
- Không có bản release ký; không có máy thật.

## Ma trận
| Thiết bị | Loại | Android | Bản | Trạng thái |
|---|---|---|---|---|
| Máy thật A | thật | — | — | **BLOCKED** (chưa có máy) |
| Máy thật B | thật | — | — | **BLOCKED** |
| Máy thật C | thật | — | — | **BLOCKED** |
| AVD (emulator) | ảo | AVD hiện chạy, 1080×2400 | debug `b69f4ac` | chạy một phần, bên dưới |

## Ca đã chạy trên emulator (06/12/2026, 01:00–01:25 +07)
| Ca | Nội dung | Kỳ vọng | Thực tế | Kết quả | Bằng chứng |
|---|---|---|---|---|---|
| TC16a | Nhắc giỗ còn sau khởi động lại máy | Báo thức đã đặt giữ nguyên sau reboot, không mở app | Trước/sau reboot cùng 2 báo thức: 2027-01-30 07:00 và 2027-02-03 07:00 (lần reboot hợp lệ thứ 3; lần 1 không hợp lệ vì `force-stop` chặn BOOT_COMPLETED, lần 2 đọc quá sớm) | **PASS (emulator)** | `tc16-alarms-before.txt`, `tc16-alarms-after-reboot.txt` |
| TC16b | Nhắc giỗ khi bật tiết kiệm pin | Thông báo vẫn hiện trong cửa sổ | Đặt giờ máy sang 30/01/2027 07:30 với `low_power=1`: thông báo "Tết Nguyên đán — Còn 7 ngày…" kênh `nhac-gio` hiện trong ≤5 s; giờ máy khôi phục | **PASS (emulator)** | `tc16-battery-saver-notification.png` |
| TC21 | Ngoại tuyến (chế độ máy bay) | Hôm nay, Lịch, Gia phả, Phong tục dùng được; Sao lưu/Tài khoản báo "Cần có mạng…" | `airplane_mode_on=1`, ping tới 10.0.2.2 "Network is unreachable". 4 màn mở và có dữ liệu. Sao lưu: dòng "Cần có mạng để sao lưu, khôi phục. Hãy kết nối mạng rồi thử lại." và nút "Sao lưu ngay"/"Thử lại"; bấm "Sao lưu ngay" không crash, giữ thông báo | **PASS (emulator)** | `tc21-01…08` |
| Khởi động lại app ngoại tuyến | Dữ liệu cục bộ còn | `force-stop` + mở lại khi vẫn ngoại tuyến → màn Hôm nay, Gia phả còn nguyên cây | PASS | `tc21-09-restart-offline.png` |

## Lưu ý trung thực
- TC16 trên emulator **không** thay TC16 máy thật (hãng máy tiết kiệm pin riêng); NFR-003 ghi "máy thật".
- Phải đặt `SCHEDULE_EXACT_ALARM`/thông báo: quyền thông báo mặc định **tắt** trên bản cài mới, tôi phải cấp bằng `pm grant` để thấy thông báo (đã thu hồi sau khi xong). Ứng dụng chạy chế độ không chính xác (`inexactAllowWhileIdle`, cửa sổ +1 giờ) khi chưa có quyền báo thức chính xác. Cần kiểm thủ công cách người dùng được hỏi quyền (UNVERIFIED trên máy thật).
- Chỉ 2 báo thức được đặt với dữ liệu demo hiện có.
- Dữ liệu demo: `family.db` sha256 `29c479009cede634…` **không đổi** sau toàn bộ thử nghiệm. `content.db` trong app là `7ad52e7ca43949c1…` (bản thẻ của APK `b69f4ac`, khác bản cũ `6cba4dd00b73659e…` vì cài APK mới đè); không ảnh hưởng dữ liệu người dùng.
- Sau đó (10.5, cùng ngày) `family.db` đổi hash do thêm/xóa người thử "KIEM THU 1051" và luật `day30_rule` được khôi phục về "Chưa chọn" (so từng bảng với bản gốc: 0 dòng khác, theo `TV2-FEATURE-COMPLETION-REPORT.md`). Nghĩa là câu "không đổi" ở trên chỉ đúng tại thời điểm 10.2.
- Máy ảo đã trả về: giờ tự động bật, không tiết kiệm pin, không máy bay, quyền thông báo thu hồi.
- Còn NOT RUN: offline trên bản release; xoay màn hình/khác kích thước; Android khác phiên bản; hiệu năng máy yếu.

## Lịch sử cập nhật (đối chiếu, không phải kết luận mới)
- **06/12 ~01:50, APK `548e741`** (sha256 `f5e307a07d579bf1…`, cài đè giữ dữ liệu): chạy tay Phong tục → Hỏi đáp (TC12–14, 33 thẻ), kết quả ở `report-tv1-features.md`. Diff `b69f4ac..548e741` chỉ gồm nội dung (`content.db`, thẻ), chuỗi xưng hô, README, test fixture, nên TC16/TC21 không chạy lại. Quyền thông báo vẫn tắt (đã thu hồi).
- **06/12, main `b9a2d3b`** (đã nêu ở đầu tài liệu): TC18/TC19 chạy tay trên APK `b9a2d3b`; TC16/TC21 giữ kết quả cũ. Máy thật: BLOCKED.
