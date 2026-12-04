# Báo cáo kiểm thử chéo phần TV2 (story 10.4)

- **Người chạy:** TV1. **Ngày:** 05/12/2026.
- **Bản thử:** `main` 7e5ce21, ghép thêm #43 (M6 của TV2, đã gồm H-009), #44 (đường demo), #42 (K16), #45 (K18). APK debug chạy trên trình giả lập (AVD `nepnha`, Android 36, google_apis x86_64). Giảng viên chấp nhận demo trên laptop bằng trình giả lập.
- **Lần 2 (05/12):** các tính năng 1.4, 2.6, 2.7, 9.1, 9.2, 9.3 do TV1 làm trong PR #58 (commit ec8007b, đã gộp `main` 29da890), chạy với Firebase Emulator (`demo-nepnha`) trên cùng trình giả lập; `flutter test` +1383 All tests passed!, luật Firestore 10/10.
- **Kết quả bộ test của bản ghép (lần 1):** `flutter analyze` No issues found!, `flutter test` +1350 All tests passed!, lõi `dart test` +499 All tests passed!.

## Kết quả theo ca (AC #1)

| Ca | Nội dung (prd.md) | Kết quả | Bằng chứng | Issue (AC #2) |
|---|---|---|---|---|
| TC01 | Đăng ký bằng email đã dùng thì báo "email đã được dùng" | **Đạt** (lần 2, 05/12) | Bản PR #58 (ec8007b) + Firebase Emulator: tạo tài khoản lần hai cùng email → "Email đã được dùng. Hãy đăng nhập hoặc dùng email khác." ([ảnh](evidence/tc01-email-da-dung.png)). Test `test/presentation/auth/auth_screens_test.dart` | #46 |
| TC02 | Quên mật khẩu, mật khẩu cũ bị từ chối | **Đạt** (lần 2, 05/12) | Quên mật khẩu → Emulator nhận yêu cầu `PASSWORD_RESET` → đổi qua liên kết → đăng nhập mật khẩu cũ: "Email hoặc mật khẩu chưa đúng." ([ảnh](evidence/tc02-mat-khau-cu-bi-tu-choi.png)); mật khẩu mới vào được | #47 |
| TC03 | Sao lưu máy A, khôi phục máy B trùng dữ liệu | **Đạt** trên một trình giả lập (lần 2, 05/12) | Thêm "Tran Van Moi" → Sao lưu → `pm clear` (xóa hết dữ liệu app, coi là máy B) → đăng nhập → chưa có người này ([ảnh](evidence/tc03-may-b-truoc-khoi-phuc.png)) → Khôi phục ([ảnh](evidence/tc03-khoi-phuc-xong.png)) → có lại trong Gia phả ([ảnh](evidence/tc03-may-b-sau-khoi-phuc.png)). Chưa thử trên 2 máy thật. Test round-trip: `test/services/backup_service_test.dart` | #48 |
| TC04 | Mất mạng giữa lúc ghi, vẫn khôi phục bản trước (BR-11) | **Đạt** (test) + kiểm một phần trên máy (lần 2, 05/12) | Test: kho giả mất mạng sau phần đầu của bản 3 phần → báo mất mạng, không có tài liệu mô tả, danh sách chỉ còn bản trước và khôi phục đúng; lần sao lưu sau dọn phần dở (`backup_service_test.dart`). Trên máy: dữ liệu mẫu chỉ 1 phần nên không ngắt được giữa hai phần; bật máy bay rồi sao lưu → báo cần mạng ([ảnh](evidence/tc04-sao-luu-khi-mat-mang.png)), tắt máy bay → bản trước vẫn còn, khôi phục được ([ảnh](evidence/tc04-ban-truoc-van-con.png)) | #49 |
| TC05 | Luật Firestore đúng 100 % ca trên Emulator | **Đạt** (lần 2, 05/12) | `Code/firebase` `npm test`: 10/10 ca (3 đường dẫn × chủ/khác/chưa đăng nhập + đường dẫn lạ). Nới luật thành `request.auth != null` thì 3 ca hỏng (test bắt được). Workflow `firestore-rules` trong PR #58. Chưa deploy (chưa có dự án) | #50 |
| TC06 | Xóa tài khoản xóa hết `users/{uid}` và tài khoản Auth | **Đạt** (lần 2, 05/12) | Xóa tài khoản (2 bước + mật khẩu) → REST Emulator: `users/{uid}` NOT_FOUND, truy vấn nhóm `backups`, `chunks` rỗng, Authentication 0 tài khoản ([ảnh](evidence/tc06-sau-khi-xoa.png)); đăng nhập lại báo sai ([ảnh](evidence/tc06-khong-dang-nhap-lai-duoc.png)) | #51 |
| TC07 | Thêm nhanh "ông nội" tạo bố "chưa rõ tên", ông nội ở đời +2 | **Đạt** (lần 2, 05/12) | Thêm nhanh "Ông nội" cho Võ Văn Tùng (đời +1, chưa có bố) → "Chưa rõ tên" đời +2, là bố của Tùng ([ảnh](evidence/tc07-bo-chua-ro-ten.png)); "Vo Van Gia" đời +3 ([ảnh](evidence/tc07-ong-noi.png)). Test `test/presentation/family_tree/family_tree_person_test.dart` | #52 |
| TC16 | Nhắc đến đúng ngày sau khởi động lại và khi bật tiết kiệm pin, máy 3 hãng | **Đạt** trong phạm vi trình giả lập; phần máy thật 3 hãng bỏ theo quyết định 05/12 (decision-log, PR #56) | Trình giả lập: `adb reboot` giữ 5/5 alarm của app (04/12). Bật tiết kiệm pin (`cmd power set-mode 1`), tắt màn hình: nhắc hẹn 00:35:21 hiện lúc 00:35:53 trên kênh `nhac-gio` ([ảnh](evidence/tc16-tiet-kiem-pin.png)) | #54 |
| TC20 | PDF cho họ hàng: người còn sống chỉ có họ tên, quan hệ | **Đạt** | `app/test/features/export/pdf/book_builder_test.dart` nhóm "AC2 TC20 ExportPolicy.forRelatives" qua trong CI run [47374913798](https://github.com/tranhuultai/Nep_Nha/actions/runs/47374913798) và trong bản ghép | — |
| TC21 | Chế độ máy bay 0 lỗi; tài khoản, sao lưu báo "cần mạng" | **Đạt** (lần 2, 05/12) | Lần 1 (04/12): đi hết các màn ngoại tuyến không lỗi ([ảnh](evidence/tc21-may-bay.png)). Lần 2: máy bay → Sao lưu "Cần có mạng để sao lưu, khôi phục." ([ảnh](evidence/tc21-sao-luu-can-mang.png)); Tài khoản → xóa tài khoản "Cần có mạng để dùng tài khoản." ([ảnh](evidence/tc21-tai-khoan-can-mang.png)); mở app vẫn vào thẳng Hôm nay | #53 |
| TC22 | Nhập tệp "Gửi họ hàng": người còn sống không còn trường nào khác | **Đạt** | `app/test/services/nepnha_archive_service_test.dart` nhóm "AC3 Gửi họ hàng (TC22)" qua trong CI và bản ghép; trên trình giả lập tạo và mở tệp `.nepnha` được (04/12, PR #41) | — |

Tổng: 11/11 đạt (lần 2, 05/12). Giới hạn: TC03 chạy trên một trình giả lập (máy B mô phỏng bằng xóa dữ liệu app); TC04 phần ngắt mạng giữa hai phần chỉ kiểm bằng test; TC16 chỉ kiểm trên trình giả lập. Giảng viên chấm qua demo trên laptop bằng trình giả lập, ứng dụng chưa đưa cho người dùng thật.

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

Lần 2 (05/12) đã chạy lại TC01–TC07, TC21 trên PR #58. Các tính năng này do TV1 làm thay TV2, nên TV2 cần duyệt PR #58 và chạy lại các ca trên (mục đích của story: không ai tự chấm việc của mình). Cách mở Emulator: `Code/firebase/README.md` trong PR #58.
