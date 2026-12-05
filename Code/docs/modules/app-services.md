# Mô-đun app: dịch vụ (services)

Các story 1.4, 3.3, 8.3, 8.4, 9.1–9.3. Tài liệu thuộc story 10.9, AC#2.
Mã nằm ở `Code/app/lib/services/`. Các dịch vụ gói plugin (Firebase, thông báo, chia sẻ) sau cổng hoặc seam để test thay bằng bản giả. Lỗi trả `Result`, không ném qua lớp (ADR-006).

| Tệp | Lớp, hàm chính | Story |
|---|---|---|
| `firebase_bootstrap.dart` | `initFirebase()`, `firebaseReady`, `firebaseEmulatorHost` | 1.4 |
| `auth_service.dart` | `AuthService`, `FirebaseAuthService`, `AuthUser`, `AuthProblem` | 1.4, 9.3 |
| `backup_service.dart` | `BackupService`, `BackupStore`, `FirestoreBackupStore`, `BackupInfo` | 9.1, 9.2 |
| `nepnha_archive_service.dart` | `NepnhaArchiveService`, `NepnhaMode` | 8.3 |
| `pdf_export_service.dart` | `renderBookPdf`, `loadBookFonts`, `sharePdfWithSystem` | 8.4 |
| `notification_service.dart` | `NotificationService`, `NotificationsPort`, `PluginNotificationsPort` | 3.3 |
| `ics_service.dart` | `buildGioIcs`, `IcsSharer` | 3.3 |

## Firebase và tài khoản

- Cấu hình dự án thật truyền vào bằng `--dart-define`: `FIREBASE_API_KEY`, `FIREBASE_APP_ID`, `FIREBASE_SENDER_ID`, `FIREBASE_PROJECT_ID`. Không commit `google-services.json`.
- Không truyền gì thì app dùng dự án `demo-nepnha` trên Firebase Emulator của laptop:
  - host `10.0.2.2` (máy chủ nhìn từ trình giả lập Android);
  - Auth chạy cổng 9099, Firestore chạy cổng 8080.
  - Muốn đổi host thì truyền `FIREBASE_EMULATOR_HOST`.
- `initFirebase()` gọi một lần trước `runApp`. Nếu lỗi thì trả `false`; phần không cần mạng vẫn chạy (NFR-003).
- `AuthService` có các hàm:
  - `signUp(name, email, password)`: lưu họ tên vào `displayName`;
  - `signIn`;
  - `sendPasswordReset`;
  - `sendVerification`;
  - `reload`;
  - `deleteAccount(password, beforeDelete)`: `beforeDelete` xóa bản sao lưu trước khi xóa tài khoản.
- Sai email hoặc sai mật khẩu đều trả chung `WrongPassword`, để không lộ email đã có tài khoản hay chưa.

## Sao lưu Firestore (BR-11)

`BackupService.backup(snapshot)` chạy theo các bước:

1. JSON `{schemaVersion, family}`.
2. gzip.
3. Chia thành các phần, mỗi phần nhỏ hơn 900 KiB.
4. Ghi các phần vào `users/{uid}/backups/{id}`.
5. Ghi tài liệu mô tả `BackupInfo` **sau cùng** (gồm số phần, kích thước, sha256).
6. Giữ lại `keep` bản mới nhất (mặc định 2).

Bản ghi dở được đánh dấu `pending` để lần sau dọn.

Khôi phục: đọc đủ các phần, kiểm sha256 và `schemaVersion`, rồi trả snapshot để `FamilyRepository.replaceAll` thay dữ liệu.

Chỉ dữ liệu chữ được sao lưu. Ảnh và ghi âm không được tải lên. Luật truy cập nằm ở `Code/firebase/firestore.rules`: mỗi người chỉ đọc, ghi `users/{uid}` của mình.

## Tệp `.nepnha` (ADR-013)

| Chế độ | Nội dung | Mật khẩu |
|---|---|---|
| `full` ("Sao lưu của tôi") | Đầy đủ | Bắt buộc |
| `relatives` ("Gửi họ hàng") | Đã lọc qua `ExportPolicy.forRelatives`: bỏ dữ liệu nhạy cảm của người còn sống (TC20) | Tùy chọn |

Bố cục tệp:
- `NEPNHA1`, rồi 1 byte cờ.
- Phần còn lại là zip gồm `manifest.json`, `family.json` và `media/**`.
- Khi có mật khẩu: zip được mã hóa AES-256-GCM, khóa sinh bằng PBKDF2 310.000 vòng. Phần đầu tệp là AAD, nên sửa số vòng hay salt thì giải mã thất bại.

Lỗi khi mở tệp:

| Lỗi | Khi nào |
|---|---|
| `WrongPassword` | Sai mật khẩu |
| `SchemaTooNew` | Tệp của bản app mới hơn |
| `Unknown(NepnhaCorrupt)` | Tệp hỏng |

## Sổ gia phả PDF

- `renderBookPdf(book, fonts)` in sổ khổ A4, nhúng phông Noto Sans.
- Nội dung sổ được dựng ở `features/export/pdf/book_builder.dart`, từ bản đã qua `ExportPolicy.forRelatives`.
- `sharePdfWithSystem` mở bảng chia sẻ của hệ thống.

## Nhắc giỗ (ADR-011)

- `NotificationService.rescheduleAll(...)` chạy theo các bước:
  1. Hủy các nhắc đang chờ.
  2. Đặt lại mọi mốc chưa qua, mốc sớm nhất trước, tối đa khoảng 200 nhắc. Android giới hạn 500 alarm cho mỗi app.
  3. Dùng giờ theo múi IANA của máy.
- Hẹn giờ chính xác nếu đã có quyền `SCHEDULE_EXACT_ALARM`, nếu không thì hẹn không chính xác.
- Các lần gọi trên cùng một cổng chạy nối tiếp nhau.
- `NotificationsPort` gói `flutter_local_notifications`; test thay bằng `FakePort`.
- `buildGioIcs` tạo tệp `.ics` (RFC 5545): một sự kiện cả ngày, gập dòng 75 octet, kết thúc dòng bằng CRLF.

## Test

| Phần | Nơi test |
|---|---|
| Dịch vụ | `test/services/` |
| Màn hình gọi dịch vụ | `test/features/**`, `test/presentation/**`, có bản giả: `FakeAuthService`, `fake_backup_store.dart`, `FakePort` |
| Luật Firestore | `.github/workflows/firestore-rules.yml`, chạy trên Emulator |
