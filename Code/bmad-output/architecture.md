# System Architecture: Nếp Nhà

**Document Version:** 1.0
**Date:** 2026-11-28
**Author:** Winston (Architect) — Claude theo workflow bmad-architecture
**Track:** Enterprise
**Status:** Draft — chờ TV1, TV2 duyệt
**Source PRD:** `bmad-output/prd.md` v1.0; thiết kế gốc: thuyết minh Chương 4

> Nguồn sự thật duy nhất cho các quyết định kỹ thuật cắt ngang. Mọi story kế thừa các quyết định **LOCKED** ở đây. Phần lớn nội dung chuyển từ Chương 4 của thuyết minh thành ADR; các phần mới thêm được ghi "*(mới)*".

---

## Table of Contents
1. System Overview · 2. Architecture Pattern · 3. Architecture Decision Records · 4. Component Design · 5. Data Model · 6. API Specifications (interface nội bộ, Firestore) · 7. FR / NFR Coverage Matrix · 8. Technology Stack · 9. Trade-off Analysis · 10. Deployment Architecture (DevOps) · 11. Security Architecture (Enterprise) · 12. Future Considerations

---

## 1. System Overview

### Purpose
Ứng dụng Android chạy ngoại tuyến để quản lý gia phả, đổi ngày mất theo lịch đúng thời kỳ và vùng, sinh lịch giỗ, lễ tết và nhắc, ghi lời kể, tính xưng hô, tra cứu phong tục có nguồn, soạn văn khấn và xuất sổ gia phả. Firebase chỉ dùng cho tài khoản và sao lưu dữ liệu chữ.

### Scope
**In Scope:** FR-001…FR-018 (MUST), FR-019…FR-024 (COULD), NFR-001…NFR-015.
**Out of Scope:** máy chủ riêng; đồng bộ nhiều máy, nhiều người cùng sửa; iOS; Cloud Storage; mô hình ngôn ngữ (PRD › Out of Scope).

### Architectural Drivers
1. **NFR-001, NFR-002: Đúng lịch, đúng nội dung** — lõi lịch, xưng hô, hỏi đáp phải kiểm thử được hàng trăm nghìn ca mà không cần thiết bị, nên lõi nghiệp vụ tách thành package Dart thuần (ADR-002).
2. **NFR-003, NFR-010: Ngoại tuyến, chi phí 0** — dữ liệu gốc là SQLite trên máy; Firebase gói Spark chỉ dùng cho Authentication và Firestore (ADR-003).
3. **NFR-004: Nhắc tin cậy** — chiến lược hẹn giờ của Android, đặt lại khi khởi động máy (ADR-011).
4. **NFR-006, NFR-011: Riêng tư** — người còn sống bị ẩn khi chia sẻ; ảnh, ghi âm không lên đám mây (ADR-012, ADR-013).
5. **NFR-009 + đội 2 người song song** — ranh giới module trùng với ranh giới quyền sở hữu file (ADR-008); đây là đòn bẩy chống xung đột Git.
6. **NFR-012, NFR-014: Phát hành Google Play đúng hạn** — CI và quy trình phát hành (ADR-015, ADR-016).

### Stakeholders & Constraints (from project-context.md)
- **Users:** người lo giỗ, con cháu, người lớn tuổi (cần chữ to, độ tương phản cao).
- **Team:** 2 sinh viên năm hai (TV1 lõi + nội dung; TV2 app + Firebase + phát hành). Rubric chọn công nghệ: đơn giản, tài liệu nhiều, không tự vận hành máy chủ.
- **Existing constraints:** Flutter + Riverpod + drift; gói Spark; targetSdk 36; đóng băng mã 23/12/2026.

---

## 2. Architecture Pattern

**Pattern:** Layered (4 lớp) trong một **Modular Monolith** phía client (một ứng dụng Android); backend là dịch vụ được quản lý (Backend-as-a-Service: Firebase), không có máy chủ tự viết.

**Justification:**
- Quy mô 2 người, khoảng 45 story, 4 tuần: một ứng dụng với module rõ ràng là đủ; không có lý do dùng microservice hay serverless tự viết.
- Bốn lớp (Giao diện → Điều khiển/trạng thái → Nghiệp vụ → Dữ liệu; mỗi lớp chỉ gọi lớp ngay dưới, thuyết minh mục 4.1) giúp kiểm thử lõi mà không cần thiết bị (NFR-009).
- Module hóa theo tính năng (feature folder) trùng với ranh giới sở hữu, nên hai người làm song song được.

**Alternatives considered:**
- **Clean Architecture đầy đủ (use-case class cho mọi thao tác):** Rejected because quá nhiều boilerplate so với thời gian 4 tuần; giữ mức "service trong lõi + repository".
- **Backend riêng (Cloud Functions):** Rejected because Functions cần gói Blaze (vi phạm NFR-010).

**Application:**
```
app/lib/features/<feature>/ui        (Flutter widgets, Material 3)          ┐ Lớp 1
app/lib/features/<feature>/controller(Riverpod Notifier/AsyncNotifier)      ┘ Lớp 2
packages/nepnha_core/lib/src/**      (Dart thuần: service, model, port)       Lớp 3
app/lib/data/** , app/lib/services/**(drift, Firebase SDK, plugin Android)    Lớp 4
```

---

## 3. Architecture Decision Records

| ADR | Title | Status | Drives |
|-----|-------|--------|--------|
| ADR-001 | Không có API mạng tự viết; giao tiếp nội bộ qua interface Dart, ra ngoài chỉ qua Firebase SDK | Accepted | NFR-003, NFR-010 |
| ADR-002 | Lõi nghiệp vụ là package Dart thuần `nepnha_core` với ports & adapters | Accepted | NFR-001, NFR-002, NFR-009 |
| ADR-003 | Dữ liệu gốc: SQLite (drift) trên máy; CSDL nội dung chỉ đọc riêng; Firestore chỉ chứa bản sao lưu | Accepted | FR-003, FR-005…FR-018, NFR-003, NFR-010 |
| ADR-004 | AuthN: Firebase Auth email + mật khẩu; AuthZ: luật Firestore theo uid | Accepted | FR-001, FR-002, FR-004, NFR-006 |
| ADR-005 | Quản lý trạng thái bằng Riverpod (code-gen), một controller cho mỗi màn hình | Accepted | mọi FR có giao diện |
| ADR-006 | Lỗi: kiểu `Result<T, NepNhaFailure>` ở lõi, sealed class; không ném exception qua ranh giới lớp | Accepted | FR-007, FR-012, NFR-015 |
| ADR-007 | Quy ước đặt tên, ngày tháng và định danh | Accepted | — |
| ADR-008 | Ranh giới module = ranh giới sở hữu file của TV1, TV2 | Accepted | NFR-009, NFR-014 |
| ADR-009 | Lịch âm tự cài đặt theo mô tả thuật toán, có tham số múi giờ; chọn lịch theo Bảng 2.3 | Accepted | FR-007, FR-014, NFR-001, NFR-013 |
| ADR-010 | Hỏi đáp bằng FTS5 trên thẻ đã duyệt, có cổng phát hành ngay lúc dựng | Accepted | FR-010…FR-013, NFR-002, NFR-007 |
| ADR-011 | Nhắc: lịch nhắc cuộn 60 ngày, exact alarm nếu được cấp quyền, không thì inexact; đặt lại khi khởi động máy | Accepted | FR-015, NFR-004 |
| ADR-012 | Sao lưu: JSON → gzip → chia phần < 900 KiB → tài liệu mô tả ghi sau cùng; giữ 2 bản | Accepted | FR-003, NFR-015 |
| ADR-013 | `.nepnha`: zip + AES-256-GCM, khóa dẫn từ mật khẩu bằng PBKDF2-HMAC-SHA256 *(mới; trả lời Q1)* | Proposed | FR-003, NFR-006 |
| ADR-014 | ExportPolicy trong lõi là nơi duy nhất quyết định trường nào của người còn sống được xuất | Accepted | FR-003, FR-018, NFR-006, NFR-011 |
| ADR-015 | Git trunk-based, PR bắt buộc, CODEOWNERS, không commit mã sinh tự động *(mới)* | Accepted | NFR-009, NFR-014 |
| ADR-016 | CI/CD bằng GitHub Actions; phát hành thủ công qua Play Console, kênh internal → closed *(mới)* | Accepted | NFR-008, NFR-012, NFR-014 |
| ADR-017 | Nội dung (thẻ, mẫu văn khấn, câu hỏi gợi ý) là YAML trong repo, mỗi thẻ một file | Accepted | FR-008, FR-011, FR-017, NFR-013 |
| ADR-018 | Định tuyến go_router với route đăng ký theo tính năng | Accepted | mọi FR có giao diện |

### ADR-001: Không có API mạng tự viết

**Status:** Accepted   **Drives:** NFR-003, NFR-010

**Context:** Không có máy chủ riêng (gói Spark, ngoài phạm vi). Mọi tính năng trừ tài khoản và sao lưu phải chạy ngoại tuyến.

**Decision:** "API" của hệ thống là (a) các interface Dart giữa các lớp (mục 6.1) và (b) Firebase SDK gọi Authentication và Firestore qua HTTPS (mục 6.2). Không định nghĩa endpoint REST hay GraphQL nào.

**Consequences — LOCKED for all stories:** Không story nào được thêm HTTP client gọi dịch vụ khác. Mọi truy cập mạng nằm trong `AuthService` và `BackupRepository`.
- Easier: không có backend để vận hành; ngoại tuyến là mặc định.
- Accepted cost: không đồng bộ tức thời. Mitigation: sao lưu, khôi phục và tệp .nepnha.

**Alternatives:** REST tự host (rejected: chi phí, vận hành); Cloud Functions (rejected: cần gói Blaze).

**Revisit when:** chuyển sang gói Blaze hoặc cần đồng bộ nhiều người.

### ADR-002: Lõi Dart thuần với ports & adapters

**Status:** Accepted   **Drives:** NFR-001, NFR-002, NFR-009

**Context:** Lõi lịch cần quét 146.828 lượt; bộ xưng hô và hỏi đáp có bộ ca có đáp án. Chạy những bộ này trên thiết bị thì chậm và khó đưa vào CI.

**Decision:** `packages/nepnha_core` chỉ phụ thuộc Dart SDK cùng các package Dart thuần (`meta`, `collection`, `equatable` hoặc `freezed_annotation`). Lõi định nghĩa **ports** (interface) `FamilyReader`, `ContentReader`, `Clock`; app cài **adapters** trong `app/lib/data`. Service lõi là class bất biến, nhận dependency qua constructor.

**Consequences — LOCKED for all stories:**
- `nepnha_core` **không** import `package:flutter`, `package:firebase_*`, `package:drift`. CI kiểm bằng `dart pub deps --no-dev` cộng grep import.
- Mọi quy tắc nghiệp vụ (BR-01…BR-11) nằm trong lõi, không nằm trong widget hay controller.
- Model trong `core/lib/src/models/` là hợp đồng giữa hai người: sửa model cần cả TV1 và TV2 duyệt (ADR-008).
- Easier: `dart test` chạy nhanh trong CI. Accepted cost: phải map giữa row của drift và model lõi; mitigation: mapper đặt trong repository.

**Alternatives:** để logic trong controller Riverpod (rejected: không test được mà không có Flutter, vi phạm NFR-009).

**Revisit when:** không.

### ADR-003: Mô hình lưu trữ

**Status:** Accepted   **Drives:** FR-003, FR-005…FR-018, NFR-003, NFR-010

**Context:** Dữ liệu gia đình phải chạy ngoại tuyến; nội dung tra cứu được duyệt ngoài ứng dụng và đóng gói cùng bản phát hành.

**Decision:**
1. **`family.db`** (drift, đọc-ghi): các bảng ở mục 5. Ảnh và ghi âm là tệp trong `getApplicationSupportDirectory()/media/`; CSDL chỉ giữ đường dẫn tương đối.
2. **`content.db`** (SQLite chỉ đọc, asset): sinh bởi `tools/build_content_db.dart` từ `content/**.yaml`; có `content_version`.
3. **Cloud Firestore:** chỉ `users/{uid}` và `users/{uid}/backups/**` (mục 6.2).

**Consequences — LOCKED for all stories:** Schema `family.db` chỉ đổi qua migration có `schemaVersion` tăng dần do TV2 viết. Không story nào ghi vào `content.db` lúc chạy. Không có cột sức khỏe hay nguyên nhân mất (NFR-011).
- Accepted cost: chuyển máy phải khôi phục bản sao lưu. Mitigation: nhắc sao lưu hằng tháng (R7).

**Alternatives:** Firestore làm CSDL chính có offline cache (rejected: phụ thuộc tài khoản, giới hạn lượt đọc/ghi, khó truy vấn đồ thị); Isar/Hive (rejected: thiết kế đã chọn drift, FTS5 cần SQLite).

**Revisit when:** cần nhiều người cùng sửa.

### ADR-004: AuthN / AuthZ

**Status:** Accepted   **Drives:** FR-001, FR-002, FR-004, NFR-006

**Decision:** Firebase Authentication bằng email + mật khẩu; gửi thư xác minh sau đăng ký; **chỉ cho sao lưu khi `emailVerified == true`, thực thi cả ở máy chủ** (cập nhật 06/12/2026, chủ dự án duyệt). Luật Firestore (`firebase/firestore.rules`) chỉ khớp ba đường dẫn, không dùng `{document=**}`:
- `users/{uid}`, `users/{uid}/backups/{backupId}`, `users/{uid}/backups/{backupId}/chunks/{chunkId}`; mọi đường dẫn khác dưới `users/{uid}` và ngoài `users/` bị từ chối.
- **Đọc và xóa:** chủ tài khoản (`request.auth.uid == uid`), **không** đòi email đã xác minh, để tài khoản chưa xác minh vẫn xóa được dữ liệu và tài khoản của mình (9.3).
- **Tạo, cập nhật:** chủ tài khoản **và** `request.auth.token.email_verified == true` (thiếu claim coi là chưa xác minh) **và** đúng lược đồ: `users/{uid}` chỉ có `displayName` (≤120), `createdAt` (timestamp), `pending` (danh sách ≤5); manifest `backups/{id}` có đúng `createdAt, appVersion, schemaVersion, chunkCount (1..12), sizeBytes (1..12×921599), sha256 (64 ký tự)`; chunk chỉ có `data` (bytes ≤ 921.599 byte).
- **Giới hạn dung lượng (không cần Cloud Functions, gói Spark):** `backupId` khi ghi phải thuộc ba slot cố định `s0`, `s1`, `s2`; `chunkId` từ 0 đến 11. Mỗi tài khoản vì thế có tối đa 3 manifest mới và 36 chunk (≈ 33 MB), kể cả khi gọi SDK trực tiếp hay xóa rồi tạo lại. Luật Firestore **không** đếm được tài liệu trong subcollection và **không** giới hạn tần suất ghi; số lượt ghi mỗi ngày (quota Spark 20.000) không được luật kiểm soát.
Xóa tài khoản: hỏi lại mật khẩu (`reauthenticateWithCredential`), xóa các tài liệu dưới `users/{uid}` (chunk → manifest → hồ sơ), rồi `user.delete()`. Sau khi người dùng xác minh email, app làm mới ID token (`getIdToken(true)`) để claim `email_verified` có hiệu lực ngay.

**Consequences — LOCKED:** Ứng dụng không bao giờ lưu mật khẩu. Ngoài sao lưu, không tính năng nào bị khóa sau đăng nhập: sau lần đăng nhập đầu, mọi chức năng không cần mạng (NFR-003). Lần đầu mở ứng dụng phải đăng nhập (màn hình Khởi động → Đăng nhập/Tạo tài khoản, Bảng 4.4).
**Alternatives:** đăng nhập Google (khả thi nhưng ngoài đặc tả; giữ cho bản sau); số điện thoại (rejected: SMS không có trong gói Spark).

### ADR-005: Quản lý trạng thái

**Status:** Accepted   **Drives:** mọi FR có giao diện

**Decision:** Riverpod 2 với `riverpod_generator`. Mỗi màn hình có một `@riverpod class XxxController extends _$XxxController` trong `features/<f>/controller/`. Mỗi repository hoặc service tự khai báo provider `@riverpod` ngay trong file của nó (*sửa 28/11: bỏ file `providers.dart` dùng chung để story không xung đột, xem decision-log*). Luồng dữ liệu drift dùng `Stream` → `StreamProvider`.

**Consequences — LOCKED:** Widget không gọi repository trực tiếp. Không dùng `setState` cho trạng thái nghiệp vụ. Không dùng thư viện quản lý trạng thái khác.

### ADR-006: Quy ước lỗi

**Status:** Accepted   **Drives:** FR-007, FR-012, NFR-015

**Decision:** Lõi trả `Result<T>` (sealed: `Ok<T>`, `Err`) mang `NepNhaFailure` (sealed), gồm: `InvalidLunarDate(reason)`, `AmbiguousConversion(options)`, `OutOfScopeKinship`, `NoSourcedAnswer`, `RefusedTopic`, `NetworkUnavailable`, `EmailNotVerified`, `BackupIncomplete`, `SchemaTooNew`, `WrongPassword`, `Unknown(cause)`. Adapter ở lớp dữ liệu chuyển `FirebaseException`, `SqliteException` thành `NepNhaFailure`. Controller chuyển failure thành thông điệp tiếng Việt qua `app/lib/app/failure_messages.dart`. Story 1.1 tạo file này **đủ cho mọi loại failure đã liệt kê**; thêm loại failure mới thì phải sửa cả ADR này.

**Consequences — LOCKED:** Không ném exception qua ranh giới lớp; không hiện chuỗi lỗi kỹ thuật cho người dùng.

### ADR-007: Quy ước đặt tên (naming convention), ngày tháng, định danh

**Status:** Accepted

**Decision:**
- File `snake_case.dart`; class `PascalCase`; bảng drift `snake_case` số ít (`person`, `death_date`); cột `snake_case`.
- Thư mục tính năng: `app/lib/features/<feature>/{ui,controller}/`; route `/<feature>` viết thường, gạch nối.
- Định danh: UUID v4 dạng chuỗi cho mọi thực thể gia đình (để gộp được khi nhập .nepnha).
- Ngày dương: `SolarDate(y, m, d)` (không giờ); ngày âm: `LunarDate(year, month, day, isLeap)`; múi giờ lịch: enum `CalendarTz { utc7, utc8 }`; thời điểm: UTC ISO-8601 khi lưu.
- Chuỗi giao diện tiếng Việt đặt trong `features/<f>/ui/strings_vi.dart` của từng tính năng (ứng dụng chỉ có tiếng Việt). *Sửa 28/11: không dùng file `.arb` chung để tránh xung đột giữa các story.* Chuỗi dùng chung (tên thẻ điều hướng, lỗi) nằm ở `app/lib/app/strings_common_vi.dart`, do story 1.1 tạo đủ.
- Commit: `<MÃ-STORY>: <mô tả>`; nhánh `tv1/<mã-story>-<slug>`.

### ADR-008: Ranh giới module = ranh giới sở hữu

**Status:** Accepted   **Drives:** NFR-009, NFR-014; chiến lược song song

**Decision:** Bảng sở hữu ở mục 4 là **LOCKED**. Mỗi story khai báo Owned File/Module Scope nằm trọn trong vùng của một người. File dùng chung (hợp đồng) có hai chủ. Các file "đăng ký" (`router.dart`, `providers.dart`, `pubspec.yaml`, schema drift) được tạo đủ chỗ cho mọi tính năng ngay ở story nền tảng, để story sau không phải sửa chúng.

**Consequences — LOCKED:** Story cần sửa file ngoài scope thì phải tách thành story riêng thuộc người sở hữu file đó, hoặc ghi rõ phụ thuộc.

### ADR-009: Lịch âm theo thời kỳ

**Status:** Accepted   **Drives:** FR-007, FR-014, NFR-001, NFR-013

**Decision:** Cài đặt lại từ **mô tả** thuật toán của Hồ Ngọc Đức (sóc, kinh độ Mặt Trời theo Meeus), tham số `CalendarTz`; không chép mã gốc; ghi công trong `core/lib/src/calendar/README.md`. `EraRules` thực hiện Bảng 2.3: trước 1/1/1968 → UTC+8; 1968–29/4/1975 Bắc → UTC+7, Nam → UTC+8; 30/4–31/12/1975 Nam hoặc chưa rõ miền (1968–1975) → trả cả hai phương án và cờ `needsFamilyChoice`; từ 1976 → UTC+7. Kiểm tra ngày âm hợp lệ bằng cách đổi âm → dương → âm. Ngày giỗ từ 2026 tính theo UTC+7 (BR-04). Thanh minh theo kinh độ Mặt Trời 15°.

**Consequences — LOCKED:** Không dùng thư viện lịch Trung Quốc hay thư viện lịch âm có sẵn. Kết quả trước 1945, và mọi kết quả dựa trên quy tắc nhóm cho giai đoạn trước 1976, mang `verified: false`.

### ADR-010: Tra cứu và hỏi đáp

**Status:** Accepted   **Drives:** FR-010…FR-013, NFR-002, NFR-007

**Decision:** Bảng ảo FTS5 trên câu hỏi mẫu và tiêu đề thẻ, lưu cả bản có dấu và bản bỏ dấu (`TextNormalizer` trong lõi). `QaService`: chuẩn hóa → `RefusalFilter` (danh sách từ khóa bói toán, xem ngày trong `content/refusal_terms.yaml`) → truy vấn → độ khớp ≥ 0,6 thì trả thẻ; từ 0,34 đến dưới 0,6 thì gợi ý tối đa 3 câu; dưới 0,34 thì trả `NoSourcedAnswer`. Hai ngưỡng là hằng số cấu hình, được hiệu chỉnh trên bộ ≥ 60 câu thử. **Cổng phát hành chạy lúc dựng `content.db`**: thẻ không có `isPublishable()` (≥ 1 nguồn bậc A/B và `reviewed_by ≠ author`) thì không được ghi vào DB; bản dựng in danh sách thẻ bị loại.

**Consequences — LOCKED:** Không có LLM; không gọi mạng khi hỏi đáp. Ứng dụng không bao giờ đọc thẻ chưa qua cổng.

### ADR-011: Chiến lược nhắc

**Status:** Accepted   **Drives:** FR-015, NFR-004

**Context:** Android 12+ giới hạn exact alarm. Từ Android 14, `SCHEDULE_EXACT_ALARM` mặc định bị từ chối với ứng dụng mới; `USE_EXACT_ALARM` chỉ dành cho ứng dụng báo thức hoặc lịch, có thể không được Play chấp nhận. Nhắc giỗ là nhắc theo ngày, không cần chính xác đến phút.

**Decision:** `flutter_local_notifications` + `timezone`. `ReminderPlanner` (lõi) sinh danh sách nhắc (giỗ: −7, −3, −1, 0 ngày; lễ tết theo nếp nhà) cho **60 ngày tới**. `NotificationService` (app) đặt lịch bằng `exactAllowWhileIdle` nếu đã được cấp `SCHEDULE_EXACT_ALARM`, ngược lại dùng `inexactAllowWhileIdle`. Đặt lại toàn bộ khi: mở ứng dụng, dữ liệu giỗ thay đổi, `BOOT_COMPLETED`, đổi múi giờ. Quyền `POST_NOTIFICATIONS` được xin khi người dùng bật nhắc. Mục Cần xem hướng dẫn tắt tối ưu pin theo hãng máy.

**Consequences — LOCKED:** Không dùng `USE_EXACT_ALARM`; không chạy dịch vụ nền thường trực. Tối đa khoảng 200 nhắc được đặt cùng lúc.
**Revisit when:** R-02 thử trên 3 hãng cho thấy inexact lệch quá 2 giờ.

### ADR-012: Sao lưu lên Firestore

**Status:** Accepted   **Drives:** FR-003, NFR-015, BR-11

**Decision:** `BackupService` (app/services) xuất mọi bảng chữ thành JSON có `schemaVersion`, nén gzip rồi chia thành phần < 900 KiB. Ghi tuần tự `users/{uid}/backups/{backupId}/chunks/{i}` (**`backupId` ∈ {`s0`,`s1`,`s2`}**, cập nhật 06/12/2026: slot cố định thay cho `microsecondsSinceEpoch`, xem ADR-004; trước khi ghi, app dọn bản vượt 2 bản mới nhất và bản ghi dở để luôn còn slot trống), sau cùng mới ghi tài liệu mô tả `backups/{backupId}` (`createdAt, appVersion, schemaVersion, chunkCount, sizeBytes, sha256`). Chỉ khi tài liệu mô tả đã ghi xong và có hơn 2 bản thì mới xóa bản cũ nhất. Khôi phục: đọc tài liệu mô tả, đọc đủ `chunkCount` phần, kiểm `sha256`, kiểm `schemaVersion ≤ hiện tại` (lớn hơn thì `SchemaTooNew`), người dùng xác nhận, rồi thay `family.db` trong một transaction. Không sao lưu ảnh, ghi âm. **Tương thích:** bản cũ có `backupId` dài vẫn đọc, khôi phục và xóa được; không ghi mới được, và được dọn dần theo quy tắc giữ 2 bản.

**Consequences — LOCKED:** Bản không có tài liệu mô tả coi như không tồn tại. Một lần sao lưu dùng n + 1 lượt ghi.

### ADR-013: Định dạng và mã hóa `.nepnha` *(mới)*

**Status:** Proposed (TV1, TV2 chốt trước 13/12)   **Drives:** FR-003, NFR-006

**Decision:** `.nepnha` = header `NEPNHA1` + phần thân. Phần thân là zip gồm `manifest.json` (mode, schemaVersion, appVersion, createdAt), `family.json` (đã qua ExportPolicy nếu là "Gửi họ hàng") và `media/**`. Chế độ "Sao lưu của tôi" mã hóa toàn bộ zip bằng AES-256-GCM; khóa dẫn từ mật khẩu bằng PBKDF2-HMAC-SHA256, salt 16 byte ngẫu nhiên, số vòng lưu trong header (mặc định 310.000, hiệu chỉnh sao cho dẫn khóa ≤ 2 giây trên máy tầm trung, không dưới 100.000). Thư viện: `cryptography` + `cryptography_flutter` (tăng tốc native). Chế độ "Gửi họ hàng": mật khẩu tùy chọn, dùng cùng cơ chế.

**Consequences:** Sai mật khẩu → `WrongPassword` (GCM xác thực thất bại). Không dùng ZipCrypto (yếu).
**Alternatives:** zip AES của thư viện `archive` (rejected: hỗ trợ ghi AES chưa chắc chắn); Argon2id thuần Dart (rejected: chậm trên máy yếu).

### ADR-014: ExportPolicy

**Status:** Accepted   **Drives:** FR-003, FR-018, NFR-006, NFR-011

**Decision:** `ExportPolicy.forRelatives(FamilySnapshot, {includeLivingMedia: false})` trong lõi trả bản sao, trong đó người còn sống chỉ giữ `id, fullName, gender` và các cạnh quan hệ. PDF và `.nepnha` "Gửi họ hàng" **bắt buộc** đi qua hàm này. `MergeDetector` (lõi) so trùng theo họ tên đã chuẩn hóa, năm sinh, cha mẹ; ứng dụng hỏi người dùng có gộp không.

**Consequences — LOCKED:** Không màn hình xuất nào tự lọc trường; mọi bộ lọc nằm trong ExportPolicy.

### ADR-015: Quy trình Git *(mới)*

**Status:** Accepted   **Drives:** NFR-009, NFR-014

**Decision:** Trunk-based: `main` được bảo vệ (bắt buộc PR, CI xanh, 1 review của người kia, squash merge). Nhánh sống ≤ 2 ngày; PR ≤ khoảng 400 dòng không tính file sinh. CODEOWNERS theo mục 4. `*.g.dart`, `*.freezed.dart` không commit (`.gitignore`); CI chạy `build_runner`. `content.db` là artifact của CI và của script dựng cục bộ, không sửa tay; khi xung đột thì dựng lại.

### ADR-016: CI/CD và phát hành *(mới)*

**Status:** Accepted   **Drives:** NFR-008, NFR-012, NFR-014

**Decision:** GitHub Actions `ci.yml` chạy trên mọi PR: (1) `dart test` lõi, gồm quét lịch; (2) `build_runner` rồi `flutter analyze`, `flutter test`; (3) kiểm thử luật Firestore trên Emulator Suite (Node, `@firebase/rules-unit-testing`); (4) dựng `content.db` và chạy cổng phát hành; (5) kiểm import của lõi. `release.yml` chạy khi gắn tag `v*`: dựng `appbundle` có ký, khóa upload nằm trong GitHub Secrets, tải artifact về. TV2 tải lên Play Console theo thứ tự kênh internal → closed testing. Số phiên bản: `1.0.<build>` với build = số lần chạy CI. Theo dõi crash và ANR qua Android vitals; không thêm SDK theo dõi (giữ khai báo An toàn dữ liệu đơn giản).

### ADR-017: Nội dung là dữ liệu trong repo

**Status:** Accepted   **Drives:** FR-008, FR-011, FR-017, NFR-013

**Decision:** `content/cards/<topic>/<card-id>.yaml` (mỗi thẻ một file, trường `author`, `reviewed_by`, `sources[]{tier, title, publisher, year, locator}`, `regional_notes`, `revisions[]`, `sample_questions[≥3]`); `content/sources.yaml`; `content/rituals/<id>.yaml` (lời nguyên văn bậc B, có chỗ trống `{{ngay_am}}`, `{{can_chi}}`, `{{danh_xung}}`…); `content/prompts.yaml` (≥ 15 câu, 3 chủ đề, gắn `missing_item`). Schema JSON ở `content/schema/`, CI kiểm.

### ADR-018: Định tuyến

**Status:** Accepted

**Decision:** `go_router`. Mỗi tính năng export `List<RouteBase> xxxRoutes` trong `features/<f>/routes.dart`. `app/lib/app/router.dart` ghép sẵn mọi danh sách từ story nền tảng, kể cả route stub, để story tính năng không phải sửa router. Năm thẻ điều hướng: Hôm nay, Lịch, Gia phả, Phong tục, Nếp nhà (Bảng 4.4).

---

## 4. Component Design

### Component Overview — và bảng sở hữu (LOCKED, ADR-008)

| Component | Thư mục | Chủ | Lớp |
|---|---|---|---|
| Core models & ports (hợp đồng) | `packages/nepnha_core/lib/src/{models,ports,result}/` | TV1 + TV2 | 3 |
| LunarCalendarService, EraRules | `core/lib/src/calendar/` | TV1 | 3 |
| GioScheduler, HolidayCalendar, ReminderPlanner | `core/lib/src/gio/` | TV1 | 3 |
| FamilyGraph | `core/lib/src/family/` | TV1 | 3 |
| KinshipService | `core/lib/src/kinship/` | TV1 | 3 |
| QaService, TextNormalizer, RefusalFilter, PublishGate | `core/lib/src/qa/` | TV1 | 3 |
| PromptService | `core/lib/src/prompts/` | TV1 | 3 |
| RitualService | `core/lib/src/ritual/` | TV1 | 3 |
| ExportPolicy, MergeDetector | `core/lib/src/export/` | TV1 | 3 |
| Content pipeline | `content/**`, `tools/build_content_db.dart` | TV1 | build |
| App shell (main, router, theme, strings_common_vi, failure_messages) | `app/lib/main.dart`, `app/lib/app/**`, `app/pubspec.yaml` | TV2 | 1–2 |
| FamilyRepository + drift schema | `app/lib/data/db/**`, `app/lib/data/family_repository.dart` | TV2 | 4 |
| ContentRepository | `app/lib/features/customs/data/content_repository.dart` | TV1 | 4 |
| AuthService | `app/lib/services/auth_service.dart` | TV2 | 4 |
| BackupService, BackupRepository | `app/lib/services/backup_service.dart`, `app/lib/data/backup_repository.dart` | TV2 | 4 |
| NotificationService, IcsService | `app/lib/services/{notification,ics}_service.dart` | TV1 | 4 |
| PdfExportService, NepnhaArchiveService | `app/lib/services/{pdf_export,nepnha_archive}_service.dart` | TV1 | 4 |
| Feature UIs | `features/{auth,family_tree,person,death_date,recording,backup,account}/`, `features/export/routes.dart` | TV2 | 1–2 |
| Feature UIs | `features/{kinship,customs,ritual,today,calendar,reminders,family_rules}/`, `features/export/{pdf,nepnha}/` | TV1 | 1–2 |
| Firestore rules + tests | `firebase/**` | TV2 | — |
| CI, CODEOWNERS | `.github/**` | TV2 (TV1 duyệt) | — |

### Component: LunarCalendarService
**Responsibility:** Đổi ngày dương ↔ âm theo `CalendarTz`; tính can chi, tiết khí; trả các phương án đổi ngày mất theo `EraRules`.
**Interface:** xem mục 6.1. **Depends on:** không có. **Owner:** TV1.

### Component: GioScheduler
**Responsibility:** Sinh lịch giỗ 20 năm và lễ tết; áp nếp nhà (BR-03…BR-07). **Depends on:** LunarCalendarService. **Owner:** TV1.

### Component: KinshipService
**Responsibility:** Tìm đường quan hệ ngắn nhất, ưu tiên huyết thống (≤ 2 bước vợ chồng, ≤ 9 bước); xưng hô hai chiều theo miền; giải thích; trả `OutOfScopeKinship` khi ngoài phạm vi đã kiểm. **Depends on:** FamilyReader. **Owner:** TV1.

### Component: QaService
**Responsibility:** ADR-010. **Depends on:** ContentReader. **Owner:** TV1.

### Component: FamilyRepository
**Responsibility:** CRUD gia đình trên drift; cài `FamilyReader`; xuất và nhập `FamilySnapshot`. **Depends on:** drift. **Owner:** TV2.

### Component: BackupService / NotificationService / Export services
**Responsibility:** ADR-012, ADR-011, ADR-013, ADR-014. **Owner:** TV2.

---

## 5. Data Model

### Entity: Household / Person / Marriage / DeathDate / DateSource / Recording / FamilyRules / CustomRule / Reminder (`family.db`)

| Table | Cột chính | Ghi chú |
|---|---|---|
| `household` | id, name, region_default (north/south), created_at | 1 dòng |
| `person` | id (UUID), full_name, is_unknown_name, gender, father_id → person, mother_id → person, birth_order, birth_year, hometown, burial_place, biography, photo_path, is_living, is_self, needs_info | Không có cột sức khỏe hay nguyên nhân mất |
| `marriage` | id, person_a_id, person_b_id, order_index | Nhiều vợ hoặc chồng theo thứ tự |
| `death_date` | person_id (PK), solar_date, lunar_year, lunar_month, lunar_day, lunar_leap, estimated_year, region, calendar_tz, status (none/estimated/needsConfirmation/confirmed/variant), verified, confirmed_by, confirmed_at | Trạng thái theo Hình 3.4 |
| `date_source` | id, person_id, kind (tombstone/document/oral), note | Nhiều nguồn cho một ngày |
| `recording` | id, teller_id → person, subject_id → person, prompt_id, file_path, consent_recorded, duration_s, created_at | Hai khóa ngoại tới person |
| `family_rules` | household_id, tien_thuong_enabled, day30_rule, leap_month_rule, reminder_hour, holidays_enabled[] | FR-016 |
| `custom_rule` | id, household_id, title, body | |
| `reminder` | id, kind (gio/holiday), person_id?, solar_date, offset_days, scheduled | Bộ đệm cho ADR-011 |
| `meta` | schema_version, last_backup_at | |

### Entity: Card / SampleQuestion / Citation / Source / Revision / RitualTemplate (`content.db`, chỉ đọc)
Theo Hình 4.3; thêm `card_fts` (FTS5: `q_accented`, `q_plain`, `card_id`) và `content_meta(content_version, built_at)`.

### Storage Strategy
- `family.db` và `media/` nằm trong bộ nhớ riêng của ứng dụng; Android Auto Backup **tắt** (`allowBackup=false`) để dữ liệu người thân không bị sao lưu ngoài ý muốn.
- `content.db` copy từ asset khi `content_version` thay đổi.
- Firestore: mục 6.2. Mỗi tài khoản giữ 2 bản.

---

## 6. API Specifications

> Theo ADR-001: không có endpoint mạng tự viết. "API" là các **interface (contract) Dart** giữa các lớp và **đường dẫn Firestore**.

### 6.1. Interface lõi (contract, `nepnha_core`)

```dart
// calendar
LunarDate toLunar(SolarDate d, CalendarTz tz);
Result<SolarDate> toSolar(LunarDate l, CalendarTz tz);         // Err(InvalidLunarDate)
Result<ConversionOutcome> convertDeathDate({SolarDate? solar, LunarDate? lunar, int? year, Region? region}); // đúng một trong solar/lunar/year; options[], needsFamilyChoice, estimated
CanChi canChiOfYear(int lunarYear);
SolarDate solarTermDate(int year, int longitudeDeg);           // Thanh minh = 15
// gio
GioScheduleResult gioSchedule(Person p, DeathDate d, FamilyRules r, {required Clock clock, int years = 20});
List<HolidayOccurrence> holidays(int lunarYear, FamilyRules r);
List<PlannedReminder> planReminders(List<GioOccurrence> gio, List<HolidayOccurrence> holidays, {required SolarDate from, required FamilyRules rules, int days = 60});
// family
FamilyGraph.build(FamilySnapshot s); int generationOf(String id); Result<AddRelativePlan> planAddRelative(String fromId, List<RelativeStep> path, {String Function()? newId});
// kinship
Result<KinshipAddress> address(String fromId, String toId, Region r);  // Err(OutOfScopeKinship); thiếu thứ sinh/giới tính -> nêu đủ khả năng ("bác/chú")
// qa
Result<QaReply> ask(String question);   // Ok(Answer(card) | Suggestions(≤3) | Refused) | Err(NoSourcedAnswer)
// prompts / ritual / export
Result<List<PromptSuggestion>> promptsFor(String tellerId, String subjectId);
Result<RitualFill> fillRitual(RitualTemplate t, String worshipperId, String deceasedId, SolarDate today);
FamilySnapshot ExportPolicy.forRelatives(FamilySnapshot s, {bool includeLivingMedia});
List<MergeCandidate> MergeDetector.find(FamilySnapshot local, FamilySnapshot incoming);
// ports (adapters do app cài đặt)
abstract interface class FamilyReader { FamilySnapshot snapshot(); Stream<FamilySnapshot> watch(); }
abstract interface class ContentReader { List<FtsHit> search(String plain, String accented, {int limit}); Card card(String id); }
abstract interface class Clock { DateTime nowUtc(); }
```

### 6.2. Firestore (Firebase SDK, HTTPS)

| Path | Op | Fields | Rule |
|---|---|---|---|
| `users/{uid}` | set/get/delete | displayName, createdAt | `auth.uid == uid` |
| `users/{uid}/backups/{backupId}` | set (sau cùng)/get/list/delete | createdAt, appVersion, schemaVersion, chunkCount, sizeBytes, sha256 | `auth.uid == uid` |
| `users/{uid}/backups/{backupId}/chunks/{i}` | set/get/delete | data (bytes < 900 KiB) | `auth.uid == uid` |

Firebase Authentication: `createUserWithEmailAndPassword`, `sendEmailVerification`, `signInWithEmailAndPassword`, `sendPasswordResetEmail`, `reauthenticateWithCredential`, `delete`.

---

## 7. FR / NFR Coverage Matrix

| Req | Component(s) | ADR(s) | Status |
|---|---|---|---|
| FR-001 | AuthService, features/auth | ADR-004, ADR-006 | Covered |
| FR-002 | AuthService, features/auth | ADR-004 | Covered |
| FR-003 | BackupService, NepnhaArchiveService, ExportPolicy, MergeDetector | ADR-012, ADR-013, ADR-014 | Covered (ADR-013 Proposed) |
| FR-004 | AuthService, BackupRepository, features/account, `site/delete-account` | ADR-004 | Covered |
| FR-005 | FamilyRepository, FamilyGraph, features/person | ADR-002, ADR-003, ADR-007 | Covered |
| FR-006 | FamilyGraph, features/family_tree | ADR-002, ADR-005 | Covered |
| FR-007 | LunarCalendarService, EraRules, features/death_date | ADR-009, ADR-006 | Covered |
| FR-008 | PromptService, features/recording | ADR-017, ADR-003 | Covered |
| FR-009 | KinshipService, features/kinship | ADR-002, ADR-006 | Covered |
| FR-010 | QaService, ContentRepository, features/customs | ADR-010 | Covered |
| FR-011 | PublishGate, content pipeline, features/customs | ADR-010, ADR-017 | Covered |
| FR-012 | QaService | ADR-010 | Covered |
| FR-013 | RefusalFilter | ADR-010 | Covered |
| FR-014 | GioScheduler, HolidayCalendar, features/today, features/calendar | ADR-009 | Covered |
| FR-015 | ReminderPlanner, NotificationService, IcsService | ADR-011 | Covered |
| FR-016 | GioScheduler, features/family_rules | ADR-009, ADR-003 | Covered |
| FR-017 | RitualService, KinshipService, features/ritual | ADR-017, ADR-009 | Covered |
| FR-018 | PdfExportService, ExportPolicy | ADR-014 | Covered |
| FR-019 | PromptService (mở rộng) | ADR-002 | Deferred (COULD) |
| FR-020 | GioScheduler (mở rộng) | ADR-009 | Deferred (COULD) |
| FR-021 | RitualService (mở rộng) | ADR-017 | Deferred (COULD) |
| FR-022 | KinshipService (mở rộng) | ADR-002 | Deferred (COULD) |
| FR-023 | PdfExportService (mở rộng) | ADR-014 | Deferred (COULD) |
| FR-024 | features/family_tree (mở rộng) | ADR-005 | Deferred (COULD) |
| NFR-001 | LunarCalendarService + test quét | ADR-009, ADR-016 | Covered |
| NFR-002 | KinshipService, QaService, PublishGate | ADR-010, ADR-017 | Covered |
| NFR-003 | Toàn bộ lớp dữ liệu cục bộ | ADR-001, ADR-003, ADR-004 | Covered |
| NFR-004 | NotificationService | ADR-011 | Covered |
| NFR-005 | Theme (chữ ≥ 18 sp, nút ≥ 48 dp, tương phản AA), luồng thêm nhanh | ADR-005, ADR-018 | Covered |
| NFR-006 | Luật Firestore, ExportPolicy | ADR-004, ADR-014, mục 11 | Covered |
| NFR-007 | FTS5, truy vấn đồ thị trong bộ nhớ | ADR-010, ADR-003 | Covered |
| NFR-008 | Cấu hình Gradle | ADR-016 | Covered |
| NFR-009 | Package lõi | ADR-002, ADR-015 | Covered |
| NFR-010 | Firebase gói Spark | ADR-001, ADR-003 | Covered |
| NFR-011 | Schema, ExportPolicy, luồng ghi âm, chính sách riêng tư | ADR-003, ADR-014, mục 11 | Covered |
| NFR-012 | Phát hành, `site/` | ADR-016 | Covered |
| NFR-013 | Lõi lịch, content pipeline | ADR-009, ADR-017 | Covered |
| NFR-014 | CI/CD, Git | ADR-015, ADR-016 | Covered |
| NFR-015 | BackupService | ADR-012 | Covered |

### NFR categories (theo checklist BMAD)
- **Performance:** NFR-007; mục tiêu latency p95 < 1 s (mở gia phả 200 người), p95 < 0,3 s (tra cứu); không cần caching mạng vì mọi đọc là cục bộ.
- **Scalability:** gói Spark chịu 50.000 người dùng hoạt động/tháng, 1 GiB lưu trữ, 20.000 lượt ghi/ngày (Bảng 4.3). Mỗi tài khoản giữ 2 bản nén nên tải tăng tuyến tính theo số người dùng; khi vượt thì chuyển sang gói Blaze (R8). Ứng dụng không có máy chủ nên không cần horizontal scaling.
- **Security:** mục 11; authentication, authorization theo uid, encryption tệp .nepnha.
- **Reliability:** NFR-001, NFR-004, NFR-015; backup nguyên tử ở mức bản.
- **Availability:** ngoại tuyến (NFR-003); monitoring qua Android vitals.
- **Maintainability:** module boundaries (ADR-002, ADR-008), documentation `docs/modules/*.md`.

### Detailed NFR notes (per driver)
- **NFR-001:** bài quét 146.828 lượt chạy trong CI; nếu mất quá 60 s thì tách thành job riêng chỉ chạy khi `core/lib/src/calendar/**` thay đổi.
- **NFR-007:** `FamilyGraph` dựng trong bộ nhớ từ một truy vấn; không truy vấn đệ quy theo từng nút.

---

## 8. Technology Stack

| Lớp | Công nghệ | Rationale |
|---|---|---|
| UI | Flutter 3.x stable, Material 3 | Đã chọn trong thuyết minh; một codebase; nhóm đã quen |
| State | flutter_riverpod + riverpod_generator | ADR-005; dễ test, ít boilerplate |
| Routing | go_router | ADR-018 |
| Lõi | Dart 3 thuần (sealed class, records) | ADR-002 |
| CSDL | drift + sqlite3_flutter_libs (có FTS5) | ADR-003, ADR-010; truy vấn có kiểu |
| Auth, sao lưu | firebase_auth, cloud_firestore (gói Spark) | ADR-004, ADR-012, NFR-010 |
| Nhắc | flutter_local_notifications, timezone | ADR-011 |
| Ghi âm | record, just_audio | FR-008 |
| PDF | pdf, printing, phông Noto Sans (có dấu tiếng Việt) | FR-018 |
| Nén, mã hóa | archive, cryptography + cryptography_flutter | ADR-012, ADR-013 |
| Chia sẻ, lịch | share_plus; tệp .ics tự sinh | FR-015, FR-018 |
| Kiểm thử | test, flutter_test, Firebase Emulator Suite + @firebase/rules-unit-testing | ADR-016 |
| CI | GitHub Actions | ADR-016 |

---

## 9. Trade-off Analysis

### Trade-off: Dữ liệu gốc trên máy và Firestore chỉ để sao lưu
- **Benefit:** chạy ngoại tuyến, chi phí 0, riêng tư. **Cost:** không đồng bộ tức thời, đổi máy phải khôi phục. **Chosen because** NFR-003, NFR-010 là bắt buộc.

### Trade-off: Exact alarm hay inexact
- **Benefit (inexact fallback):** không cần quyền nhạy cảm, dễ qua xét duyệt Play. **Cost:** có thể lệch vài phút đến vài giờ. **Chosen because** nhắc theo ngày; NFR-004 đo là "đúng ngày".

### Trade-off: Tự cài lịch âm
- **Benefit:** đúng múi giờ theo thời kỳ, không vướng giấy phép phi thương mại. **Cost:** nhóm tự kiểm thử, tự bảo trì. **Mitigation:** quét toàn bộ, bộ ca có đáp án, nhãn "chưa kiểm chứng".

### Trade-off: FTS5 thay vì tìm kiếm ngữ nghĩa
- **Benefit:** không trả lời bịa, chạy ngoại tuyến, < 0,3 s. **Cost:** chỉ trả lời câu đã có thẻ. **Chosen because** FR-012 và nguyên tắc "câu chưa có nguồn thì không trả lời".

### Trade-off: Chia module theo người sở hữu
- **Benefit:** gần như không xung đột Git, chạy song song tối đa. **Cost:** một tính năng có phần lõi (TV1) và màn hình (TV2) cần bàn giao interface. **Mitigation:** chốt contract sớm, dùng fake cho tới khi có bản thật.

---

## 10. Deployment Architecture

### Environments
| Env | Firebase | App | Dùng cho |
|---|---|---|---|
| local | Emulator Suite (auth, firestore) | debug | Phát triển, test luật |
| dev | dự án `nepnha-dev` (Spark) | debug/profile | Thử trên máy thật |
| prod | dự án `nepnha` (Spark) | release đã ký | Play: internal → closed testing → production (sau 28/12) |

### Topology
Điện thoại Android ⇄ (HTTPS, Firebase SDK) ⇄ Firebase Authentication + Cloud Firestore. Trang tĩnh `site/` (chính sách riêng tư, yêu cầu xóa tài khoản) chạy trên GitHub Pages.

### Strategy
- **CI:** ADR-016. **Phát hành:** tag `v1.0.N` → `release.yml` dựng AAB đã ký → TV2 tải lên kênh internal, kiểm tra nhanh trên 3 máy → đẩy sang closed testing. **Hạn:** bản closed đầu tiên trước 11/12/2026; trong đợt thử, mỗi tuần một bản, lỗi mức chặn sửa trong ≤ 48 giờ.
- **Rollback:** đẩy lại AAB trước đó với version code cao hơn. Mỗi migration CSDL phải có test nâng cấp từ schema trước.
- **Secrets:** khóa upload, `google-services.json` của prod lưu trong GitHub Secrets. File của dev được commit (không phải bí mật, nhưng chỉ dành cho dự án dev).
- **Giám sát:** Android vitals (crash, ANR) trên Play Console; người thử phản hồi qua form.

---

## 11. Security Architecture (Enterprise)

### Mô hình đe dọa (STRIDE rút gọn)
| Mối đe dọa | Tài sản | Biện pháp | Kiểm chứng |
|---|---|---|---|
| Đọc bản sao lưu của người khác (Information disclosure) | Firestore | Luật theo uid (ADR-004) | TC05 trên Emulator, trong CI |
| Giả mạo tài khoản (Spoofing) | Auth | Firebase Auth; mật khẩu ≥ 8 ký tự; email đã xác minh mới được sao lưu | TC01, TC02 |
| Lộ thông tin người còn sống khi chia sẻ | PDF, .nepnha | ExportPolicy bắt buộc (ADR-014) | TC20, TC22 |
| Mất máy, lộ tệp .nepnha đầy đủ | Tệp | AES-256-GCM + PBKDF2 (ADR-013) | Test giải mã sai mật khẩu |
| Lộ dữ liệu qua Android Auto Backup | family.db | `allowBackup=false` | Rà manifest |
| Lạm dụng hạn mức Spark (DoS) | Firestore | Chỉ ghi khi email đã xác minh; ghi trong nhánh của chính mình; giữ 2 bản | Rà luật |
| Lộ khóa ký, cấu hình prod | Repo | GitHub Secrets; không commit | Rà PR |
| Không xóa được dữ liệu (yêu cầu pháp lý, Play) | Tài khoản | Xóa trong ứng dụng và qua web (ADR-004) | TC06 |

### Quyền Android (tối thiểu)
`POST_NOTIFICATIONS` (xin khi bật nhắc), `RECORD_AUDIO` (xin khi bấm ghi âm), `RECEIVE_BOOT_COMPLETED`, `SCHEDULE_EXACT_ALARM` (tùy chọn), `INTERNET`. Không dùng quyền vị trí, danh bạ, `USE_EXACT_ALARM`.

### Tuân thủ (NFR-011, NFR-012)
Chính sách riêng tư liệt kê: email, họ tên (Firebase Auth); dữ liệu chữ của gia phả khi người dùng sao lưu (mã hóa khi truyền, xóa được); ảnh và ghi âm chỉ ở trên máy. Khai báo An toàn dữ liệu trên Play khớp với danh sách này. Không SDK quảng cáo hay theo dõi.

---

## 12. Future Considerations

- Chuyển sang gói Blaze: Cloud Storage cho ảnh, ghi âm; Cloud Functions xóa dữ liệu theo yêu cầu gửi từ web.
- Đồng bộ nhiều người (CRDT hoặc Firestore làm nguồn chính) — cần ADR mới thay ADR-003.
- iOS: lõi Dart dùng lại nguyên; phần nhắc cần ADR riêng.
- Revisit ADR-011 nếu thử 3 hãng thấy nhắc lệch quá 2 giờ; revisit ngưỡng của ADR-010 sau thử nghiệm kín.

---

## Appendix

### Glossary
Xem `project-context.md › Glossary`.

### References
Thuyết minh chi tiết (16/11/2026), Chương 2.2, 3, 4, 5; `prd.md` v1.0; `docs/planning/PROJECT_PLAN.md`.

### Document History
| Version | Date | Changes |
|---|---|---|
| 1.1 | 2026-11-28 | ADR-005, ADR-007: provider và chuỗi theo từng tính năng (tránh xung đột scope) |
| 1.0 | 2026-11-28 | Bản đầu: 18 ADR, coverage matrix FR-001…FR-024, NFR-001…NFR-015, Security và DevOps (Enterprise) |
