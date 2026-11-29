# CLAUDE.md — Nếp Nhà

Ứng dụng Android gia phả, lịch giỗ âm lịch, tra cứu phong tục có nguồn. Flutter + Firebase (gói Spark). Nhóm 2 người: TV1 Trần Hữu Tài, TV2 Huỳnh Văn Tại.

## Đọc trước khi làm
- `bmad-output/project-context.md` — ràng buộc và quy ước đường dẫn.
- `bmad-output/architecture.md` — 18 ADR; không làm trái ADR.
- `bmad-output/sprint-status.yaml` — story, owner, wave.
- `bmad-output/stories/<id>.story.md` — nhiệm vụ của bạn.

## Quy tắc
- Chỉ sửa file trong **Owned File/Module Scope** của story đang làm. Cần ngoài scope thì dừng và hỏi.
- Không sửa mục Acceptance Criteria, Dev Notes, Testing trong story (đã khóa).
- Lõi `packages/nepnha_core` là Dart thuần: không import Flutter, Firebase, drift.
- Toàn bộ dự án nằm trong `Code/`; luôn mở Claude Code từ `Code/`. Đường dẫn trong story tính từ `Code/` (xem project-context.md). Chỉ `.github/` và `README.md` ở gốc repo.
- Không commit `*.g.dart`, khóa API, `google-services.json` thật.
- Mỗi story một nhánh `story/<id>-<slug>`, một PR, CI xanh mới merge.
- TV2 dùng agent `tv2-*` trong `.claude/agents/`; luật chi tiết ở `.claude/tv2/team-rules.md`.
