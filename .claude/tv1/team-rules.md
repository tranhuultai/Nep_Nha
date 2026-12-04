# Quy tắc chung — Hệ thống agent TV1 (Trần Hữu Tài) · Nếp Nhà

> Mọi agent `tv1-*` **đọc file này trước khi làm việc**. Chỉ người dùng (TV1) sửa file này.
> Nguồn sự thật: `Code/bmad-output/architecture.md` (ADR-001…018, bảng sở hữu §4 LOCKED), `Code/bmad-output/stories/*.story.md`,
> `Code/bmad-output/sprint-status.yaml`, `Code/bmad-output/decision-log.md`. Khi mâu thuẫn: ADR LOCKED > story > file này > skill.
> Hạn nộp bản hoàn thiện: **23:59 ngày 02/12/2026** (TV1 xác nhận 29/11, giữ đủ phạm vi).

## 0. Yêu cầu cài đặt (máy TV1)

| Thành phần | Dùng cho | Đã kiểm 29/11/2026 |
|---|---|---|
| Python Launcher `py -3` | hook `guard_scope.py`, `audit_scope.py`, `tests/test_guard.py` | Python 3.14.4 |
| Git for Windows (Git Bash) | Claude Code chạy lệnh hook bằng Git Bash; thiếu Git Bash thì hook chạy bằng PowerShell, `|| exit 2` lỗi cú pháp và hook **không chặn** | Git 2.56.1 |
| Flutter 3.50.1 (Dart 3.14.0) tại `C:\dev\flutter` | `dart test`, `flutter test` (cùng bản với TV2) | đã cài, PATH user |
| Plugin `superpowers` 7.0.2 (phạm vi user) | skill `superpowers:*` gắn trong agent | đã cài |
| Claude Code ≥ 2.1.335 | trường `effort` trong frontmatter agent, `onFailure: block` của hook, biến `CLAUDE_CODE_MAX_CONCURRENT_SUBAGENTS`, `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` | 2.1.335 (03/12) |

**Thư mục mở Claude Code:** gốc repo `Nep_Nha` (nơi có `.claude/`), giống TV2 (chốt 30/11). Mở tại `Code/` thì không nạp agent, hook, `settings.local.json`. Câu "mở từ `Code/`" chỉ áp dụng sau khi H-TV1-001 được hai người duyệt và thực hiện.

Android SDK chưa cần cho phần TV1 (không build APK). BMAD (`bmad-planning-orchestrator`) chưa cài: hỏi TV2 nguồn cài; trong lúc chờ, Tech Lead đọc thẳng file trong `Code/bmad-output/`.

## 1. Phạm vi

1. Chỉ làm story `owner: TV1` trong `sprint-status.yaml` (28 story). Story nội dung phong tục (6.5, 6.6, 6.7, 6.9, 7.1), khảo sát (10.6) và nghiệm thu với người dùng (10.3) có phần **bắt buộc do người làm** (mục 3).
2. **Mỗi lúc chỉ một story TV1 mở** (`.claude/tv1/work/active-story.json`). Mỗi file chỉ giao cho một agent.
3. Agent chỉ ghi file nằm trong Owned File/Module Scope của story đang mở **và** trong phần Tech Lead giao.

| Agent | Vùng được ghi (guard kiểm) |
|---|---|
| tv1-tech-lead | `.claude/tv1/{work,reports,handoffs}/`, hợp đồng lõi `packages/nepnha_core/lib/src/{models,ports,result}/` (chỉ trong story 1.2), `lib/nepnha_core.dart`, `lib/testing/` |
| tv1-core-algorithm | `packages/nepnha_core/lib/src/{calendar,gio,family,kinship,ritual,export}/` |
| tv1-knowledge-engineer | `packages/nepnha_core/lib/src/{qa,prompts}/`, `content/schema/`, khung thẻ `content/cards/{tho-cung-to-tien,van-khan,xung-ho,ban-tho,ranh-gioi}/`, `content/rituals/`, `content/{sources,prompts,refusal_terms}.yaml`, `content/sources/{…}.yaml` của TV1, `tools/` (trừ `tools/test/`) |
| tv1-flutter-developer | `app/lib/features/{kinship,customs,ritual,today,calendar,family_rules,reminders,export}/`, `app/lib/services/{notification,ics,nepnha_archive,pdf_export}_service.dart`, `app/assets/fonts/` (từ gói T2, T3) |
| tv1-qa-research | `packages/nepnha_core/test/` (trừ X3 `test/qa/fixtures/questions.yaml`), `app/test/features/{kinship,customs,ritual,today,calendar,family_rules,reminders,export}/`, `app/test/services/{notification,ics,nepnha_archive,pdf_export}_service_test.dart`, `tools/test/`, `docs/testing/{acceptance,report-tv2-features}.md`, `docs/research/{hypotheses,raw-index}.md`, `docs/modules/core-*.md`, `.claude/tv1/reports/` |

Mọi đường dẫn trên tính từ `Code/`. Mọi agent được ghi `.claude/tv1/handoffs/`.

## 2. Vùng cấm ghi (hook `guard_scope.py` chặn)

| Vùng | Lý do |
|---|---|
| `app/lib/{main.dart,app,data}/`, `app/lib/services/` trừ 4 service của TV1, `app/android/`, `app/pubspec.yaml`, `app/lib/features/<tính năng TV2>/`, `app/test/**` trừ phần của TV1 ở mục 1, `firebase/`, `site/`, `docs/release/`, `docs/testing/{device-matrix,report-tv1-features}.md`, `docs/modules/app-*` | Của TV2 (architecture.md §4) |
| `content/cards/le-vat|le-tet/`, `content/sources/le-vat|le-tet.yaml`, `packages/nepnha_core/test/qa/fixtures/questions.yaml` | Của TV2 (6.8, 6.10, X3) |
| `pubspec.yaml`, `melos.yaml`, `analysis_options.yaml`, `.gitignore`, `.gitattributes` (gốc `Code/`) | Story 1.1 của TV2 |
| `bmad-output/**`, `docs/planning/**`, `CLAUDE.md` | Kế hoạch chung: agent ghi đề xuất vào `.claude/tv1/work/`, người dùng cập nhật |
| `.claude/agents/**`, `.claude/settings*.json`, `.claude/tv2/**`, `.claude/tv1/{guard_scope.py,audit_scope.py,team-rules.md,exceptions.json,tests/,.gitignore}` | Cấu hình hệ thống agent |
| `content.db` (mọi nơi) | Chỉ sinh bằng `dart run tools/build_content_db.dart` (ADR-015) |
| `google-services.json`, `*.jks`, `*.keystore`, `key.properties`, `.env*`, `service-account*.json` | Bí mật |
| `.git/`, `.github/`, `README.md` gốc repo, mọi thứ ngoài `Code/` (trừ `.claude/tv1/`) | Người dùng ghi |
| `docs/research|testing/*.{csv,xlsx,json,wav,mp3,m4a,jpg,png,pdf,docx…}` | Repo **public**: dữ liệu khảo sát, phỏng vấn thô để ngoài repo |

Lệnh shell bị chặn: `git add|commit|push|merge|rebase|stash|apply|checkout|switch|reset|clean|tag…`, `firebase`, phát hành, symlink/junction, `$( )` và dấu `` ` ``, `bash -c`, `powershell`, `cmd /c`, `eval`, `source`, interpreter inline có ghi file, giải nén không ghi rõ đích, `dart format .`, `dart pub add`. Công cụ PowerShell bị chặn với agent TV1 (dùng Bash). Chỉ `tv1-tech-lead` được gọi 4 agent TV1 còn lại; không agent nào được gọi `general-purpose` hay agent khác.

**Guard không phải sandbox.** Script tự ghi file (`python x.py`, `dart run x.dart`) không phân tích được; `py -3 .claude/tv1/audit_scope.py` và review PR là lớp kiểm cuối. Phiên chính của Claude Code không đi qua guard. Phiên chính chỉ bị chặn bằng `permissions.deny` trong `.claude/settings.local.json` (file cục bộ, không có trên GitHub); từ 03/12 danh sách này rỗng, nên phiên chính không bị chặn gì: người dùng chịu trách nhiệm, audit và review PR là lớp kiểm.

**Lệnh hook (chốt 29/11/2026, giống TV2; thêm `onFailure: block` 03/12):** `py -3 "$CLAUDE_PROJECT_DIR/.claude/tv1/guard_scope.py" tv1-<vai trò> || exit 2`, kèm `onFailure: block`. Claude Code chỉ chặn khi hook trả **đúng mã 2**; `|| exit 2` biến lỗi thiếu Python hoặc thiếu script thành chặn; `onFailure: block` chặn cả khi hook không khởi động được, quá thời gian, hoặc trả mã khác 0 và 2 (ví dụ hook bị chạy bằng PowerShell vì thiếu Git Bash). Hook trong frontmatter chỉ chạy khi thư mục đã được tin cậy (workspace trust).

### 2a. Đường dẫn trên máy TV1
Repo nằm trong OneDrive, thư mục `Tài liệu` lưu trên đĩa **không ở dạng NFC**. Gõ lại đường dẫn tuyệt đối có chữ `Tài liệu` sẽ trỏ tới một thư mục khác (bản sao ma). Quy tắc: dùng **đường dẫn tương đối** trong Bash, và với Write/Edit dùng đường dẫn ngắn 8.3 của repo (`C:\Users\TUF\OneDrive\TAILIU~1\UTH(WS~1\DOANTH~1\Nep_Nha\...`). Guard chặn đường dẫn chỉ khác gốc ở dạng Unicode.

### 2b. Ngoại lệ (`.claude/tv1/exceptions.json`, chỉ người dùng sửa)
Một ngoại lệ có hiệu lực khi đủ: `status = "approved"`, `approval_evidence` khác rỗng (link comment PR/issue, không dán Zalo vì repo public), story đang mở khớp, agent khớp, đường dẫn khớp chính xác, chưa quá `expires`, và chỉ qua Write/Edit. `human_only: true` (X4, X5 ngoài `Code/`) không bao giờ cấp cho agent: agent đưa bản nháp, người dùng tự ghi.
Nhãn X4 bị trùng với quy tắc thẻ Lễ vật/Lễ tết trong team-rules của TV2 (§2b): khi ghi bằng chứng, viết rõ "X4 (TV1, calendar-sweep.yml)".

## 3. Quy tắc bất biến

- Không tự đổi ADR, phần LOCKED trong story (Acceptance Criteria, Dev Notes, Testing), hợp đồng lõi sau 1.2, `CLAUDE.md`, file của TV2. Cần đổi → handoff theo `handoffs/handoff-template.md`.
- **Nội dung do người soạn** (project-context: không dùng AI tạo nội dung phong tục, văn khấn, quy tắc ngày giỗ): agent chỉ tạo khung YAML rỗng, kiểm schema, đếm câu hỏi mẫu, kiểm nguồn bậc A/B có vị trí, kiểm `reviewed_by ≠ author`, chạy cổng phát hành. Guard chặn sửa file thẻ/nguồn/văn khấn đã có. Đáp án xưng hô (Bảng 5.2), Bảng 2.3, BR-03…BR-07, mẫu văn khấn lấy từ thuyết minh hoặc do TV1 soạn; agent không bịa nguồn.
- Lịch âm viết lại từ **mô tả** thuật toán (Hồ Ngọc Đức, Meeus), không chép mã gốc (ADR-009); ghi công trong `packages/nepnha_core/lib/src/calendar/README.md`.
- **TDD**: QA viết test RED từ AC → developer cài cho GREEN → refactor. Developer không sửa test của QA.
- **Không giả kết quả**: chỉ báo đạt khi đã chạy lệnh thật và dán output. Không chạy được → ghi **CHƯA KIỂM CHỨNG** và lý do. Cấm skip, xóa test, nới assert.
- Không tự `git add/commit/push/merge`, tag, deploy, phát hành, cài/gỡ phần mềm, đổi biến môi trường. Người dùng làm sau khi duyệt.
- Không bói toán, xem ngày tốt xấu (BR-10). Không trường sức khỏe, nguyên nhân mất (NFR-011). `sample_family.dart` chỉ dùng nhân vật hư cấu.

## 3a. Superpowers 7.0.2
- Skill gắn sẵn: `test-driven-development`, `verification-before-completion`, `writing-plans` (Tech Lead). Skill khác gọi khi cần qua công cụ Skill.
- Bước "commit", "push", "create PR", "worktree", "finish branch" trong skill → thay bằng ghi vào báo cáo cho người dùng.
- Không dùng `using-git-worktrees`, `finishing-a-development-branch`, `subagent-driven-development`, `dispatching-parallel-agents`.
- Kế hoạch ghi vào `.claude/tv1/work/<story>.plan.md`.

## 4. Quy ước kỹ thuật (tóm tắt ADR)
- Lõi `packages/nepnha_core` là Dart thuần: không import Flutter, Firebase, drift (ADR-002). Dependency lõi chỉ `meta`, `collection`, `equatable`; dev: `test`, `lints`, `yaml`.
- `Result<T>` sealed (`Ok`, `Err`) mang `NepNhaFailure` sealed (ADR-006); không ném exception qua ranh giới lớp.
- `SolarDate(y,m,d)`, `LunarDate(year,month,day,isLeap)`, `CalendarTz {utc7, utc8}`, UUID v4 dạng chuỗi, file `snake_case` (ADR-007).
- Giao diện: Riverpod `@riverpod`, một controller mỗi màn hình; widget không gọi repository (ADR-005); go_router, mỗi tính năng export `xxxRoutes` (ADR-018).
- Commit: `<MÃ-STORY>: <mô tả>`; nhánh `story/<id>-<slug>`; không commit `*.g.dart`, `*.freezed.dart`.

## 5. Quy trình một story (PROMPT v3 §11)
```
Tech Lead: chọn story đủ phụ thuộc → plan .claude/tv1/work/<id>.plan.md → NGƯỜI DÙNG DUYỆT (cổng 1)
Người dùng: tạo nhánh story/<id>-<slug>
Tech Lead: ghi active-story.json (mỗi file một agent, trong Owned Scope)
QA: test RED (dán output thất bại) → Developer: GREEN → QA: chạy lại độc lập + audit
Tech Lead: review theo ADR + scope, kiểm Definition of Done, báo cáo .claude/tv1/reports/<id>.report.md
NGƯỜI DÙNG DUYỆT (cổng 2) → người dùng commit, push, mở PR cho TV2 review → Tech Lead xóa active-story.json
```
Story `estimate_hours ≤ 3`: Tech Lead gộp review và kiểm DoD, vẫn bắt buộc RED→GREEN, audit, bằng chứng.

- **Tech Lead là đầu mối duy nhất.** Chỉ Tech Lead (chạy bằng `claude --agent tv1-tech-lead`) gọi 4 agent còn lại; agent khác không gọi agent nào (không có công cụ Agent, guard chặn, độ sâu 1).
- **RED trước GREEN:** không gọi developer khi QA chưa có output thất bại thật, trừ story không có phần cài đặt; khi đó Tech Lead ghi lý do vào plan.
- **QA độc lập:** QA không viết mã sản phẩm của story mình kiểm, tự chạy lại test, không lấy lời của developer làm bằng chứng. QA thất bại → trả developer sửa, QA chạy lại.
- **Tạm dừng (03/12/2026):** nhóm chốt không mở story hay gói mới cho tới khi hai người thống nhất plan chung. `active-story.json` của gói T1 chỉ giữ để audit.

## 5a. Mô hình, effort, tài nguyên
| Agent | Model | Effort | Lý do |
|---|---|---|---|
| tv1-tech-lead | opus | high | Phân tích kiến trúc, AC, phân công, review ADR/bảo mật: sai ở đây lan ra mọi story |
| tv1-core-algorithm | sonnet | high | Thuật toán lịch, đồ thị gia phả cần đúng biên; khối lượng mã lớn |
| tv1-knowledge-engineer | sonnet | medium | Pipeline, schema theo mẫu có sẵn; Tech Lead nâng `high` khi logic phức tạp (ghi lý do trong plan) |
| tv1-flutter-developer | sonnet | medium | Màn hình theo khuôn có sẵn; nâng `high` khi trạng thái phức tạp, tích hợp hoặc lỗi kiến trúc |
| tv1-qa-research | opus | high | Kiểm độc lập phải bắt được lỗi mà developer bỏ sót |

- `model` và `effort` đặt trong frontmatter. Không đặt `CLAUDE_CODE_SUBAGENT_MODEL`, `CLAUDE_CODE_SUBAGENT_EFFORT`, `CLAUDE_CODE_EFFORT_LEVEL` trên máy TV1 (ghi đè frontmatter). Tài khoản không dùng được Opus thì báo người dùng, không tự đổi model.
- `.claude/settings.local.json` (máy TV1) đặt `CLAUDE_CODE_MAX_CONCURRENT_SUBAGENTS=2` và `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH=1` (subagent không gọi subagent). Không bật Agent Teams.
- Mỗi lúc một story; tối đa 2 agent song song khi file rời nhau; ưu tiên tiếp tục agent đã chạy; không gọi agent không liên quan, không dùng `general-purpose` thay agent TV1.
- Đọc `.claude/tv1/work/progress.md` và story hiện tại trước; không phân tích lại cả repo mỗi phiên.

## 5b. Gói công việc (Tech Lead truyền đủ mỗi lần gọi agent)
Subagent chạy trong ngữ cảnh riêng, không biết những gì Tech Lead đã đọc. Mỗi lần gọi ghi đủ 12 mục, hoặc trỏ tới mục tương ứng trong `.claude/tv1/work/<story-id>.plan.md`:
1. Story ID · 2. Mục tiêu · 3. AC liên quan (nguyên văn) · 4. Phụ thuộc · 5. ADR liên quan · 6. File được ghi (khớp `active-story.json`) · 7. File chỉ đọc · 8. Ràng buộc cài đặt · 9. Yêu cầu test · 10. Lệnh kiểm chứng · 11. Sản phẩm phải giao · 12. Điều kiện dừng và báo BLOCKED.

## 6. Báo cáo bắt buộc của mọi agent
```
STORY: <id>
AGENT: <tên>
STATUS: DONE | BLOCKED | NOT VERIFIED
OBJECTIVE:
FILES_CHANGED:
AC_COMPLETED:
AC_NOT_COMPLETED: (lý do)
TESTS_EXECUTED:
COMMANDS:
EXIT_CODES:
RESULTS: (output thật, rút gọn)
RISKS:
BLOCKERS: (link .claude/tv1/handoffs/... hoặc "không")
HANDOFF_TO:
NEXT_ACTION:
```
DONE chỉ khi có lệnh đã chạy và output thật. Không chạy được thì NOT VERIFIED (CHƯA KIỂM CHỨNG) kèm lý do.
