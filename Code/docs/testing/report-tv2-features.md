# Báo cáo kiểm thử chéo phần TV2 (story 10.4)

- **Người chạy:** TV1. **Ngày:** 05/12/2026.
- **Bản thử:** `main` 7e5ce21, ghép thêm #43 (M6 của TV2, đã gồm H-009), #44 (đường demo), #42 (K16), #45 (K18). APK debug chạy trên trình giả lập (AVD `nepnha`, Android 36, google_apis x86_64). Giảng viên chấp nhận demo trên laptop bằng trình giả lập.
- **Kết quả bộ test của bản ghép:** `flutter analyze` No issues found!, `flutter test` +1350 All tests passed!, lõi `dart test` +499 All tests passed!.

## Kết quả theo ca (AC #1)

| Ca | Nội dung (prd.md) | Kết quả | Bằng chứng | Issue (AC #2) |
|---|---|---|---|---|
| TC01 | Đăng ký bằng email đã dùng thì báo "email đã được dùng" | **Không đạt** | Không chạy được: chưa có màn đăng ký, đăng nhập, Firebase Auth (`lib/presentation/auth` là stub) | #46 |
| TC02 | Quên mật khẩu, mật khẩu cũ bị từ chối | **Không đạt** | Không chạy được: như TC01 | #47 |
| TC03 | Sao lưu máy A, khôi phục máy B trùng dữ liệu | **Không đạt** | Không chạy được: `lib/presentation/backup` là stub, repo chưa có cấu hình Firebase | #48 |
| TC04 | Mất mạng giữa lúc ghi, vẫn khôi phục bản trước (BR-11) | **Không đạt** | Không chạy được: như TC03 | #49 |
| TC05 | Luật Firestore đúng 100 % ca trên Emulator | **Không đạt** | Repo chưa có `firestore.rules`, `firebase.json`, workflow `firestore-rules.yml` | #50 |
| TC06 | Xóa tài khoản xóa hết `users/{uid}` và tài khoản Auth | **Không đạt** | Không chạy được: `lib/presentation/account` là stub | #51 |
| TC07 | Thêm nhanh "ông nội" tạo bố "chưa rõ tên", ông nội ở đời +2 | **Không đạt** (lõi đạt, giao diện chưa có) | Lõi: `packages/nepnha_core/test/family/family_graph_test.dart` (2.5) qua. Giao diện: thẻ Gia phả và nút "Thêm người" dẫn tới stub | #52 |
| TC16 | Nhắc đến đúng ngày sau khởi động lại và khi bật tiết kiệm pin, máy 3 hãng | **Đạt** trong phạm vi trình giả lập; phần máy thật 3 hãng bỏ theo quyết định 05/12 (decision-log, PR #56) | Trình giả lập: `adb reboot` giữ 5/5 alarm của app (04/12). Bật tiết kiệm pin (`cmd power set-mode 1`), tắt màn hình: nhắc hẹn 00:35:21 hiện lúc 00:35:53 trên kênh `nhac-gio` ([ảnh](evidence/tc16-tiet-kiem-pin.png)) | #54 |
| TC20 | PDF cho họ hàng: người còn sống chỉ có họ tên, quan hệ | **Đạt** | `app/test/features/export/pdf/book_builder_test.dart` nhóm "AC2 TC20 ExportPolicy.forRelatives" qua trong CI run [47374913798](https://github.com/tranhuultai/Nep_Nha/actions/runs/47374913798) và trong bản ghép | — |
| TC21 | Chế độ máy bay 0 lỗi; tài khoản, sao lưu báo "cần mạng" | **Không đạt** (phần ngoại tuyến đạt) | Bật chế độ máy bay, đi qua Hôm nay, Lịch, Gia phả, Phong tục, Nếp nhà, Nhắc giỗ, Xưng hô, Văn khấn, Xuất dữ liệu: không lỗi, logcat không có `E/flutter` ([ảnh](evidence/tc21-may-bay.png)). Không kiểm được phần tài khoản, sao lưu vì chưa có màn | #53 |
| TC22 | Nhập tệp "Gửi họ hàng": người còn sống không còn trường nào khác | **Đạt** | `app/test/services/nepnha_archive_service_test.dart` nhóm "AC3 Gửi họ hàng (TC22)" qua trong CI và bản ghép; trên trình giả lập tạo và mở tệp `.nepnha` được (04/12, PR #41) | — |

Tổng: 3/11 đạt, 8/11 không đạt. 7 ca không đạt vì tính năng TV2 chưa có (1.4, 2.7, 9.1, 9.2, 9.3); TC21 thiếu màn tài khoản, sao lưu. TC16 chỉ kiểm trên trình giả lập: giảng viên chấm qua demo trên laptop bằng trình giả lập, ứng dụng chưa đưa cho người dùng thật.

**Lưu ý độc lập:** 3.3 (TC16), 8.3 (TC22), 8.4 (TC20) đã chuyển cho TV1 làm theo FINAL PLAN, nên ba ca này là TV1 tự kiểm phần mình làm. Theo mục đích của story ("không ai tự chấm việc của mình"), TV2 cần chạy lại TC16, TC20, TC22.

## Bằng chứng NFR-001 (AC #3)

CI run [47374913798](https://github.com/tranhuultai/Nep_Nha/actions/runs/47374913798) (job `core`, commit 7e5ce21 trên `main`, 04/12/2026):

```text
✅ test/calendar/sweep_test.dart: AC#1 AC#2 quét 1900-2100 AC#1 tổng 146828 lượt (73.414 ngày x 2 múi giờ), 0 lỗi
SWEEP_SECONDS=0.5
✅ test/calendar/sweep_test.dart: AC#1 ca biên 1900 và 2100 AC#1 1/1/1900 và 31/12/2100 khứ hồi, utc7
✅ test/calendar/sweep_test.dart: AC#1 ca biên 1900 và 2100 AC#1 1/1/1900 và 31/12/2100 khứ hồi, utc8
🎉 496 tests passed.
```

## Chạy lại

Khi TV2 merge các story 1.4, 2.7, 9.1, 9.2, 9.3, chạy lại TC01–TC07 và TC21 trên cùng trình giả lập rồi cập nhật bảng và đóng issue tương ứng.
