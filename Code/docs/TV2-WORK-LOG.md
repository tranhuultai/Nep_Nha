# TV2 WORK LOG — Nếp Nhà

Nhật ký hoạt động của TV2, duy trì qua các nhánh triển khai. Lập 04/12/2026 23:51 (UTC+7); cập nhật theo nhánh chứa mốc công việc.

Quy ước:
- Giờ theo UTC+7. Giờ commit lấy từ ngày commit (committer date). Giờ bắt đầu và kết thúc của một mốc lấy từ tiêu đề báo cáo QA nội bộ khi có. Không có bằng chứng thì ghi "không ghi nhận".
- Cột Agent: commit không ghi tên agent. Tên agent chỉ lấy từ báo cáo nội bộ của mốc đó hoặc từ phiên hiện tại.
- Cột QA ghi kết quả theo báo cáo nội bộ của mốc, nhật ký này chưa chạy lại. Mục chưa chạy hoặc bị chặn ghi rõ "CHƯA KIỂM CHỨNG".
- Nhật ký không chứa nội dung chi tiết của báo cáo AI hay kế hoạch.

## Công việc đã hoàn thành (có commit)

| Ngày | Bắt đầu | Kết thúc | Agent | Nhiệm vụ | Commit | Push | QA | Trạng thái |
|---|---|---|---|---|---|---|---|---|
| 02/12/2026 | không ghi nhận | 11:52 | tv2-data-backend (code), tv2-qa-security (QA) | M1: tách domain contracts, giữ tương thích CP1 | `f830187` | `origin/story/1.3…` (tổ tiên của `a99867f`) | flutter test 499 PASS, 0 FAIL, 0 SKIP; flutter analyze 0 issue | DONE |
| 02/12/2026 | không ghi nhận | 19:57 | tv2-data-backend, tv2-qa-security | M2: tách data stores và repositories sau FamilyStore | `36bd1cd` | như trên | flutter test 874 PASS, 0 FAIL, 0 SKIP; flutter analyze 0 issue | DONE |
| 04/12/2026 | không ghi nhận | 15:31 | chưa xác minh | Merge main `7ffce4b` (T1 + PKG-K #31) vào nhánh | `f66f69c` | như trên | CHƯA KIỂM CHỨNG | DONE |
| 04/12/2026 | không ghi nhận | 16:18 | tv2-data-backend, tv2-qa-security | M3: chuyển in-memory media storage sau shim, test hợp đồng và danh tính kiểu | `90b585a`, `0ba7478`, `3dc8caa` | như trên | flutter test 1025 PASS, 2 FAIL (đã ghi trong báo cáo mốc), 0 SKIP; flutter analyze 0 issue | DONE, kèm 2 FAIL |
| 04/12/2026 | không ghi nhận | 17:31 | tv2-flutter-developer, tv2-qa-security | M4: providers về composition root, 7 file data cũ thành shim export-only, test DI | `8b979c7`, `82a1591`, `d0afc70` | như trên | flutter test 1138 PASS, 2 FAIL, 0 SKIP; flutter analyze 0 issue. Kết luận CONDITIONAL | DONE, kèm 2 FAIL của TV1 |
| 04/12/2026 | không ghi nhận | 20:06 | tv2-flutter-developer, tv2-qa-security | M5: dời 7 tệp routes sang `presentation/` | `5317d0b`, `76327b1`, `5daea29`, `c34025e`, `0357262`, `a683420`, `1c7a4a3` | như trên | flutter test 1138 PASS, 2 FAIL, 0 SKIP; flutter analyze 0 issue. Kết luận CONDITIONAL | DONE, kèm 2 FAIL của TV1 |
| 04/12/2026 | không ghi nhận | 21:47 | tác giả: Trần Hữu Tài (TV1) | H-007: 2 controller kinship, ritual import DI canonical (cherry-pick `-x` từ `991ea2b`) | `0c8513b` | như trên | Xem dòng M6 | DONE |
| 04/12/2026 | 21:54 | 22:05 | tv2-tech-lead (tổng hợp), tv2-qa-security, tv2-flutter-developer, tv2-data-backend | **M6: nghiệm thu kiến trúc story 1.3.** Không có commit riêng. Kiểm trên HEAD `0c8513b` | không có commit | HEAD `0c8513b` = `origin/story/1.3…` lúc kiểm | flutter test toàn app +1140, 0 FAIL, 0 SKIP (exit 0); flutter analyze 0 issue; không secret; diff trong phạm vi. CI GitHub: CHƯA KIỂM CHỨNG. Kết luận: PASS kỹ thuật M6, CONDITIONAL cho PR-1 | DONE |
| 04/12/2026 | không ghi nhận | 22:53 | tác giả: hvt426 | Merge main `5cce8d0` (PR #33–#37) vào nhánh | `b340547` | như trên | Xem dòng PR-1 | DONE |
| 04/12/2026 | không ghi nhận | 22:53 | tác giả: Trần Hữu Tài (TV1) | H-008: controller family_rules, pdf_export import DI canonical | `a99867f` | `origin/story/1.3…` = `a99867f` | Xem dòng PR-1 | DONE |
| 04/12/2026 | 22:56 | 23:20 | tv2-tech-lead (tổng hợp), tv2-qa-security | Kiểm tích hợp PR-1 trên nhánh sau 2 merge và H-008. Chỉ kiểm tra | không có commit | không push | flutter test toàn app +1282, 0 FAIL, 0 SKIP; flutter analyze và dart analyze 0 issue. 3 bước CI bị Guard chặn: CHƯA KIỂM CHỨNG. Kết luận: CONDITIONAL | DONE |
| 04/12/2026 | không ghi nhận | 23:51 | phiên chính | Thêm nhật ký TV2 (evidence-based, UTC+7) | `bf38d6d` | `origin/story/1.3…` = `bf38d6d` | Không áp dụng (chỉ tài liệu) | DONE |
| 05/12/2026 | không ghi nhận | 00:11 | phiên chính | Merge main `7e5ce21` (PR #38–#41) vào nhánh | `aa10e8f` | `origin/story/1.3…` = `c7c2561` | Xem dòng H-009 | DONE |
| 05/12/2026 | không ghi nhận | 00:11 | tác giả: Trần Hữu Tài (TV1) | H-009: `nepnha_controller` import DI canonical (cherry-pick `-x` từ `73c40d2`) | `c7c2561` | như trên | app +1344 PASS, 0 FAIL, 0 SKIP; core 496 PASS; tools 155 PASS; flutter/dart analyze 0 issue; audit_scope SẠCH; quét bí mật không có bí mật thật; `flutter build apk --debug` OK. CI GitHub: CHƯA KIỂM CHỨNG | DONE |
| 05/12/2026 | 01:26 | 01:41 | tv2-qa-security (RED), tv2-data-backend (GREEN) | CP2-B: schema Drift 10 bảng, converter, schemaVersion 1 | `f6b7281` | `origin/story/1.3-drift-cp2` | infrastructure/database 74 PASS; architecture 265 PASS; analyze 0 issue; audit SẠCH | DONE |
| 05/12/2026 | 01:42 | 02:14 | tv2-qa-security, tv2-data-backend | CP2-C: FamilyLocalDataSource, FamilyChangeSet, mapper diff, FamilyDao, PersistentFamilyStore; Q2 (xóa người xóa reminder); FIND-M2-03. 3 test đỏ ở GREEN là lỗi test, QA sửa | `35f7c70`, `753f951`, `2b77814` | như trên | data+infrastructure+architecture+domain+app 1406 PASS, 0 FAIL; analyze 0 issue; audit SẠCH | DONE |
| 05/12/2026 | 02:14 | 02:28 | tv2-qa-security, tv2-data-backend | CP2-D: FileMediaStorage, migration khung v1→v2 + chặn hạ cấp, seedIfEmpty | `eebdaa3`, `c640665` | như trên | cùng nhóm test 1458 PASS, 0 FAIL; analyze 0 issue; audit SẠCH | DONE |
| 05/12/2026 | 02:30 | 02:43 | tv2-qa-security, tv2-flutter-developer | CP2-E: bootstrap, DI fail-fast release (Q8'), main.dart chờ bootstrap trước runApp (Q7 A), mặc định release M-3 | `7c87ef0` | như trên | app+architecture+data+infrastructure+domain+features+services 1794 PASS, 0 FAIL; analyze 0 issue | DONE |
| 05/12/2026 | 04:10 | 04:22 | phiên review GitHub | PR-2 review: bổ sung guard DB partial (không seed đè dữ liệu mồ côi), FamilyDao từ chối apply sau close kể cả ChangeSet rỗng; triển khai Q3 quét media mồ côi trước runApp, không theo symlink, giữ path snapshot tham chiếu; thêm DAO/FileMediaStorage/bootstrap tests | `b28f8ab`, `7c7836b` | `origin/story/1.3-drift-cp2` = `7c7836b` | CI run `47418922451` SUCCESS trên source SHA `29dd970`: app 1,808 PASS, core 496 PASS, `flutter analyze` 0 issue; Q3 test đã chạy. Workflow không có job tools/content. Review và smoke test thiết bị còn chờ | WIP — CI PASS, chờ review và smoke test |
| 05/12/2026 | 02:45 | 03:00 | tv2-qa-security (nghiệm thu, RED), tv2-data-backend, tv2-flutter-developer | Nghiệm thu độc lập CP2: PASS với finding (0 High, 2 Medium). Sửa M-1 (`toSql` kiểm phạm vi ngày), `main.dart` bọc try, thu hẹp `dart:*` datasources/mappers. M-2 (hunk D1-02) chấp nhận | `0df13e3`, `63bbbff` | chưa push tại thời điểm ghi | Phiên chính chạy lại: app 1804 PASS, core 496, tools 155, 0 FAIL; analyze 0 issue; audit SẠCH; không bí mật; `*.g.dart` không tracked; `flutter build apk --debug` OK. CI GitHub: CHƯA KIỂM CHỨNG | DONE |
| 05/12/2026 | 03:28 | 03:31 | phiên chính, GitHub Actions | Sửa path interpolation trong test Q3 sau finding analyzer; CI xác nhận lại CP2 trên HEAD `29dd970` | `29dd970` | `origin/story/1.3-drift-cp2` = `29dd970d6894ed88c4dea49369802b4815546979` | CI run `47418922451` SUCCESS: app 1,808 PASS; core 496 PASS; `flutter analyze` 0 issue. Workflow không có job tools/content. | DONE |
| 05/12/2026 | 10:30 | 11:10 | phiên chính | Xử lý review TV1 của PR #59 (xung đột `main.dart` với #58): sao lưu bundle trước khi gộp, merge `origin/main` `ab3a080` vào nhánh bằng `--no-ff` (không rebase), giữ nguyên bootstrap Drift, thêm `initFirebase()` đúng cách TV1 đề xuất. Gồm cả việc chạy QA hồi quy | `0eed5cd` | local, chưa push tại thời điểm ghi dòng này | `build_runner` OK; `flutter analyze` 0 issue; app +1849 PASS; core +500 PASS; build APK debug OK | DONE |
| 05/12/2026 | 11:45 | 12:25 | tv2-qa-security (M7-01..03, 05, 05b), tv2-data-backend (M7-04), phiên chính | PR-3 / M7 gỡ 7 compatibility shim trên `story/1.3-arch-m7-remove-shims` (từ `main` `14085f8`, gộp `main` `cbc0bbc` gồm PR #60 H-010 của TV1): chuyển 55 import trong 18 test TV2; đổi `legacy_api_compat_test` thành `canonical_api_surface_test` (89→67 test, chỉ bỏ 22 test so sánh hai đường dẫn); luật kiến trúc đổi từ "7 shim phải tồn tại" sang "cấm tồn tại và cấm import" (183→161 test, ngoại lệ Data→DI rỗng); xóa đúng 7 tệp `lib/data/*.dart`; dọn finding QA (luật Data quét toàn `data/`) | `4d38ab6`, `bf5bcfb`, `a67323a`, `7553caa` (merge), `a0c8cd3`, `ffe3988` | local, chưa push tại thời điểm ghi | QA độc lập PASS-with-findings (0 High, 1 Medium, 4 Low; đã xử lý F1–F4); analyze 0 issue; toàn app 1806 PASS, 0 FAIL, 0 skip (trước M7-05b); sau M7-05b: architecture + media 269 PASS; consumer shim = 0; `packages/` không đổi. CI: CHƯA KIỂM CHỨNG | DONE (chờ TV1 review PR-3) |

| 05/12/2026 | không ghi nhận | không ghi nhận | phiên chính (TV2) | PR #66: ghi quyết định AC#2 về provider composition-root được TV1 + TV2 chấp thuận; cập nhật Dev Agent Record và system-of-record của Story 1.3 sang done | PR #66 (docs-only, branch `docs/story-1.3-ac-audit`) | Cập nhật trên nhánh PR | Không chạy lại test/analyze/build; chờ CI của PR head và TV1 xác nhận bản cập nhật | DOCS UPDATED — PR OPEN |

## Hoạt động không có commit (04/12/2026)

| Bắt đầu | Kết thúc | Agent | Nhiệm vụ | QA | Trạng thái |
|---|---|---|---|---|---|
| không ghi nhận | trước 15:49 (theo thời gian ghi tệp kết quả của agent) | tv2-qa-security, tv2-tech-lead | Review PR #32 của TV1 (đã đóng, #33 thay thế): kết luận REQUEST CHANGES, không merge | Đọc diff, CI xanh trên SHA `62cf5d8`, dựng lại content.db trong thư mục tạm, không chạy flutter test | DONE |
| không ghi nhận | 23:43 | phiên chính, không gọi agent con | Đối soát baseline với `origin/main` `7e5ce21` (chỉ đọc) | Dry-run `git merge-tree`: không conflict văn bản. Xung đột import shim ở `nepnha_controller.dart` là dự đoán, CHƯA KIỂM CHỨNG | DONE |
| 23:48 | 23:49 | phiên chính | Backup: bundle toàn repo, nhánh `backup/story-1.3-a99867f`, bản sao 5 mục untracked | `git bundle verify` OK; checksum sha256 của 9 tệp trong bản sao khớp nguồn | DONE |
| 23:49 | 23:50 | phiên chính | Fast-forward local `main` từ `0138369` lên `7e5ce21`, không checkout | `main` = `origin/main` = `7e5ce21`; HEAD nhánh TV2 vẫn `a99867f` | DONE |
| 23:50 | 23:51 | phiên chính | Tạo bàn giao H-009 (TV1 đổi 2 import shim trong `nepnha_controller.dart`) | Không chạy test | DONE (tạo tệp), chờ TV1 nhận |

## Hoạt động không có commit (05/12/2026)

| Bắt đầu | Kết thúc | Agent | Nhiệm vụ | QA | Trạng thái |
|---|---|---|---|---|---|
| 00:00 | 00:05 | tv2-tech-lead | Chuẩn bị CP2 Drift (CP2-B…E) và runbook tích hợp sau H-009. Chỉ đọc; không sửa source/test, không mở CP2/M7 | Không chạy test. `git fetch` bị Guard chặn với tv2-tech-lead | DONE (tài liệu local, không lên GitHub) |
| 00:06 | 00:11 | phiên chính | `git fetch origin`; có nhánh TV1 `origin/coord/h009-tv1-di-import` (`73c40d2`, commit 23:59:49 ngày 04/12). Review commit: 1 tệp, 2 dòng import, khớp bàn giao H-009. Người dùng duyệt 4 quyết định CP2: M-1 không stacked, M-2, M-3, M-4 | Chỉ đọc diff. Chưa tích hợp, chưa chạy test | DONE |
| 00:21 | 00:21 | người dùng (theo thông báo) | Body PR #43 đã được cập nhật trên GitHub | Không tự kiểm chứng được từ máy này | UPDATED |
| 00:25 | 00:55 | tv2-tech-lead, tv2-devops-release, tv2-qa-security, phiên chính | V4 đang hoàn thiện: soạn ADR-019, diff LOCKED C1–C8, Owned Scope 1.3, decision-log, ánh xạ T-01…T-05, patch CODEOWNERS T-08; QA review tài liệu V4-08 PASS với finding (0 High, 3 Medium đã sửa). Gói V4 trong `_planning`. Chưa áp dụng vào repo. Không chạy test | Chỉ đọc và dry-run patch trên bản sao tạm | WIP, chờ TV1 duyệt |
| 11:12 | 11:26 | phiên chính | TC03 trên emulator `NepNha_Pixel6` (Android 16, bản debug đã gộp, Firebase Emulator `demo-nepnha`): tạo tài khoản + xác minh email; gia đình mẫu 26 người (thêm 1 người thủ công, có hôn nhân, ngày mất, ghi âm, luật gia đình); Sao lưu ngay (1 bản trong Firestore emulator, 2620 byte); xóa dữ liệu app (`pm clear`, sau khi bản sao lưu đã nằm ngoài sandbox); đăng nhập lại; Khôi phục; force-stop; mở lại | `integrity_check` ok, `foreign_key_check` rỗng, `user_version` 1. Mọi bảng giống trước sao lưu (person 26, marriage 7, death_date 6, family_rules 1, recording 1), trừ `household.created_at` đổi lúc khôi phục. Hash logic sau khôi phục = sau tắt mở lại. Bảng `reminder` = 0 trước và sau: không có màn hình nào ghi vào `reminder` ở bản này (bật nhắc chỉ xin quyền thông báo), nên phần nhắc giỗ chưa kiểm được qua UI. Không có FATAL | PASS có giới hạn (xem báo cáo) |

## Đang chờ và bị chặn

| Mục | Trạng thái | Lý do |
|---|---|---|
| H-009 | DONE | TV1 `73c40d2` đã review và cherry-pick thành `c7c2561` |
| Review 3 tệp Android của commit `cb2f980` (TV1 sửa tệp thuộc TV2) | ACCEPTED WITH MINOR FINDINGS | Theo xác nhận của người dùng |
| Body PR-1 (#43) | UPDATED lúc 00:21 | Theo thông báo của người dùng; chưa tự kiểm chứng (`gh` chưa cài) |
| CI GitHub trên `ab5afe8` và `19c0a98` | SUCCESS (run 47385605970, 47392323924) | Theo xác minh của người dùng; PR #43 đã merge `29da890` |
| Gói V4 (ADR-019, LOCKED C1–C8, CODEOWNERS T-08) | CHỜ TV1 DUYỆT (PR-1 đã merge `29da890` không kèm V4) | `_planning/Nep_Nha/V4/V4-00-PACKAGE.md`. Chưa áp dụng vào repo. ADR-019 vẫn PROPOSED; story 1.3 chưa DONE |
| Nhánh `demo/tv1-noi-duong-demo` | KHÔNG TÍCH HỢP | Theo quyết định của người dùng |
| `fix/tv1-k16-an-ten-nguoi-song` (K16) | CHƯA QUYẾT ĐỊNH | Cần quyết định riêng, không cherry-pick |
| CP2 (Drift `family.db`) | CODE XONG; ĐÃ GỘP `main` `ab3a080` (`0eed5cd`); TC03 PASS có giới hạn; CHỜ TV1 duyệt lại; PR #59 Draft, người dùng cần bỏ Draft và cập nhật mô tả. CI cho commit gộp: CHƯA KIỂM CHỨNG | Nhánh `story/1.3-drift-cp2`; source SHA đã được CI xác nhận là `29dd970` (các commit sau đó chỉ cập nhật work log, không đổi source). CI run `47418922451` SUCCESS: app 1,808 PASS, core 496 PASS, flutter analyze 0 issue. Còn CHƯA KIỂM CHỨNG: smoke test emulator/thiết bị tắt-mở lại, build release, thời gian khởi động chậm; schema-too-new vẫn nhận diện bằng chuỗi lỗi. Chưa mở M7, chưa merge PR #59 |
