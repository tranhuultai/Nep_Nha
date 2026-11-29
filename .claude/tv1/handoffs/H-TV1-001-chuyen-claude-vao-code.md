# Yêu cầu bàn giao H-TV1-001 — Chuyển `.claude/` vào `Code/.claude/`

- **Ngày:** 2026-11-29
- **Từ:** TV1 · phiên chính · setup/tv1-agents
- **Gửi:** TV2 (Huỳnh Văn Tại) — đồng sở hữu cấu hình agent
- **Loại:** thay đổi cấu trúc repo (cần cả hai duyệt)
- **Mức độ:** không chặn (hai hệ thống agent đang chạy được ở gốc repo)

## Bối cảnh
decision-log.md (29/11) chốt: toàn bộ dự án, gồm `.claude/` và `CLAUDE.md`, nằm trong `Code/`, Claude Code mở từ `Code/`. PR #1 đặt `.claude/` ở gốc repo. Hiện cả `.claude/tv2/` và `.claude/tv1/` đều ở gốc repo và chạy đúng khi mở Claude Code ở gốc repo.

## Đề xuất
Một PR riêng do hai người duyệt, làm sau khi PR planning và PR tv1-agents đã merge:
1. `git mv .claude Code/.claude` (agents, tv1/, tv2/, .gitignore).
2. Không cần sửa lệnh hook: `"$CLAUDE_PROJECT_DIR/.claude/<tv>/guard_scope.py"` vẫn đúng khi mở Claude Code từ `Code/`.
3. **Phải sửa `.claude/tv2/audit_scope.py`**: `git status --porcelain` luôn in đường dẫn tính từ gốc repo, kể cả khi chạy trong `Code/`. Bản hiện tại ghép `root + đường dẫn`, nên khi gốc là `Code/` sẽ ra `Code/Code/...`: file nào trong `git status` cũng bị coi là "đã xóa" (bỏ qua lọc mtime), còn `.github/...`, `README.md` bị quy nhầm vào `Code/`. Đã kiểm bằng repo thử ngày 29/11. Cách sửa: lấy `git rev-parse --show-toplevel` rồi ghép với gốc repo (bản TV1 `.claude/tv1/audit_scope.py` đã sửa theo cách này, có test).
4. `guard_scope.py` của TV2: khi gốc là `Code/` thì `.github/` và `README.md` nằm ngoài gốc nên bị chặn cho mọi agent, quyền `^\.github/`, `^readme\.md$` của tv2-devops-release thành vô hiệu. Đúng ý decision-log (người dùng ghi hai nơi này), chỉ cần cập nhật team-rules và test.
5. Cập nhật câu chữ: team-rules (TV1, TV2) "chạy từ gốc repo" → "chạy từ `Code/`"; integration-checklist "mở phiên tại thư mục repo" → "tại `Code/`".
6. `.claude/settings.local.json` của mỗi máy: trên Windows file này nằm cạnh thư mục phiên chạy, nên phải chuyển tay sang `Code/.claude/` trên từng máy.
7. Mở VS Code tại thư mục `Code/` (không phải gốc repo), vì `.claude/settings.json` và hook chỉ đọc từ thư mục làm việc của phiên, không đọc thư mục cha.

## Căn cứ
decision-log.md 29/11 "Cấu trúc thư mục"; project-context.md "Quy ước đường dẫn"; tài liệu Claude Code (settings đọc từ thư mục làm việc chính của phiên).

## Trạng thái
- [x] Người dùng (TV1) đã duyệt gửi (29/11/2026, gửi kèm trả lời D1–D12 trong PR #1)
- [ ] TV2 đã nhận
- [ ] TV2 đã xử lý (link PR)
