# Project Context — Nếp Nhà

> The project **constitution**. This document is loaded by every BMAD planning skill
> so they all share the same ground truth. Keep it tight, current, and authoritative.
> When a major decision changes scope, update this file and append the change to
> `decision-log.md`.

- **Track:** enterprise  _(quick-flow | bmad-method | enterprise)_
- **Created:** 2026-11-28T14:11:25Z

---

## Project Goal

Xây dựng ứng dụng Android **Nếp Nhà** (gia phả nhiều đời, lịch giỗ theo âm lịch đúng thời kỳ và vùng, tra cứu phong tục có nguồn kiểm duyệt) đúng 10 mục của phiếu đăng ký đồ án Công nghệ phần mềm, cộng tài khoản và sao lưu do nhóm đề xuất. **Thành công** = mọi tiêu chí tối thiểu ở Bảng 5.6 của thuyết minh đạt trước khi đóng băng mã 23/12/2026; thử nghiệm kín trên Google Play đủ ≥12 người × 14 ngày đến 27/12/2026; bảo vệ dự kiến 28/12/2026.

## Primary Users

- **Người lo việc giỗ** trong gia đình: cần biết đúng ngày giỗ âm lịch (kể cả người mất trước 1976 khi lịch hai miền khác nhau), được nhắc trước để chuẩn bị.
- **Con cháu trẻ tuổi**: muốn ghi lại lời ông bà nhưng không biết hỏi ai, hỏi gì; cần biết cách xưng hô và phong tục có nguồn.
- **Người lớn tuổi**: người kể và người xác nhận thông tin; cần chữ to, nút lớn, độ tương phản cao.

## Scope

- Nhóm 1 — Gia phả và lời dặn của ông bà: 1.1 gia phả nhiều đời + ngày mất theo lịch đúng thời kỳ/vùng; 1.2 ghi âm lời kể theo câu hỏi gợi ý; 1.3 xưng hô hai chiều theo vai vế và vùng miền.
- Nhóm 2 — Phong tục có nguồn kiểm chứng: 2.1 tra cứu, hỏi đáp; 2.2 chỉ nguồn bậc A, B; 2.3 ghi nguồn, vùng miền, lịch sử, câu thiếu nguồn không trả lời; 2.4 không bói toán, xem ngày.
- Nhóm 3 — Giữ và truyền nếp nhà: 3.1 lịch giỗ, lễ tết, nhắc; 3.2 văn khấn tự điền danh xưng; 3.3 xuất "Sổ gia phả – nếp nhà" (PDF, tệp .nepnha).
- Bổ sung: tài khoản email, sao lưu/khôi phục Cloud Firestore, xóa tài khoản.
- Yêu cầu: FR-01…FR-18, NFR-01…NFR-10, BR-01…BR-11, UC01…UC20, TC01…TC22 (thuyết minh, Chương 3 và 5).

## Core Constraints

- **Stack:** Flutter (Material 3) + Riverpod; SQLite qua drift; lõi nghiệp vụ Dart thuần không phụ thuộc Flutter/Firebase (NFR-09); Firebase Authentication (email + mật khẩu) và Cloud Firestore.
- **Chi phí:** chỉ dịch vụ có trong gói Spark (NFR-10); không Cloud Storage, không SMS; ảnh và ghi âm không lên đám mây.
- **Nền tảng:** Android, targetSdk 36 (NFR-08); chạy ngoại tuyến trừ tài khoản và sao lưu (NFR-03).
- **Thời gian:** S3 30/11–13/12, S4 14/12–23/12 (đóng băng mã 23/12), thử nghiệm kín 14/12–27/12, bảo vệ 28/12/2026.
- **Pháp lý, nội dung:** dữ liệu cá nhân thu thập tối thiểu, không trường sức khỏe hay nguyên nhân mất; nội dung phong tục chỉ dùng nguồn bậc A, B và người duyệt khác người soạn; không dùng AI tạo nội dung phong tục, văn khấn, quy tắc ngày giỗ; lịch âm viết lại từ mô tả thuật toán, không chép mã gốc.
- **Google Play:** tài khoản cá nhân phải thử nghiệm kín ≥12 người liên tục 14 ngày; có xóa tài khoản trong ứng dụng và qua trang web.

## Non-Goals

- Máy chủ riêng; đồng bộ tức thời nhiều máy, nhiều người cùng sửa; phiên bản iOS.
- Mọi nội dung bói toán, xem ngày giờ tốt xấu, tử vi, giải hạn (BR-10).
- Nội dung phong tục do AI sinh; hỏi đáp bằng mô hình ngôn ngữ.
- Phần làm thêm chỉ làm khi mọi mục đã đạt mức tối thiểu: sơ đồ cây đồ họa, chọn phần khi xuất sổ, tra xưng hô không cần cây, danh xưng bên ngoại, lịch cúng sau khi mất, Hỏi kịp xếp thứ tự.

## Key Stakeholders / Roles

- **TV1 — Trần Hữu Tài:** chủ sản phẩm (giữ phạm vi, tiêu chí nghiệm thu); lõi nghiệp vụ Dart, bộ kiểm thử lõi, thẻ phong tục, văn khấn, khảo sát, phỏng vấn, báo cáo.
- **TV2 — Huỳnh Văn Tại:** ứng dụng Flutter, dữ liệu, Firebase, tài khoản, sao lưu, nhắc, ghi âm, xuất sổ, thử máy thật, phát hành Google Play.
- Một nhóm 2 người; mỗi việc do một người chịu trách nhiệm, người kia review mã/duyệt thẻ. Giảng viên hướng dẫn quyết định khi phải thay đổi phạm vi đã đăng ký (quy tắc 6.4).

## Glossary

- **Ngày giỗ:** ngày âm lịch kỷ niệm ngày mất, tính từ ngày âm đã được gia đình xác nhận.
- **Lịch theo thời kỳ, vùng:** chọn múi giờ UTC+7 hay UTC+8 khi đổi ngày mất theo Bảng 2.3 (trước 1968, 1968–1975 Bắc/Nam, từ 1976).
- **Trạng thái ngày mất:** Chưa có / Ước lượng / Cần xác nhận / Đã xác nhận / Có dị bản (Hình 3.4).
- **Tiên thường:** lễ hôm trước ngày giỗ.
- **Nguồn bậc A, B:** văn bản nhà nước; sách được cấp phép, tạp chí khoa học. Bậc C (báo chí), D (web) không đủ để phát hành thẻ.
- **Thẻ (Card):** đơn vị nội dung tra cứu — một chủ đề, ≥3 cách hỏi, câu trả lời viết bằng lời của nhóm, nguồn kèm vị trí, vùng miền, lịch sử.
- **Danh xưng:** cách gọi người được cúng trong văn khấn (Hiển khảo, Hiển tỷ, Hiển tổ khảo…).
- **.nepnha:** tệp nén chứa CSDL gia đình, ảnh, ghi âm; hai chế độ "Sao lưu của tôi" và "Gửi họ hàng".
- **Nếp nhà:** quy tắc riêng của gia đình (tiên thường, cách giỗ khi mất ngày 30/tháng nhuận, lễ tết nhà làm, giờ nhắc).
- **TV1, TV2:** hai thành viên nhóm.

---

## Decision Thread

Running decisions live in [`decision-log.md`](./decision-log.md). The first entry is
the track choice from initialization. Consult it before making decisions that might
contradict earlier ones.

## Planning Status (count-based)

- **Track:** enterprise
- **Stories defined:** _(updated by sprint-planning / story creation)_
- **Stories remaining:** _(count-based delivery — no points, no velocity)_

_This document plans the work. Implementation is handed to external dev tools via
ready-for-dev story files; the planning plugin never writes or tests application code._

## Quy ước đường dẫn (chốt 29/11/2026, thay thế quy ước cùng ngày trước đó)

- **Toàn bộ dự án nằm trong thư mục `Code/`**: `app/`, `packages/`, `content/`, `tools/`, `bmad-output/`, `docs/`, `.claude/`, `CLAUDE.md`, `pubspec.yaml`, `melos.yaml`.
- Đường dẫn trong `stories/*.story.md` tính từ `Code/`. Ví dụ `app/lib/main.dart` nghĩa là `Code/app/lib/main.dart`.
- Claude Code luôn được mở từ thư mục `Code/`, nên `$CLAUDE_PROJECT_DIR` = `Code/` và guard, audit tính đường dẫn từ đó, không cần tiền tố `Code/`.
- Hai ngoại lệ ở **gốc repo** (ngoài `Code/`): `.github/` (GitHub chỉ đọc workflow ở gốc; mọi workflow phải khai báo `working-directory: Code`) và `README.md`. Guard dưới `Code/` không kiểm soát được hai nơi này, nên việc ghi vào đó phải do con người duyệt (xem X4, X5).
- Thư mục `Doc/`, `Slides/`, `Extra/` của mẫu môn học giữ nguyên ở gốc repo; tài liệu nộp cho giảng viên đặt ở `Doc/`.
