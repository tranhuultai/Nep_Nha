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
   **Lưu ý (02/12/2026):** các story 3.2, 3.3, 3.4, 8.3, 8.4 thuộc gói T2/T3 của TV1 theo kế hoạch v2.2 và guard TV1 (PR #27). Guard TV2 từ chối ghi feature `today|calendar|family_rules|reminders|export` và 4 service `notification|ics|pdf_export|nepnha_archive` cho mọi agent TV2. `sprint-status.yaml`/§4 `architecture.md`/CODEOWNERS chưa đồng bộ (cần TV1, T-10); không giao các story này cho agent TV2 khi chưa có thỏa thuận mới.
2. **Mỗi thời điểm chỉ một story TV2** được mở (`.claude/tv2/work/active-story.json`). Các agent chỉ phối hợp trên các phần việc **không trùng file** trong story đó.
3. Chỉ ghi file nằm trong **Owned File/Module Scope** của story đang chạy **và** trong phần Tech Lead giao cho mình.

## 2. Vùng cấm ghi (hook `guard_scope.py` chặn tự động)

| Vùng | Lý do |
|---|---|
| `packages/nepnha_core/**` | Lõi Dart thuần của TV1 (kể cả models/ports dùng chung — đổi hợp đồng cần TV1 + TV2 duyệt) |
| `app/lib/features/{kinship,customs,ritual,today,calendar,family_rules,reminders,export}/**`, `app/lib/presentation/<cùng 8 feature>/**`, test tương ứng | Tính năng của TV1 (gói T1–T3; `presentation/` là chỗ dành nếu TV1 dời sang cấu trúc 4 layer, D-19) |
| `app/lib/services/{notification,ics,pdf_export,nepnha_archive}_service.dart`, `app/test/services/<cùng 4 service>_test.dart` | Dịch vụ của TV1 (gói T2, T3). `auth_service`, `backup_service` vẫn thuộc TV2 |
| `content/**` ngoài `cards/le-vat/`, `cards/le-tet/`, `sources/le-vat.yaml`, `sources/le-tet.yaml` | Nội dung TV1 |
| `tools/**`, `bmad-output/**`, `docs/planning/**` | Của TV1 / tài liệu planning chung |
| `content.db` (mọi nơi) | Artifact dựng bởi CI/script, không sửa tay (ADR-015) |
| `CLAUDE.md` | Chỉ đổi khi cả hai thành viên đồng ý |
| `.claude/agents/**`, `.claude/settings*.json`, file này, `guard_scope.py` | Cấu hình hệ thống agent |
| `google-services.json`, `*.jks`, `*.keystore`, `key.properties`, `.env*`, `service-account*.json` | Bí mật / cấu hình do người dùng tự đặt |

Không dùng shell (`sed -i`, `>`, `cp`, `mv`, `rm`, `python -c`, script tự viết, symlink…) để vượt qua guard. Guard chỉ là lưới an toàn; trách nhiệm tuân thủ vẫn thuộc agent. Mọi thay đổi còn được kiểm tra sau bằng `python .claude/tv2/audit_scope.py`.

**Thư mục mở Claude Code (chốt 30/11/2026):** luôn mở Claude Code tại **thư mục gốc repository `Nep_Nha`** (nơi có `.claude/`), không phụ thuộc vị trí clone trên từng máy. Monorepo nằm trong `Code/`; cấu hình agent nằm trong `.claude/`. Mở tại `Code/` thì không nạp `.claude/agents`, hook guard, `settings.local.json` → mất toàn bộ bảo vệ. Câu "mở từ `Code/`" trong `Code/CLAUDE.md` chỉ áp dụng sau khi H-TV1-001 (chuyển `.claude/` vào `Code/`) được hai người duyệt và thực hiện.
Đường dẫn trong quy tắc dự án tính từ gốc repository, trừ khi có ghi chú khác. **Ghi chú:** đường dẫn mã nguồn (`app/`, `packages/`, `content/`, `tools/`, `firebase/`, `bmad-output/`, `docs/`…) trong file này, trong agent và trong story tính từ `Code/` (guard tự bỏ tiền tố `Code/` khi so khớp).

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

- **Không tự thay đổi ADR, phần LOCKED** (Acceptance Criteria, Dev Notes, Testing trong story), shared contracts (`models/`, `ports/`, `result/`), `pubspec.yaml` ngoài story 1.1. `router.dart` chỉ sửa trong story 1.1 **hoặc** khi `active-story.json` giao đúng file này cho tv2-flutter-developer ở bước M5 của migration (§4a, §5c): chỉ đổi import của feature TV2, không đổi route, `initialLocation`, navigation contract hay route TV1.
- **Cần thay đổi module TV1 → tạo yêu cầu bàn giao** trong `.claude/tv2/handoffs/` theo `handoff-template.md`, không tự sửa.
- **TDD**: QA viết test thất bại trước (RED) từ AC → developer cài đặt cho xanh (GREEN) → refactor. Developer **không sửa** test của QA; test sai thì báo Tech Lead.
- **Kiểm thử độc lập**: người viết code không phải người xác nhận đạt. Kiểm thử độc lập (nghiệm thu, review code/security) do **tv2-qa-security** thực hiện sau khi mã ổn định (§5b); developer không tự nghiệm thu code của mình.
- **Không giả lập kết quả**: chỉ báo "đạt" khi đã chạy lệnh thật và dán output. Không chạy được (thiếu Flutter, thiếu máy thật, thiếu Firebase) → ghi rõ **"CHƯA KIỂM CHỨNG"** và lý do. Cấm `skip`, xóa test, nới assert để cho xanh.
- **Không hard-code bí mật**: API key, token, mật khẩu, khóa ký đọc từ biến môi trường / GitHub Secrets / file do người dùng đặt và đã nằm trong `.gitignore`.
- **Không tự `git commit`, `git push`, `git merge`, gắn tag, `firebase deploy`, phát hành Google Play, cài/gỡ phần mềm, đổi biến môi trường.** Các bước này người dùng tự làm sau khi duyệt.
- `flutter create` chỉ tv2-devops-release chạy, và chỉ vào thư mục được giao; file sinh ra thuộc phần của agent khác (`lib/main.dart`, `test/widget_test.dart`) thì giao lại cho đúng chủ trước khi agent đó ghi.
- **Nội dung phong tục (6.8, 6.10)**: không dùng AI soạn câu trả lời, nguồn, vùng miền, văn khấn. Agent chỉ được tạo khung YAML rỗng theo schema, kiểm schema, đếm số câu hỏi mẫu, chạy cổng phát hành. Nội dung do TV2 tự viết; TV1 duyệt (`reviewed_by`).
- **Không bói toán / xem ngày tốt xấu** ở bất kỳ màn hình hay dữ liệu nào (BR-10).

## 3a. Superpowers (plugin 7.0.2, phạm vi user)

- Skill nạp sẵn (frontmatter `skills:`, tối ưu 30/11/2026): `verification-before-completion` (cả 5 agent) + `test-driven-development` (flutter-developer, data-backend, qa-security). Các skill khác **gọi theo nhu cầu** bằng công cụ Skill theo §3b và mục "Skill" trong từng agent (01/12/2026: bỏ Codex; `requesting-code-review` khôi phục ON-DEMAND cho Tech Lead với reviewer là tv2-qa-security, §5b).
- **Ưu tiên khi mâu thuẫn**: ADR LOCKED > story > team-rules.md > hướng dẫn trong skill Superpowers.
- Mọi bước "commit", "merge", "push", "create PR", "delete branch", "worktree" trong skill → **thay bằng ghi vào báo cáo cho người dùng**. Guard chặn các lệnh này.
- Không dùng `using-git-worktrees`, `finishing-a-development-branch`, `subagent-driven-development`, `dispatching-parallel-agents`: chưa tương thích với guard và quy tắc "một story, phân file rời nhau".
- Kế hoạch tạo theo `writing-plans` ghi vào `.claude/tv2/work/<story>.plan.md`, không ghi vào `docs/`.
- `verification-before-completion`: báo cáo nghiệm thu của tv2-qa-security chạy thật trên mã nguồn hiện tại (§5b) **là** bằng chứng mới; không chạy lại các test/analyze đó khi source/test chưa đổi.
- `requesting-code-review` / `receiving-code-review`: reviewer là **tv2-qa-security** (agent được guard cho phép); không gọi `code-reviewer` hay agent ngoài 4 agent TV2.

## 3b. Skill theo nhu cầu, chống lập kế hoạch trùng, Dart/Flutter (người dùng duyệt 30/11/2026)

**Gọi skill theo nhu cầu**
- Agent chủ động dùng công cụ Skill khi gặp đúng điều kiện ghi trong mục "Skill" của agent; không gọi skill chỉ vì có sẵn.
- Tên skill phải đúng namespace đã cài: `superpowers:*`, `design:accessibility-review`, `design:ux-copy`, `bmad-planning-orchestrator:bmad-help`, `dart-flutter:*`.
- Hướng dẫn trong skill không được dẫn tới: ghi ngoài owned scope/phần được giao, tạo worktree, gọi agent ngoài nhóm được phép, commit/push/merge, chạy lặp test/analyze nghiệm thu khi source/test chưa đổi. Skill mâu thuẫn với guard, permissions hay quy trình → dừng phần thao tác xung đột, báo cáo. Không dùng skill để vượt Guard/Permissions.
- Không dùng Codex (`codex:*`, `codex-companion`) trong quy trình TV2 (bỏ 01/12/2026, §5b).

**Không lập kế hoạch trùng**
- Gói/story đã có kế hoạch được người dùng duyệt (prompt gói đã duyệt, `work/<story>.plan.md`) → **không** chạy lại `brainstorming` hay `writing-plans` chỉ để tái tạo kế hoạch.
- Trước khi triển khai: đọc đúng story, AC, owned scope, phụ thuộc cần thiết (không đọc lại toàn bộ BMAD). Xét phụ thuộc theo `git log`/mã nguồn tại HEAD; `sprint-status.yaml` có thể chưa cập nhật — không kết luận BLOCKED chỉ vì file này, nhưng commit đã merge cũng không chứng minh mọi AC đạt.
- Phát hiện kế hoạch thiếu yêu cầu, xung đột API hoặc cần đổi kiến trúc → dừng, báo người dùng phê duyệt; **không** tự lập kế hoạch thay thế.
- Không tạo worktree, không gọi agent ngoài nhóm được phép, không tự commit/push/merge.

**Dart/Flutter (plugin `dart-flutter` 1.0.7)**
- Được tự gọi khi cần: `dart-flutter:dart-add-unit-test`, `dart-flutter:flutter-add-widget-test` (QA viết test RED; developer chỉ tham khảo, không sửa test), và skill hướng dẫn Dart/Flutter thuần khác phù hợp nhiệm vụ + quyền hiện có (vd. `dart-use-pattern-matching`, `flutter-build-responsive-layout`) — miễn không trái ADR LOCKED.
- `dart-flutter:dart-run-static-analysis`: tv2-qa-security dùng khi nghiệm thu (chỉ phần analyze, không `dart fix --apply`). **Không** dùng: `dart-flutter:dart-collect-coverage` khi chưa được yêu cầu; `dart fix --apply` ngoài phạm vi được duyệt; skill cần công cụ MCP dart-flutter (vd. `dart-fix-runtime-errors`, `flutter-fix-layout-issues`, `flutter-add-integration-test`) — agent không có các công cụ này và không mở rộng quyền để dùng.

## 4. Quy ước kỹ thuật (tóm tắt ADR LOCKED)

- 4 lớp theo ADR LOCKED hiện hành: widget → controller Riverpod (`@riverpod`, 1 controller/màn hình) → service lõi `nepnha_core` → repository/service dữ liệu. Widget không gọi repository; không `setState` cho trạng thái nghiệp vụ (ADR-005). Cấu trúc 4 layer mới (Presentation/Domain/Data/Infrastructure + MVVM) xem §4a — **ADR-019 đang PROPOSED, chưa có đồng ý của TV1**.
- Lỗi: `Result<T>` + `NepNhaFailure` sealed; không ném exception qua ranh giới lớp; thông điệp người dùng qua `app/lib/app/failure_messages.dart` (ADR-006).
- Tên file `snake_case`, UUID v4 chuỗi, `SolarDate`/`LunarDate`/`CalendarTz`, chuỗi UI trong `features/<f>/ui/strings_vi.dart` (ADR-007).
- Mạng chỉ trong `AuthService` và `BackupRepository` (ADR-001). Schema `family.db` chỉ đổi qua migration tăng `schemaVersion` (ADR-003).
- Nhắc: không `USE_EXACT_ALARM`, không dịch vụ nền thường trực, ≤ ~200 nhắc (ADR-011).
- Sao lưu: JSON → gzip → chunk < 900 KiB → manifest ghi sau cùng, giữ 2 bản (ADR-012). `.nepnha`: AES-256-GCM + PBKDF2 (ADR-013 — **Proposed**, chốt với TV1 trước 13/12).
- Xuất PDF / "Gửi họ hàng" bắt buộc qua `ExportPolicy.forRelatives` (ADR-014).
- Không commit `*.g.dart`, `*.freezed.dart` (ADR-015). Commit: `<MÃ-STORY>: <mô tả>`.
- Theme người lớn tuổi: chữ thân ≥ 18 sp, nút ≥ 48 dp, tương phản WCAG AA, luôn hiện cả ngày âm và dương.

## 4a. Kiến trúc 4 layer + MVVM (người dùng TV2 duyệt 02/12/2026; ADR-019 PROPOSED — chờ TV1)

> Kiến trúc đích do người dùng TV2 duyệt, **chưa có đồng ý của TV1**. ADR-005/007/008/018, `architecture.md` §2/§4 và story 1.3 (LOCKED) chưa đổi. Theo thứ tự ADR LOCKED > story > file này, phần dưới chỉ được **phát triển trên nhánh riêng, không merge vào `main`** cho tới khi TV1 duyệt ADR-019 và các thay đổi chung (D-14). Mâu thuẫn với văn bản LOCKED → ghi nhận trong báo cáo; **không tự sửa tài liệu LOCKED**.

| Layer | Vị trí (từ `Code/`) | Chủ | Agent ghi |
|---|---|---|---|
| Presentation (MVVM) | `app/lib/presentation/<f>/{screens,viewmodels,widgets,states}/`, `routes.dart`, `strings_vi.dart`; chỉ 7 feature TV2: auth, family_tree, person, death_date, recording, backup, account | TV2 (feature TV1 giữ `features/`) | tv2-flutter-developer |
| App shell | `app/lib/main.dart`, `app/lib/app/**` (trừ DI) | TV2 | tv2-flutter-developer |
| Composition root / DI | `app/lib/app/dependency_injection/**`, `app/lib/main.dart` | TV2 | tv2-flutter-developer |
| Domain (Dart thuần) | `app/lib/domain/{repositories,entities,services}/`; `usecases/` chỉ tạo khi có use case thật và được người dùng duyệt | TV2; TV1 review `repositories/`, `entities/` | tv2-data-backend |
| Data | `app/lib/data/{repositories,stores,models,mappers,datasources}/` + 7 file compat export | TV2 | tv2-data-backend |
| Infrastructure | `app/lib/infrastructure/{database,storage}/`; `firebase/` mở ở D3 | TV2 | tv2-data-backend |
| Lõi dùng chung | `packages/nepnha_core/**` | TV1 (+ hợp đồng chung) | không agent TV2 |

Quy tắc phụ thuộc (kiểm bằng `app/test/architecture/dependency_rules_test.dart`):
- Domain chỉ import `dart:*` và `nepnha_core` (không `nepnha_core/testing`); không Flutter, Riverpod, drift, Firebase, `dart:io`.
- Data chỉ import Domain, `nepnha_core`, `dart:async`/`dart:collection`; không Flutter, Riverpod, drift, Infrastructure, DI. Ngoại lệ ghi nhận (giữ hành vi CP1): `data/stores/in_memory_family_store.dart` import `nepnha_core/testing/sample_family.dart`.
- Infrastructure import Domain, `nepnha_core` và từ Data chỉ `datasources/`, `models/`.
- ViewModel/View import Domain, `nepnha_core` và provider từ DI; không import Data hay Infrastructure; View không gọi trực tiếp Drift, Firebase hay repository cụ thể.
- Luật path media có **một nguồn duy nhất** ở `domain/services/media_path_rules.dart` (`mediaPrefix`, `isValidMediaPath`, `mediaPathsOf`; D-16a). Data và Infrastructure import, không nhân bản; giữ nguyên giá trị `'media/'`, chặn traversal và an toàn dọn media.
- Provider Riverpod chỉ nằm ở `app/lib/app/dependency_injection/`; giữ nguyên tên provider, chữ ký public và failure semantics của CP1; không đổi hành vi (255 test hồi quy xanh, không sửa assertion, không skip/xóa test).
- 7 file compat export (`app/lib/data/*_repository.dart`, `media_storage.dart`) chỉ `export`; không file nào trong `lib/` được import chúng. Test hồi quy CP1 **giữ import cũ trong M1–M6** để kiểm chứng tương thích ngược; đổi sang đường dẫn canonical ở M7 khi consumer (gồm TV1) đã sẵn sàng. Chỉ gỡ compat export khi mọi consumer đã chuyển và QA xác nhận không còn phụ thuộc đường dẫn cũ; **không đặt ngày gỡ**. Không tạo hai cài đặt của cùng một repository.
- MVVM: một ViewModel `@riverpod` (Notifier/AsyncNotifier) cho mỗi màn hình; ViewModel điều phối hành động và trạng thái UI, dùng interface Domain qua provider từ DI. Mỗi feature chỉ có thư mục thật sự dùng (`screens/`, `viewmodels/`, `widgets/`, `states/`); **không tạo ViewModel, state hay thư mục rỗng chỉ để đủ hình thức**. Lỗi hiển thị qua `failure_messages.dart` (ADR-006). Không nhân bản nghiệp vụ của `nepnha_core`.

### 4a.1 Trạng thái UI và `MediaCleanupIncomplete`

Trạng thái UI (không bắt buộc đủ cả 6; mỗi feature chỉ dùng trạng thái đúng nghiệp vụ): **Initial/Idle** chưa thao tác · **Loading** đang tải/xử lý · **Success** hoàn thành · **Empty** tải được nhưng không có dữ liệu · **SuccessWithWarning** thao tác chính xong nhưng có vấn đề phụ cần báo · **Error** thất bại hoặc không hoàn thành được.

Khi repository trả `Err` chứa `MediaCleanupIncomplete` (dữ liệu nghiệp vụ đã commit, dọn tệp media chưa xong) — giữ nguyên contract và failure type CP1:
1. Không diễn giải thành "toàn bộ thao tác thất bại"; không biến kết quả repository thành `Ok`.
2. ViewModel đọc lại snapshot hiện hành (`FamilyReader.snapshot()`) để xác minh thao tác chính đã hoàn thành.
3. Xác minh được → trạng thái `SuccessWithWarning`; thông báo dữ liệu đã cập nhật/xóa nhưng một số tệp media chưa được dọn. Không khôi phục bản ghi giả, không tự retry mù quáng, không che giấu lỗi cleanup (giữ danh sách `failedPaths` trong state để chẩn đoán).
4. Không xác minh được, hoặc snapshot cho thấy thao tác chính chưa xảy ra → **không** hiển thị thành công; xử lý theo trạng thái thực tế (`Error`).
5. `Err` với nguyên nhân khác `MediaCleanupIncomplete` → `Error`.

Kịch bản nghiệm thu bắt buộc (QA viết RED cho feature có xóa/đổi ảnh-ghi âm: person, recording): `Ok` → Success · `Err(MediaCleanupIncomplete)` + snapshot đã đổi → SuccessWithWarning · `Err(MediaCleanupIncomplete)` + snapshot chưa đổi → Error · không đọc được snapshot → Error · `Err(Unknown(khác))` → Error · số lần gọi `delete` đúng 1 (không retry) · không có bản ghi giả được thêm lại · thông báo không để lộ đường dẫn tệp kỹ thuật.

## 5. Quy trình một story

```
Tech Lead: chọn story kế tiếp (đủ phụ thuộc) → kiểm môi trường → lập work plan
           → ghi active-story.json (phân file rời nhau cho từng agent)
QA-Security: viết test RED từ AC (chạy, dán output thất bại)
Developer (tv2-flutter-developer / tv2-data-backend / tv2-devops-release): cài đặt → GREEN
QA-Security: NGHIỆM THU độc lập khi mã ổn định (§5b): bộ test story/gói + analyze + review code/security/
             concurrency/lifecycle/API/data integrity + quét bí mật + `python .claude/tv2/audit_scope.py` → báo cáo QA
Developer: sửa lỗi theo finding (Tech Lead chuyển) → QA kiểm lại phạm vi ảnh hưởng + regression
Tech Lead: đọc toàn bộ bằng chứng, review ADR + scope + rủi ro (không thay QA bằng nhận xét chủ quan)
DevOps-Release: build debug/release cục bộ khi story/gói yêu cầu, báo output
Tech Lead: báo cáo tổng hợp → NGƯỜI DÙNG phê duyệt → người dùng tự stage/commit/push/PR
GitHub CI: required checks xanh trước merge (không bỏ CI vì local đã PASS)
Tech Lead: xóa active-story.json khi người dùng xác nhận đóng story
```

## 5b. Nghiệm thu bởi tv2-qa-security (khôi phục 01/12/2026 — thay quy trình Codex 30/11)

> Người dùng (TV2) quyết định 01/12/2026: bỏ Codex khỏi quy trình TV2. Báo cáo/handoff Codex cũ giữ ở `Code/.qa/` và archive local, chỉ để đối chiếu lịch sử. Thay đổi này **chỉ áp dụng cho TV2**; quy trình TV1 không đổi (thông báo TV1 qua handoff, chờ TV1 xác nhận nếu cần áp dụng chung).

- Luồng: Claude Code cài đặt (TDD) → **tv2-qa-security** nghiệm thu + review độc lập → **Tech Lead** xác minh → **người dùng** phê duyệt, tự stage/commit/push → **GitHub CI** xanh → merge.
- **QA nghiệm thu** khi mã ổn định: chạy bộ test của story/gói (unit, widget khi có UI) và `flutter analyze` phạm vi liên quan; review production diff độc lập với developer (kể cả khi QA đã viết regression test) — đối chiếu AC gốc, kiểm cả đường dẫn chưa có test: security, concurrency/lifecycle, API compatibility, data integrity, ADR. Báo cáo `.claude/tv2/reports/<MÃ>-qa-report.md`: lệnh, cwd, exit code, PASS/FAIL/SKIP, findings (file + dòng, Critical/High/Medium/Low), ma trận AC, phần chưa kiểm chứng, kết luận PASS/FAIL/BLOCKED.
- Tách **bằng chứng phát triển** (RED/GREEN của developer) với **bằng chứng nghiệm thu** (QA chạy). Không PASS khi còn lỗi High. Không chạy cùng nhóm lệnh nhiều lần khi source/test chưa đổi; đổi sau nghiệm thu → QA kiểm lại phạm vi ảnh hưởng + regression.
- Có lỗi → QA chuyển finding cho Tech Lead → developer sửa → QA kiểm lại. Không giới hạn số vòng một cách máy móc; finding High tái diễn hoặc cần đổi hợp đồng/API → dừng, người dùng quyết định thiết kế.
- Không còn bắt buộc: Codex companion/rescue/review gate, prompt-file Codex, clone QA cô lập và script PowerShell do người dùng chạy. CI bắt buộc giữ nguyên.

## 5c. Migration M0–M6 và chạy song song tối đa 2 agent (người dùng duyệt R2, 02/12/2026)

- Thứ tự cố định: M1 Domain → M2 Data → M3 Infrastructure → M4 DI → M5 Presentation → M6 nghiệm thu kiến trúc → CP2 (Drift). Mỗi M kết thúc ở trạng thái biên dịch được, 255 test hồi quy xanh. Không nhảy checkpoint; checkpoint sau chỉ mở khi QA nghiệm thu PASS checkpoint trước và người dùng duyệt.
- Mỗi checkpoint một `active-story.json` do Tech Lead ghi sau khi người dùng duyệt. Quyền ghi là **danh sách file/thư mục tường minh** theo từng agent, mỗi path đúng một agent; không mở cả `domain/`, `data/`, `infrastructure/` hay `presentation/`. Vùng trần của vai trò nằm trong guard; thiếu quyền hợp lệ → đánh dấu BLOCKED, báo người dùng, không dùng phiên chính hay shell để lách.
- R2 — tối đa 2 agent chạy đồng thời, chỉ khi tập file rời nhau và không có phụ thuộc đầu ra: (a) developer GREEN của M(n) ∥ QA **viết** (không chạy) RED của M(n+1); (b) M4: tv2-data-backend (compat export) ∥ tv2-flutter-developer (DI); (c) M5: tv2-flutter-developer ∥ QA. Cấm: QA nghiệm thu khi production code liên quan còn đổi; hai agent cùng một file; chạy RED của M(n+1) trước khi QA nghiệm thu xong M(n).
- Không chạy trùng test: developer chạy test mục tiêu của phần mình; QA nghiệm thu một lần trên mã ổn định; Tech Lead chỉ đọc báo cáo, chạy `audit_scope.py` và xem diff (§5a).
- M6 nghiệm thu: chạy đủ hồi quy CP1 (import cũ qua compat export), kiểm import canonical mới, dependency rule, public API và tên provider. Không xóa test, không nới assertion, không giảm phạm vi kiểm thử để đạt PASS.
- Luồng: Claude Code (developer, TDD) → tv2-qa-security nghiệm thu + review độc lập → Tech Lead xác minh → người dùng duyệt, **tự** stage/commit/push/PR → CI xanh. Không Codex (§5b). Agent không thực hiện Git ghi.
- Không sửa source TV1, không sửa tài liệu LOCKED, không triển khai ngoài `active-story.json`. Không merge PR migration khi ADR-019 và các thay đổi chung (§2/§4, ADR-005/007/018, story 1.3, guard TV1, CODEOWNERS) chưa được TV1 duyệt.

## 5a. Tiết kiệm agent và token (người dùng yêu cầu 28/11/2026 — áp dụng lâu dài)

- Giữ nguyên 5 agent; **không** tạo agent mới hay agent tạm cho việc phiên chính / Tech Lead tự làm được (đọc vài file, sửa nhỏ, chạy một lệnh kiểm tra).
- Chỉ gọi subagent khi bước đó thật sự cần vai trò riêng (RED test, cài đặt trong scope được giao, kiểm thử độc lập, build). **Tối đa 2 subagent chạy đồng thời.**
- Ưu tiên **tiếp tục agent đã chạy** (SendMessage tới ID/tên của nó) thay vì gọi mới, nếu môi trường hỗ trợ.
- Không đọc lại toàn bộ BMAD mỗi lượt: chỉ đọc file story hiện tại + đúng mục ADR/architecture mà story trích dẫn. Prompt giao việc chỉ chứa: story id, AC liên quan, danh sách path được giao, lệnh kiểm chứng, và đường dẫn tới phân tích đã có.
- Tái sử dụng phân tích đã ghi (`work/<story>.plan.md`, `reports/*`, `handoffs/*`, `work/progress.md`) — đọc trước, không phân tích lại.
- Không chạy lại test đã PASS nếu file liên quan chưa đổi (đối chiếu `git status`/`git diff` hoặc sha256), **trừ** khi quy trình nghiệm thu yêu cầu: lượt nghiệm thu của tv2-qa-security, CI trên PR, và build của tv2-devops-release. Đã có báo cáo QA hợp lệ trên cùng mã nguồn thì không agent nào chạy lại.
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
