# PRD Addendum — Nếp Nhà

**Companion to:** `prd.md`
**Version:** 1.0
**Date:** 2026-11-28

> Ghi chú tràn của PRD. Nguồn sự thật về *cái gì* vẫn là `prd.md`; các quyết định nằm ở `decision-log.md`.

---

## Open Questions

| # | Question | Owner | Needed By | Status |
|---|----------|-------|-----------|--------|
| Q1 | Mã hóa tệp .nepnha "Sao lưu của tôi" bằng gì (zip AES-256 hay AES-GCM với khóa sinh từ mật khẩu)? | TV2 (TV1 duyệt) | 13/12/2026 | open → giao cho `bmad-architecture` |
| Q2 | Trạng thái thật của S2 (khung app, lõi lịch, gia phả, tài khoản, 10 thẻ, tài khoản Play)? | TV1, TV2 | 30/11/2026 | open — cần repo |
| Q3 | Ngày bảo vệ chính thức (dự kiến 28/12/2026)? | TV1 | 06/12/2026 | open |
| Q4 | Sách bậc B nào dùng cho văn khấn và đối chiếu xưng hô? | TV1 | 06/12/2026 | open |
| Q5 | Ba hãng máy thật nào được dùng để kiểm thử nhắc? | TV2 | 06/12/2026 | open |

---

## Deferred Requirements (parked, not cut)

- **FR-019…FR-024:** phần làm thêm, đã ghi trong `prd.md` ở mức COULD — *lý do:* quy tắc 6.4.1 (chỉ làm khi mọi mục đã đạt mức tối thiểu).
- **Đồng bộ nhiều máy, nhiều người cùng sửa:** *lý do:* ngoài phạm vi; gói Spark.
- **Ảnh, ghi âm sao lưu lên đám mây:** *lý do:* gói Spark không có Cloud Storage.

---

## Kịch bản theo trạng thái S2 (lấy từ `docs/planning/PROJECT_PLAN.md`)

- **Kịch bản A — S2 đạt** (mỗi người tồn ≤ 10 h): S3–S4 xếp 90,75 h (TV1) và 92,75 h (TV2) trên năng lực 126 h/người, dự phòng 20 % = 25,2 h/người.
- **Kịch bản B — S2 chưa xong:** phần tồn tối đa 55 h (TV1) và 49,5 h (TV2). Vượt khoảng còn trống cộng nửa dự phòng thì báo giảng viên trong tuần 30/11–06/12 (quy tắc 6.4.4), kèm mức thay thế: mỗi chủ đề ≥ 3 thẻ; văn khấn chỉ đời cha mẹ, ông bà; .nepnha chỉ chế độ "Sao lưu của tôi"; PDF dạng danh sách theo đời.

---

## Bản đồ mã yêu cầu thuyết minh → PRD

FR-01…FR-18 → FR-001…FR-018 (giữ số); NFR-01…NFR-10 → NFR-001…NFR-010 (giữ số). Mới: FR-019…FR-024 (COULD, phần làm thêm mục 6.4.2), NFR-011…NFR-015 (Enterprise: tuân thủ dữ liệu cá nhân, chính sách Google Play, bản quyền nội dung, vận hành/phát hành, khả năng khôi phục). Ca kiểm thử TC01…TC22 và quy tắc BR-01…BR-11 giữ nguyên mã của thuyết minh.
