# Yêu cầu bàn giao H-TV1-002 — Lệnh shell lọt qua guard của TV2

- **Ngày:** 2026-11-29
- **Từ:** TV1 · phiên chính · setup/tv1-agents
- **Gửi:** TV2 (Huỳnh Văn Tại) — chủ sở hữu `.claude/tv2/guard_scope.py`
- **Loại:** lỗi tìm thấy khi đọc và chạy thử guard
- **Mức độ:** chính (agent TV2 có thể ghi vào vùng TV1 mà guard không chặn)

## Bằng chứng
Chạy `guard_scope.py` của PR #1 với JSON hook trên một gốc giả trong thư mục tạm (không chạy các lệnh thật), agent `tv2-qa-security`, story đang mở giao `app/test/features/today/`:

| Lệnh | Kết quả guard TV2 | Hậu quả nếu agent chạy |
|---|---|---|
| `echo $(touch packages/nepnha_core/lib/src/calendar/x.dart)` | cho qua | thay lệnh `$( )` ghi vào lõi TV1 |
| `git apply app/test/features/today/p.diff` | cho qua | bản vá sửa được mọi file, kể cả lõi |
| `tar -xf app/test/features/today/x.tar` | cho qua | giải nén vào thư mục hiện tại, ghi đè bất kỳ đâu |
| `dart format .` | cho qua | định dạng lại cả cây, gồm file của TV1 |
| `git add -A`, `git stash` | cho qua | stage cả repo; giấu thay đổi chưa commit của người khác |
| `bash -c "cp a packages/nepnha_core/x"` | chặn | (đúng) |

Ngoài ra (theo tài liệu Claude Code về subagent): danh sách trong ngoặc của `Agent(...)` trong frontmatter chỉ có hiệu lực khi agent chạy làm main thread (`claude --agent`); khi tv2-tech-lead chạy như subagent thì ràng buộc này không áp dụng, còn hook của TV2 không bắt công cụ `Agent`. Nghĩa là tv2-tech-lead có thể gọi `general-purpose` (không có guard).

## Đề xuất (chỉ mô tả, không kèm bản vá)
- Chặn `$( )` và dấu `` ` ``; chặn `git add|stash|apply|checkout|switch|reset|rm|mv|pull|clone`; `tar`/`unzip` bắt buộc `-C`/`-d`; `dart format`/`dart fix --apply` bắt buộc chỉ rõ file; chặn `bash -c`, `powershell`, `source`, `eval` khi đứng ở vị trí lệnh.
- Thêm `Agent|Task` vào matcher của hook và trong guard chỉ cho tv2-tech-lead gọi 4 agent `tv2-*`.
- Guard TV1 (`.claude/tv1/guard_scope.py`) đã làm các điểm trên, có 144 ca test trong `.claude/tv1/tests/test_guard.py`; TV2 có thể đối chiếu.

## Phương án tạm trong lúc chờ
TV1 không có quyền sửa file TV2. Lớp kiểm cuối vẫn là `audit_scope.py` và review PR.

## Trạng thái
- [x] Người dùng (TV1) đã duyệt gửi (29/11/2026, gửi kèm trả lời D1–D12 trong PR #1)
- [x] TV2 đã nhận (29/11/2026)
- [x] TV2 đã xử lý (29/11/2026, nhánh `fix/tv2-guard-holes`, test_guard 173/173 PASS; link PR: chờ mở)
