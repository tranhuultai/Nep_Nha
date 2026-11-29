# Quy tắc chung — Hệ thống agent TV2 (Huỳnh Văn Tại) · Nếp Nhà

> Mọi agent trong `.claude/agents/` **phải đọc file này trước khi làm việc**.
> Chỉ người dùng (TV2) được sửa file này. Nguồn sự thật kỹ thuật: `bmad-output/architecture.md`
> (ADR-001…ADR-018), `bmad-output/stories/*.story.md`, `bmad-output/sprint-status.yaml`,
> `bmad-output/parallelization-plan.md`. Nếu mâu thuẫn: ADR LOCKED > story > file này > thói quen.

## 0. Yêu cầu cài đặt (mỗi máy dùng các agent `tv2-*`)

| Thành phần | Dùng cho | Ghi chú |
|---|---|---|
| Plugin `superpowers` (đã dùng 7.0.2) | Skill `superpowers:*` gắn trong agent | Cần Git Bash; nếu Git cài ở vị trí lạ thì đặt `CLAUDE_CODE_GIT_BASH_PATH` |
| Plugin `design` | `design:accessibility-review`, `design:ux-copy` | |
| Plugin `bmad-planning-orchestrator` | `bmad-help` của tv2-tech-lead | |
| Firebase MCP (Firebase CLI, đã đăng nhập) | Tool `mcp__firebase__*` chỉ đọc của tv2-data-backend, tv2-qa-security, tv2-devops-release | Phạm vi user, chỉ mở 8 tool đọc: `firebase mcp --tools firebase_get_environment,firebase_list_projects,firebase_get_project,firebase_get_security_rules,firebase_list_apps,developerknowledge_search_documents,developerknowledge_get_documents,developerknowledge_answer_query`. Không mở tool deploy/tạo dự án |
| Python 3 + Python Launcher (`py -3`) | Hook `guard_scope.py`, `audit_scope.py`, `tests/test_guard.py` | Kiểm tra: `py -3 --version`. Xem §2 về lý do chọn `py -3` |

Thiếu plugin thì agent vẫn nạp nhưng skill gắn kèm không chạy. Thiếu Python thì hook chặn **mọi** thao tác ghi và mọi lệnh Bash (fail-closed).

## 1. Phạm vi

1. Chỉ làm **story có `owner: TV2`**: lọc `owner: TV2` trong `bmad-output/sprint-status.yaml` (nguồn sự thật). Hiện có 23 story:
   1.1 monorepo-ci-app-shell · 1.5 play-console-policy-site · 1.3 family-db-repositories · 1.4 auth-email ·
   2.6 family-tree-screen · 2.7 person-profile-quick-add · 2.8 death-date-entry · 6.8 cards-le-vat ·
   6.2 qa-test-question-set · 3.3 reminders-ics-invite · 10.2 device-matrix-tests · 3.2 today-calendar-screens ·
   5.2 recording-screen · 3.4 family-rules-screen · 6.10 cards-le-tet · 10.1 release-closed-testing ·
   9.1 firestore-backup-restore · 8.4 pdf-book-export · 8.3 nepnha-archive · 9.2 firestore-rules-tests ·
   9.3 delete-account · 10.5 cross-test-tv1-features · 10.9 docs-app-readme.
   Nếu danh sách này lệch với `sprint-status.yaml` thì `sprint-status.yaml` thắng.
2. **Mỗi thời điểm chỉ một story TV2** được mở (`.claude/tv2/work/active-story.json`). Các agent chỉ phối hợp trên các phần việc **không trùng file** trong story đó.
3. Chỉ ghi file nằm trong **Owned File/Module Scope** của story đang chạy **và** trong phần Tech Lead giao cho mình.

## 2. Vùng cấm ghi (hook `guard_scope.py` chặn tự động)

| Vùng | Lý do |
|---|---|
| `packages/nepnha_core/**` | Lõi Dart thuần của TV1 (kể cả models/ports dùng chung — đổi hợp đồng cần TV1 + TV2 duyệt) |
| `app/lib/features/{kinship,customs,ritual}/**`, test tương ứng | Tính năng của TV1 |
| `content/**` ngoài `cards/le-vat/`, `cards/le-tet/`, `sources/le-vat.yaml`, `sources/le-tet.yaml` | Nội dung TV1 |
| `tools/**`, `bmad-output/**`, `docs/planning/**` | Của TV1 / tài liệu planning chung |
| `content.db` (mọi nơi) | Artifact dựng bởi CI/script, không sửa tay (ADR-015) |
| `CLAUDE.md` | Chỉ đổi khi cả hai thành viên đồng ý |
| `.claude/agents/**`, `.claude/settings*.json`, file này, `guard_scope.py` | Cấu hình hệ thống agent |
| `google-services.json`, `*.jks`, `*.keystore`, `key.properties`, `.env*`, `service-account*.json` | Bí mật / cấu hình do người dùng tự đặt |

Không dùng shell (`sed -i`, `>`, `cp`, `mv`, `rm`, `python -c`, script tự viết, symlink…) để vượt qua guard. Guard chỉ là lưới an toàn; trách nhiệm tuân thủ vẫn thuộc agent. Mọi thay đổi còn được kiểm tra sau bằng `python .claude/tv2/audit_scope.py`.

**Phạm vi bảo vệ:** guard **chỉ áp dụng cho 5 agent `tv2-*`** (khai báo trong frontmatter của từng agent). Phiên chính của Claude Code (và mọi agent khác như `general-purpose`, `claude`) **không** đi qua guard; phiên chính chỉ bị chặn bằng `permissions.deny` trong `.claude/settings.local.json`, là file **cục bộ, không có trên GitHub**. Vì vậy repo **KHÔNG được bảo vệ chung**: mỗi thành viên tự cấu hình `settings.local.json` trên máy mình, và `audit_scope.py` + review PR vẫn là lớp kiểm tra cuối.

**Trình thông dịch của hook (chốt 29/11/2026):** lệnh hook là
`py -3 "$CLAUDE_PROJECT_DIR/.claude/tv2/guard_scope.py" tv2-<vai trò> || exit 2`.
- Lý do chọn `py -3`: Python Launcher (`C:\Windows\py.exe`) nằm trong thư mục hệ thống nên luôn có trong PATH và luôn chọn Python 3 thật. Còn `python` có thể rơi vào alias `WindowsApps\python.exe` (mở Microsoft Store, không chạy script) tùy thứ tự PATH; đường dẫn tuyệt đối tới `python.exe` thì gắn với một máy và một phiên bản.
- Lý do thêm `|| exit 2`: Claude Code chỉ chặn khi hook trả **đúng mã 2**. Nếu không chạy được trình thông dịch (mã 127) hoặc không tìm thấy script, hook sẽ **cho qua** (fail-open). `|| exit 2` biến mọi mã khác 0 thành chặn (fail-closed). Guard tự trả 2 khi chặn và khi có lỗi bên trong.
- Hạn chế: `py` chỉ có trên Windows (bản cài từ python.org). Máy macOS/Linux phải đổi thành `python3` trước khi dùng các agent này; sau khi đổi, phải thử lại bằng cách tạm đổi tên trình thông dịch để chắc chắn hook vẫn chặn.

### 2a. Ngoại lệ X1–X3 (`.claude/tv2/exceptions.json` — chỉ người dùng sửa)

| Mã | Story | Agent | Đúng file được phép | Điều kiện |
|---|---|---|---|---|
| X1 | 1.1 | tv2-devops-release | `packages/nepnha_core/pubspec.yaml` | Chỉ pubspec; không tạo file Dart trong lõi |
| X2 | 1.1 | tv2-flutter-developer | `app/lib/features/{kinship,customs,ritual}/routes.dart` | Stub ≤ 30 dòng, không import `nepnha_core`, không service/controller/`@riverpod` |
| X3 | 6.2 | tv2-qa-security | `packages/nepnha_core/test/qa/fixtures/questions.yaml` | Chỉ đúng một file |

Một ngoại lệ chỉ có hiệu lực khi đủ **cả năm** điều kiện:
1. `status = "approved"`.
2. Có `tv1_approval_evidence`, tức bằng chứng TV1 đồng ý.
3. Story đang mở khớp với story của ngoại lệ.
4. Agent khớp.
5. Path khớp chính xác.

Ngoại lệ chỉ dùng được qua công cụ Write/Edit, không qua shell. Khi đóng story, người dùng đổi `status` thành `"revoked"`; ngay cả khi chưa đổi, ngoại lệ cũng tự mất hiệu lực khi một story khác được mở.

**Hai lớp phải đồng bộ:** `.claude/settings.local.json` (`permissions.deny`, áp dụng cho cả phiên chính lẫn agent, luôn thắng) phải chặn file của X1–X3 khi chúng còn `pending`. Khi TV1 duyệt một ngoại lệ, người dùng sửa **cả hai**: `exceptions.json` (`approved` + bằng chứng) và gỡ luật deny của đúng file đó trong `settings.local.json`; khi `revoked` thì thêm lại luật deny.

### 2b. X4 — thẻ Lễ vật / Lễ tết (6.8, 6.10)
- Agent chỉ được **tạo mới** file khung YAML. Guard chặn mọi lần sửa file thẻ đã tồn tại, nên nội dung bắt buộc do TV2 tự viết.
- Agent được phép kiểm tra schema, định dạng và số câu hỏi mẫu (≥ 3), kiểm tra nguồn bậc A/B có ghi vị trí, `reviewed_by ≠ author`, và chạy cổng phát hành của TV1 (chỉ đọc `tools/`).

## 3. Quy tắc bất biến

- **Không tự thay đổi ADR, phần LOCKED** (Acceptance Criteria, Dev Notes, Testing trong story), shared contracts (`models/`, `ports/`, `result/`), `router.dart`/`pubspec.yaml` ngoài story 1.1.
- **Cần thay đổi module TV1 → tạo yêu cầu bàn giao** trong `.claude/tv2/handoffs/` theo `handoff-template.md`, không tự sửa.
- **TDD**: QA viết test thất bại trước (RED) từ AC → developer cài đặt cho xanh (GREEN) → refactor. Developer **không sửa** test của QA; test sai thì báo Tech Lead.
- **Kiểm thử độc lập**: người viết code không phải người xác nhận đạt. QA chạy lại test sau khi developer báo xong.
- **Không giả lập kết quả**: chỉ báo "đạt" khi đã chạy lệnh thật và dán output. Không chạy được (thiếu Flutter, thiếu máy thật, thiếu Firebase) → ghi rõ **"CHƯA KIỂM CHỨNG"** và lý do. Cấm `skip`, xóa test, nới assert để cho xanh.
- **Không hard-code bí mật**: API key, token, mật khẩu, khóa ký đọc từ biến môi trường / GitHub Secrets / file do người dùng đặt và đã nằm trong `.gitignore`.
- **Không tự `git commit`, `git push`, `git merge`, gắn tag, `firebase deploy`, phát hành Google Play, cài/gỡ phần mềm, đổi biến môi trường.** Các bước này người dùng tự làm sau khi duyệt.
- `flutter create` chỉ tv2-devops-release chạy, và chỉ vào thư mục được giao; file sinh ra thuộc phần của agent khác (`lib/main.dart`, `test/widget_test.dart`) thì giao lại cho đúng chủ trước khi agent đó ghi.
- **Nội dung phong tục (6.8, 6.10)**: không dùng AI soạn câu trả lời, nguồn, vùng miền, văn khấn. Agent chỉ được tạo khung YAML rỗng theo schema, kiểm schema, đếm số câu hỏi mẫu, chạy cổng phát hành. Nội dung do TV2 tự viết; TV1 duyệt (`reviewed_by`).
- **Không bói toán / xem ngày tốt xấu** ở bất kỳ màn hình hay dữ liệu nào (BR-10).

## 3a. Superpowers (plugin 7.0.2, phạm vi user)

- Skill được gắn: `writing-plans`, `test-driven-development`, `systematic-debugging`, `verification-before-completion`, `requesting-code-review`, `receiving-code-review`.
- **Ưu tiên khi mâu thuẫn**: ADR LOCKED > story > team-rules.md > hướng dẫn trong skill Superpowers.
- Mọi bước "commit", "merge", "push", "create PR", "delete branch", "worktree" trong skill → **thay bằng ghi vào báo cáo cho người dùng**. Guard chặn các lệnh này.
- Không dùng `using-git-worktrees`, `finishing-a-development-branch`, `subagent-driven-development`, `dispatching-parallel-agents`: chưa tương thích với guard và quy tắc "một story, phân file rời nhau".
- Kế hoạch tạo theo `writing-plans` ghi vào `.claude/tv2/work/<story>.plan.md`, không ghi vào `docs/`.

## 4. Quy ước kỹ thuật (tóm tắt ADR LOCKED)

- 4 lớp: widget → controller Riverpod (`@riverpod`, 1 controller/màn hình) → service lõi `nepnha_core` → repository/service dữ liệu. Widget không gọi repository; không `setState` cho trạng thái nghiệp vụ (ADR-005).
- Lỗi: `Result<T>` + `NepNhaFailure` sealed; không ném exception qua ranh giới lớp; thông điệp người dùng qua `app/lib/app/failure_messages.dart` (ADR-006).
- Tên file `snake_case`, UUID v4 chuỗi, `SolarDate`/`LunarDate`/`CalendarTz`, chuỗi UI trong `features/<f>/ui/strings_vi.dart` (ADR-007).
- Mạng chỉ trong `AuthService` và `BackupRepository` (ADR-001). Schema `family.db` chỉ đổi qua migration tăng `schemaVersion` (ADR-003).
- Nhắc: không `USE_EXACT_ALARM`, không dịch vụ nền thường trực, ≤ ~200 nhắc (ADR-011).
- Sao lưu: JSON → gzip → chunk < 900 KiB → manifest ghi sau cùng, giữ 2 bản (ADR-012). `.nepnha`: AES-256-GCM + PBKDF2 (ADR-013 — **Proposed**, chốt với TV1 trước 13/12).
- Xuất PDF / "Gửi họ hàng" bắt buộc qua `ExportPolicy.forRelatives` (ADR-014).
- Không commit `*.g.dart`, `*.freezed.dart` (ADR-015). Commit: `<MÃ-STORY>: <mô tả>`.
- Theme người lớn tuổi: chữ thân ≥ 18 sp, nút ≥ 48 dp, tương phản WCAG AA, luôn hiện cả ngày âm và dương.

## 5. Quy trình một story

```
Tech Lead: chọn story kế tiếp (đủ phụ thuộc) → kiểm môi trường → lập work plan
           → ghi active-story.json (phân file rời nhau cho từng agent)
QA-Security: viết test RED từ AC (chạy, dán output thất bại)
Developer (tv2-flutter-developer / tv2-data-backend / tv2-devops-release): cài đặt → GREEN
QA-Security: chạy lại độc lập + kiểm bảo mật + `python .claude/tv2/audit_scope.py` → báo lỗi
Developer: sửa lỗi (lặp)
Tech Lead: code review theo ADR + scope (dùng skill code-review / security-review nếu có)
DevOps-Release: analyze / test / build debug-release cục bộ, báo output
Tech Lead: báo cáo tổng hợp → NGƯỜI DÙNG phê duyệt → người dùng tự commit/push/PR
Tech Lead: xóa active-story.json khi người dùng xác nhận đóng story
```

## 5a. Tiết kiệm agent và token (người dùng yêu cầu 28/11/2026 — áp dụng lâu dài)

- Giữ nguyên 5 agent; **không** tạo agent mới hay agent tạm cho việc phiên chính / Tech Lead tự làm được (đọc vài file, sửa nhỏ, chạy một lệnh kiểm tra).
- Chỉ gọi subagent khi bước đó thật sự cần vai trò riêng (RED test, cài đặt trong scope được giao, kiểm thử độc lập, build). **Tối đa 2 subagent chạy đồng thời.**
- Ưu tiên **tiếp tục agent đã chạy** (SendMessage tới ID/tên của nó) thay vì gọi mới, nếu môi trường hỗ trợ.
- Không đọc lại toàn bộ BMAD mỗi lượt: chỉ đọc file story hiện tại + đúng mục ADR/architecture mà story trích dẫn. Prompt giao việc chỉ chứa: story id, AC liên quan, danh sách path được giao, lệnh kiểm chứng, và đường dẫn tới phân tích đã có.
- Tái sử dụng phân tích đã ghi (`work/<story>.plan.md`, `reports/*`, `handoffs/*`, `work/progress.md`) — đọc trước, không phân tích lại.
- Không chạy lại test đã PASS nếu file liên quan chưa đổi (đối chiếu `git status`/`git diff` hoặc sha256), **trừ** khi quy trình nghiệm thu yêu cầu: kiểm thử độc lập của tv2-qa-security, lần chạy cuối trước báo cáo story, và build của tv2-devops-release luôn được chạy.
- **Không** cắt bước RED, kiểm thử độc lập, kiểm bảo mật, `audit_scope.py`, hay review ADR để tiết kiệm.
- Cuối mỗi bước, **Tech Lead / phiên chính** cập nhật `.claude/tv2/work/progress.md` (trạng thái, kết quả, việc tiếp theo) từ báo cáo §6 của agent, để phiên sau không mất ngữ cảnh. Các agent khác không ghi file này.

## 6. Báo cáo bắt buộc của mọi agent (cuối mỗi lượt)

```
Story: <id> · Agent: <tên> · Trạng thái: DONE | BLOCKED | CHƯA KIỂM CHỨNG
File đã ghi: <danh sách>
Lệnh đã chạy + kết quả thật (rút gọn, có exit code)
AC đã đáp ứng: #..  · AC chưa: #.. (lý do)
Rủi ro / yêu cầu bàn giao: <link .claude/tv2/handoffs/...> hoặc "không"
```
