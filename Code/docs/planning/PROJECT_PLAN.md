# KẾ HOẠCH TRIỂN KHAI DỰ ÁN NẾP NHÀ — NHÓM 2 THÀNH VIÊN

| | |
|---|---|
| **Dự án** | Nếp Nhà — ứng dụng Android gia phả, lịch giỗ, tra cứu phong tục có nguồn (Flutter + Firebase gói Spark) |
| **Thành viên** | TV1 — Trần Hữu Tài (chủ sản phẩm, lõi nghiệp vụ, nội dung) · TV2 — Huỳnh Văn Tại (ứng dụng Flutter, dữ liệu, Firebase, phát hành) |
| **Ngày lập** | 28/11/2026 (cuối S2) |
| **Khung thời gian** | 30/11/2026 → bảo vệ 28/12/2026 (đóng băng mã 23/12, thử nghiệm kín 14/12–27/12) |
| **Căn cứ** | Thuyết minh chi tiết (bản nộp mốc 16/11/2026): Chương 3 (FR-01…FR-18, NFR-01…NFR-10, BR-01…BR-11), Chương 4 (thiết kế), Chương 5 (TC01…TC22, Bảng 5.6), Chương 6 (sprint, phân công, rủi ro) |
| **Phạm vi tài liệu** | Chỉ phân tích và lập kế hoạch; không chỉnh sửa mã nguồn |

> **Giới hạn của bản phân tích này.** Lúc lập kế hoạch, mình **không truy cập được mã nguồn** của Nếp Nhà: không có thư mục dự án nào được kết nối, và trong các repo GitHub mình xem được cũng không có repo Nếp Nhà. Vì vậy, trạng thái chức năng ở mục 2 lấy từ thuyết minh. Tại mốc 16/11, thuyết minh ghi rõ là *chưa lập trình*. Các việc của S2 (16/11–29/11) được đánh dấu **“cần xác minh”**. Việc đầu tiên của kế hoạch (A-01, A-02, ngày 30/11) là rà repo, điền trạng thái thật, rồi chọn kịch bản A hoặc B ở mục 11. Cây thư mục ở mục 3 là **cấu trúc đề xuất** dựng từ thiết kế ở Chương 4. Nếu repo đã có cấu trúc khác, giữ nguyên cách chia quyền sở hữu và chỉ đổi đường dẫn.

---

## 1. Tóm tắt

- **Còn lại:** 24 ngày làm việc trước khi đóng băng mã. Toàn bộ phần lập trình, 20/30 thẻ phong tục, 3 mẫu văn khấn bậc B, kiểm thử, phát hành thử nghiệm kín và báo cáo cuối chưa làm.
- **Cách chia:** chia theo **thư mục sở hữu** để hai người code song song gần như không chạm file của nhau. TV1 sở hữu `packages/nepnha_core` (Dart thuần), `content/` và 3 tính năng gắn chặt với lõi: Xưng hô, Phong tục, Văn khấn. TV2 sở hữu phần còn lại của `app/`, `firebase/` và phát hành. Hai bên giao tiếp qua **hợp đồng interface** trong `nepnha_core/ports`, được chốt từ F-02.
- **Khối lượng S3–S4 (đã gồm review và tích hợp):** TV1 **90,75 h**, TV2 **92,75 h**, lệch 2 %. Năng lực mỗi người là 126 h. Đã giữ **20 % = 25,2 h/người** làm dự phòng, còn khoảng 8–10 h/người chưa phân bổ để bù cho việc S2 chưa xong.
- **Mốc quan trọng nhất:** bản thử nghiệm kín phải lên Google Play **trước 11/12** (sớm hơn kế hoạch gốc 3 ngày). Đợt thử 14/12–27/12 dài đúng 14 ngày, nên chỉ trễ 1 ngày là trượt tiêu chí “12 người × 14 ngày”.
- **Rủi ro lớn nhất:** nếu S2 chưa xong phần lõi lịch, gia phả và tài khoản (kịch bản B, tối đa khoảng 105 h), khối lượng sẽ vượt năng lực. Khi đó phải báo giảng viên theo quy tắc 6.4 ngay trong tuần đầu, không đợi đến 13/12.

---

## 2. Phân tích hiện trạng dự án

### 2.1. Kiến trúc mục tiêu (theo Chương 4)

```
Giao diện (Flutter, Material 3)          ← app/lib/features/**
   ↓
Điều khiển, trạng thái (Riverpod)        ← app/lib/features/**/controller
   ↓
Nghiệp vụ (Dart thuần, kiểm thử không cần máy)   ← packages/nepnha_core
   LunarCalendarService · GioScheduler · KinshipService · QaService
   RitualService · PromptService · ExportPolicy
   ↓
Dữ liệu                                   ← app/lib/data, app/lib/services
   FamilyRepository (SQLite/drift) · ContentRepository (SQLite chỉ đọc, FTS5)
   BackupRepository (Cloud Firestore) · AuthService (Firebase Auth)
```

Mỗi lớp chỉ gọi lớp ngay dưới nó, và lõi không phụ thuộc Flutter hay Firebase (NFR-09). Đây cũng là đường ranh tự nhiên để chia việc cho hai người.

### 2.2. Đã hoàn thành (có minh chứng trong thuyết minh)

| Hạng mục | Nội dung | Vị trí |
|---|---|---|
| Đặc tả yêu cầu | 18 FR, 10 NFR, 20 use case, 11 quy tắc nghiệp vụ, lược đồ trạng thái ngày mất | Chương 3 |
| Thiết kế | Kiến trúc 4 lớp, 5 quyết định thiết kế, 3 lược đồ lớp, 3 lược đồ tuần tự, lược đồ CSDL, cấu trúc Firestore và luật bảo mật, thiết kế 7 mô-đun, 8 màn hình (ảnh thiết kế) | Chương 4 |
| Kế hoạch kiểm thử | 22 ca kiểm thử, 4 bộ kiểm thử cho phần rủi ro, bộ ngày thử, tiêu chí nghiệm thu, ma trận truy vết | Chương 5 |
| Khảo sát sản phẩm | 23 sản phẩm, đối chiếu đổi ngày | Chương 2, Phụ lục A, B |
| Kế hoạch | Sprint, phân công RACI, quy trình nhóm, kiểm soát phạm vi, phát hành, rủi ro | Chương 6 |

### 2.3. Trạng thái từng chức năng

Chú thích: ✅ xong · 🔶 S2 đã lên kế hoạch, **cần xác minh trong repo** · ⬜ chưa làm

| Mục ĐK | Chức năng | Yêu cầu | Trạng thái tại 16/11 | Việc trong kế hoạch này |
|---|---|---|---|---|
| — | Khung dự án, CI | NFR-08, NFR-09 | 🔶 | F-01 |
| — | Model + interface lõi | NFR-09 | 🔶 | F-02 |
| 1.1 | Lõi lịch âm theo thời kỳ, vùng | FR-07, NFR-01 | 🔶 | C-01, C-02, C-03 |
| 1.1 | Gia phả, hồ sơ, thêm nhanh, nhập ngày mất | FR-05…FR-07 | 🔶 | C-10, F-03, U2-01, U2-02 |
| 1.3 | Bộ tính vai vế, xưng hô | FR-09 | 🔶 lõi / ⬜ màn hình | C-05, U1-01 |
| Bổ sung | Đăng ký, đăng nhập, quên mật khẩu | FR-01, FR-02 | 🔶 | F-04 |
| Bổ sung | Tài khoản Play, trang riêng tư, trang xóa tài khoản | Bảng 6.4 | 🔶 | F-05 |
| 3.1 | Lịch giỗ 20 năm, lễ tết, nhắc, .ics, lời mời | FR-14, FR-15 | ⬜ | C-04, U2-03, U2-04 |
| 3.1 | Nếp nhà | FR-16 | ⬜ | U2-05 |
| 1.2 | Câu hỏi gợi ý, ghi âm lời kể | FR-08 | ⬜ | C-08, U2-06 |
| 2.1–2.4 | Tra cứu, hỏi đáp có cổng nguồn, từ chối bói toán | FR-10…FR-13 | ⬜ | C-06, C-07, U1-02 |
| 2.1–2.2 | 30 thẻ phong tục nguồn A/B | Bảng 5.6 | ⬜ 0/30 (S2 dự kiến 10) | K-00, K-01a…d |
| 3.2 | Văn khấn tự điền danh xưng | FR-17 | ⬜ (chưa có mẫu bậc B) | C-09, K-02, U1-03 |
| 3.3 | Xuất PDF, tệp .nepnha | FR-03, FR-18 | ⬜ | C-11, C-12, U2-10, U2-11 |
| Bổ sung | Sao lưu, khôi phục, luật bảo mật, xóa tài khoản | FR-03, FR-04, NFR-06 | ⬜ | U2-07, U2-08, U2-09 |
| Chung | Thử nghiệm kín, chấp nhận, SUS | NFR-05, Bảng 5.6 | ⬜ | R-01…R-04 |
| — | Khảo sát 100 phiếu, phỏng vấn 8 người (H1–H7) | Bảng 1.2 | 🔶 | Q-00, Q-01 |
| Làm thêm | Hỏi kịp, sơ đồ cây đồ họa, danh xưng bên ngoại… | Mục 6.4 | ⬜ | **Không lập lịch.** Chỉ làm khi mọi mục đạt mức tối thiểu (quy tắc 6.4.1) |

### 2.4. Những điểm cần cải thiện trong đặc tả, thiết kế và kế hoạch gốc

| # | Vấn đề phát hiện | Tác động | Đề xuất trong kế hoạch này |
|---|---|---|---|
| I-1 | Kế hoạch gốc không ước lượng giờ và không có dự phòng | Không biết sprint có vừa không | Ước lượng từng việc; giữ 20 % (mục 5) |
| I-2 | Đợt thử nghiệm kín 14/12–27/12 dài vừa đúng 14 ngày | Trễ 1 ngày là trượt tiêu chí Bảng 5.6 | R-01 đẩy bản lên kênh kín **trước 11/12** và có ≥12 người opt-in trước 13/12 |
| I-3 | TV1 vừa soạn **toàn bộ** 30 thẻ vừa làm toàn bộ lõi (RACI Bảng 6.1) | TV1 thành nút cổ chai, TV2 thiếu việc ở S3 | 20 thẻ còn lại chia TV1 11, TV2 9; **duyệt chéo** (vẫn đúng BR-08: người duyệt khác người soạn) |
| I-4 | NFR-07 (gia phả 200 người < 1 s, tra cứu < 0,3 s) không có trong ca kiểm thử nào | Không có bằng chứng nghiệm thu | Thêm vào tiêu chí của U2-01 và U1-02 |
| I-5 | “Sao lưu của tôi bắt buộc mật khẩu” nhưng chưa chọn cách mã hóa | Dễ làm sai hoặc làm 2 lần | Chốt cách mã hóa (ví dụ zip AES-256) trong buổi tích hợp ngày 13/12, trước khi làm U2-10 |
| I-6 | Chưa có mẫu văn khấn bậc B; đáp án xưng hô chưa đối chiếu sách bậc B | Mục 3.2 và 1.3 có thể không đạt (R3) | K-02 tách riêng, có mốc; báo giảng viên nếu đến 13/12 chưa có sách |
| I-7 | Chưa có quy định nhánh, PR, quyền sở hữu file trên GitHub | Xung đột mã khi hai người cùng sửa router, pubspec, schema | Mục 4 |
| I-8 | Mã sinh tự động (drift `*.g.dart`) và `pubspec.lock` hay gây xung đột | Mất thời gian gộp | Quy tắc file nóng (mục 4.3) |
| I-9 | Ngưỡng hỏi đáp 0,6/0,34 mới là giá trị khởi đầu | Sai số trả lời | C-06 hiệu chỉnh trên bộ 60 câu do **TV2** lập (độc lập với người soạn đa số thẻ) |
| I-10 | Trang web xóa tài khoản (yêu cầu của Google Play) chưa có người phụ trách | Bị từ chối khi xét duyệt | F-05 (TV2) |

---

## 3. Cấu trúc mã nguồn đề xuất và quyền sở hữu

```
nep_nha/
├── packages/nepnha_core/                ── TV1 (Dart thuần, không import Flutter/Firebase)
│   ├── lib/src/models/                  ── TV1 + TV2 cùng duyệt (hợp đồng)
│   ├── lib/src/ports/                   ── TV1 + TV2 cùng duyệt (hợp đồng)
│   ├── lib/src/calendar/                ── TV1  astro, lunar_converter, era_rules, can_chi, solar_term
│   ├── lib/src/gio/                     ── TV1  gio_scheduler, holidays, reminder_plan
│   ├── lib/src/kinship/                 ── TV1  path_finder, kinship_service, rules_north, rules_south
│   ├── lib/src/family/                  ── TV1  family_graph
│   ├── lib/src/qa/                      ── TV1  normalizer, refusal_filter, qa_service, publish_gate
│   ├── lib/src/prompts/                 ── TV1  prompt_service, missing_items
│   ├── lib/src/ritual/                  ── TV1  ritual_service, honorific_rules
│   ├── lib/src/export/                  ── TV1  export_policy, merge_detector
│   └── test/**                          ── TV1 (riêng test/qa/fixtures/questions.yaml: TV2)
├── content/                             ── TV1 (mỗi thẻ 1 file YAML, nên không xung đột)
│   ├── cards/<chu-de>/<ma-the>.yaml     ── người soạn ghi `author`, người duyệt ghi `reviewed_by`
│   ├── sources.yaml · prompts.yaml · rituals/*.yaml · schema/
├── tools/build_content_db.dart          ── TV1
├── app/                                 ── TV2 (trừ 3 thư mục tính năng của TV1)
│   ├── pubspec.yaml                     ── TV2 (file nóng, xem 4.3)
│   ├── lib/main.dart, lib/app/router.dart, lib/app/theme.dart   ── TV2 (file nóng)
│   ├── lib/data/db/**                   ── TV2 (schema + migration)
│   ├── lib/data/*_repository.dart       ── TV2
│   ├── lib/services/**                  ── TV2  auth, backup, notification, ics, pdf_export, nepnha_archive
│   ├── lib/features/auth|today|calendar|family_tree|person|death_date|reminders|
│   │              family_rules|recording|backup|export|account/**   ── TV2
│   ├── lib/features/kinship/**          ── TV1
│   ├── lib/features/customs/**          ── TV1 (gồm data/content_repository.dart)
│   ├── lib/features/ritual/**           ── TV1
│   └── assets/content.db                ── sinh bởi tools/ (không sửa tay)
├── firebase/  firestore.rules, firebase.json, test/**   ── TV2
├── site/      privacy.html, delete-account.html          ── TV2
├── docs/                                ── planning, testing, modules, release, report, slides
└── .github/   workflows/ci.yml, CODEOWNERS, pull_request_template.md   ── TV2 (thiết lập), TV1 duyệt
```

---

## 4. Chiến lược hạn chế xung đột trên GitHub

### 4.1. Nguyên tắc
1. **Một thư mục, một chủ.** Không sửa file thuộc thư mục của người kia. Cần thay đổi thì mở issue hoặc nhờ chủ làm. Riêng hợp đồng `models/`, `ports/` cần cả hai duyệt.
2. **Hợp đồng trước, cài đặt sau.** F-02 chốt model và interface. TV2 cài đặt `FamilyReader` trong `app/lib/data`, TV1 viết lõi dựa trên interface đó. Khi chưa có lõi, TV2 dùng bản giả (fake) để làm giao diện.
3. **Đăng ký sẵn mọi thứ dùng chung ở F-01, F-03.** Router đã có route stub cho cả 8 màn hình. Schema drift đã có đủ mọi bảng của Hình 4.8. Sau đó gần như không ai phải sửa router hay schema nữa.
4. **Nhánh sống ngắn, gộp hằng ngày** (trunk-based): mỗi PR không quá khoảng 400 dòng và không mở quá 2 ngày.

### 4.2. Quy ước Git
| Quy ước | Nội dung |
|---|---|
| Nhánh | `tv1/C-04-gio-scheduler`, `tv2/U2-07-backup` (người + mã việc + mô tả) |
| Commit | `C-04: tính lịch giỗ 20 năm (BR-03)`, tức là bắt đầu bằng mã việc để truy vết |
| Bảo vệ `main` | Bắt buộc PR, CI xanh, 1 review của người kia; squash merge; cấm push thẳng |
| Đồng bộ | `git pull --rebase origin main` mỗi sáng và trước khi mở PR |
| CODEOWNERS | `/packages/nepnha_core/ @TV1` · `/packages/nepnha_core/lib/src/{models,ports}/ @TV1 @TV2` · `/content/ @TV1` · `/app/lib/features/{kinship,customs,ritual}/ @TV1` · `/app/ @TV2` · `/firebase/ @TV2` |
| Bảng việc | GitHub Projects: mỗi thẻ việc mang mã ở mục 6, nhãn `TV1`/`TV2`, `code`/`test`/`content`/`docs`, mã mục đăng ký |

### 4.3. File nóng và cách xử lý
| File | Chủ | Quy tắc |
|---|---|---|
| `app/pubspec.yaml`, `pubspec.lock` | TV2 | TV1 cần thư viện thì ghi trong PR hoặc issue; TV2 thêm qua 1 PR riêng, gộp trong ngày. Không ai tự sửa `pubspec.lock` bằng tay |
| `app/lib/app/router.dart` | TV2 | Mỗi tính năng tự export `xxxRoutes` trong thư mục của mình; `router.dart` chỉ ghép danh sách, đã đăng ký sẵn từ F-01 |
| `app/lib/data/db/**` | TV2 | Chỉ TV2 viết migration. TV1 cần cột mới thì mở issue |
| `*.g.dart`, `*.freezed.dart` | — | **Không commit.** Đưa vào `.gitignore`; CI và mỗi máy tự chạy `build_runner` |
| `app/assets/content.db` | TV1 | Sinh từ `content/**` bằng `tools/build_content_db.dart`; không sửa tay. Nếu xung đột thì dựng lại, không gộp |
| `docs/testing/test-report.md` | Cả hai | Mỗi người chỉ sửa các dòng ca kiểm thử mình chạy (R-04a, R-04b) |

---

## 5. Năng lực, ước lượng và dự phòng 20 %

**Giả định:** mỗi người làm **6 giờ/ngày, 6 ngày/tuần** (thứ Hai đến thứ Bảy). Chủ nhật dành cho trình diễn và rút kinh nghiệm theo quy trình 6.2, không tính giờ. Ước lượng đã tính việc dùng AI hỗ trợ viết mã, như thuyết minh cho phép ở mục 6.2. Nếu số giờ thực tế khác, nhân năng lực theo tỉ lệ rồi xem lại mục 11.

| Sprint | Ngày làm | Năng lực/người | Dự phòng 20 % | Trần lập kế hoạch | TV1 đã xếp | TV2 đã xếp |
|---|---:|---:|---:|---:|---:|---:|
| S3a 30/11–06/12 | 6 | 36 h | 7,2 h | 28,8 h | 28 h | 28,5 h |
| S3b 07/12–13/12 | 6 | 36 h | 7,2 h | 28,8 h | 28,75 h | 27,25 h |
| S4a 14/12–20/12 | 6 | 36 h | 7,2 h | 28,8 h | 27 h | 28 h |
| S4b 21/12–23/12 | 3 | 18 h | 3,6 h | 14,4 h | 7 h | 9 h |
| **Cộng S3–S4** | **21** | **126 h** | **25,2 h** | **100,8 h** | **90,75 h** | **92,75 h** |
| S5 24/12–27/12 (tài liệu) | 4 | 24 h | 4,8 h | 19,2 h | 15 h | 17 h |

- **Dự phòng 20 % (25,2 h/người)** chỉ dùng cho lỗi phát sinh và việc trễ trong sprint. Không dùng để làm thêm tính năng.
- **Khoảng còn trống** (TV1 10,05 h, TV2 8,05 h, phần lớn ở S4b) là đệm cho việc S2 chưa xong (kịch bản B) và cho việc ổn định hóa trước khi đóng băng mã.
- **Cơ cấu khối lượng S3–S5 mỗi người:**

| Loại việc | TV1 | TV2 |
|---|---:|---:|
| Lập trình (lõi, màn hình, dịch vụ) | 43,5 h | 46 h |
| Kiểm thử (bộ test, máy thật, chấp nhận, kiểm thử chéo) | 7 h | 13 h |
| Nội dung (soạn thẻ, văn khấn, đối chiếu xưng hô) | 17 h | 9 h |
| Duyệt thẻ của người kia | 2,25 h | 2,75 h |
| Review mã + buổi tích hợp | 14 h | 14 h |
| Phát hành | — | 7 h |
| Tài liệu, khảo sát, báo cáo, slide | 22 h | 18 h |
| **Tổng** | **105,75 h** | **109,75 h** |

> Riêng phần kiểm thử đơn vị trong lõi đã nằm trong giờ của từng việc lập trình (Definition of Done, mục 10). Dòng “Kiểm thử” chỉ tính các việc kiểm thử đứng riêng.

---

## 6. Danh sách nhiệm vụ theo sprint

Quy ước mã: **F** nền tảng · **C** lõi Dart (TV1) · **U1** màn hình của TV1 · **U2** ứng dụng/dịch vụ của TV2 · **K** nội dung · **R** phát hành, kiểm thử · **Q** khảo sát · **D** tài liệu · **A** quản lý. Đường dẫn `core/` viết tắt cho `packages/nepnha_core/`.

#### S2 — 16/11–29/11 (đã qua, **cần xác minh**)

| Mã | Mô-đun | Nhiệm vụ | Làm | Review | Giờ | Phụ thuộc | File / thư mục | Tiêu chí nghiệm thu |
|---|---|---|---|---|---:|---|---|---|
| F-01 | Nền tảng | Khung monorepo Flutter, targetSdk 36, Riverpod, go_router, theme M3 chữ lớn, CI GitHub Actions, CODEOWNERS, route/DB stub cho mọi tính năng | TV2 | TV1 | 6 | — | `app/pubspec.yaml`, `app/android/**`, `app/lib/main.dart`, `app/lib/app/{router,theme}.dart`, `.github/**` | `flutter build apk --release` chạy; `targetSdkVersion 36`; CI chạy `dart test` + `flutter analyze` trên mọi PR; 5 thẻ điều hướng mở được màn hình stub (NFR-08, NFR-09) |
| F-02 | Lõi Dart | Package `nepnha_core`: model (Person, Marriage, DeathDate, DateStatus, Card, Source…) và cổng giao tiếp (`FamilyReader`, `ContentReader`) — **chốt hợp đồng** | TV1 | TV2 | 5 | — | `packages/nepnha_core/lib/src/models/**`, `lib/src/ports/**` | Không import Flutter/Firebase (`dart pub deps` kiểm); model khớp Hình 4.2–4.3; TV2 đã duyệt interface |
| C-01 | Lõi lịch | Thuật toán âm lịch viết lại từ mô tả của Hồ Ngọc Đức (Meeus: sóc, kinh độ Mặt Trời), tham số múi giờ, can chi, tiết khí | TV1 | TV2 | 10 | F-02 | `core/lib/src/calendar/{astro,lunar_converter,can_chi,solar_term}.dart` | API đổi dương↔âm theo UTC+7/UTC+8; Tết 2007 khác nhau giữa hai múi; không chép mã gốc (R10) |
| C-02 | Lõi lịch | Quy tắc chọn lịch theo thời kỳ, vùng (Bảng 2.3); trả phương án + cờ “cần hỏi”; kiểm ngày âm hợp lệ; nhãn “chưa kiểm chứng” | TV1 | TV2 | 5 | C-01 | `core/lib/src/calendar/{era_rules,lunar_calendar_service}.dart` | TC08 (29/1/1968 chưa rõ miền → 2 phương án), TC09 (từ chối tháng Giêng nhuận 2021) đạt ở mức đơn vị |
| C-03 | Lõi lịch | Bộ kiểm thử lịch: quét 146.828 lượt 1900–2100 × 2 múi; bộ ca có đáp án (Bảng 5.3) | TV1 | TV2 | 5 | C-02 | `core/test/calendar/**` | Quét 0 lỗi, không “ngày 0”/tháng nhuận giả (NFR-01); mọi ca có đáp án ghi nguồn và đạt |
| C-05 | Xưng hô | KinshipService: tìm đường ngắn nhất ưu tiên huyết thống (≤2 bước vợ chồng, ≤9 bước), rút gọn anh chị em theo nhánh, luật Bắc/Nam, giải thích, “chưa hỗ trợ” | TV1 | TV2 | 12 | F-02 | `core/lib/src/kinship/**`, `core/test/kinship/**` | 100 % bộ cặp (gồm cặp vai vế ngược tuổi, cặp ngoài phạm vi); Bảng 5.2 đúng cả hai miền |
| C-10 | Gia phả | FamilyGraph: tính đời, nhánh; thêm nhanh theo quan hệ, tự tạo người “chưa rõ tên”; cờ “cần bổ sung” | TV1 | TV2 | 2 | F-02 | `core/lib/src/family/family_graph.dart` | TC07 đạt ở mức đơn vị: thêm “ông nội” khi chưa có bố → bố “chưa rõ tên”, ông ở đời +2 |
| F-03 | Dữ liệu | CSDL drift theo Hình 4.8 (đủ mọi bảng ngay từ đầu), FamilyRepository cài đặt `FamilyReader`, migration v1 | TV2 | TV1 | 8 | F-02 | `app/lib/data/db/**`, `app/lib/data/family_repository.dart` | Mọi bảng Hình 4.8 có; không có cột sức khỏe/nguyên nhân mất (NFR-06); test repository trên DB in-memory |
| F-04 | Tài khoản | Firebase (gói Spark), đăng ký + thư xác minh, đăng nhập/đăng xuất, quên mật khẩu; 3 màn hình vào ứng dụng | TV2 | TV1 | 8 | F-01 | `app/lib/services/auth_service.dart`, `app/lib/features/auth/**`, `firebase/firebase.json` | TC01, TC02 đạt; mật khẩu ≥ 8 ký tự; dự án chỉ bật dịch vụ gói Spark (NFR-10) |
| F-05 | Phát hành | Tài khoản Google Play Console + xác minh danh tính; trang chính sách riêng tư và trang yêu cầu xóa tài khoản (GitHub Pages) | TV2 | TV1 | 3 | — | `site/{privacy,delete-account}.html` | Tài khoản đã xác minh; hai URL công khai truy cập được |
| U2-01 | Gia phả | Màn hình Gia phả theo đời/nhánh, hồ sơ người (CRUD, ảnh), thêm nhanh theo quan hệ, dấu “cần bổ sung” | TV2 | TV1 | 12 | F-03, C-10 | `app/lib/features/family_tree/**`, `app/lib/features/person/**` | Gia phả mẫu 4 đời, 25 người nhập được; TC07 đạt trên giao diện; mở 200 người < 1 s (NFR-07) |
| U2-02 | Gia phả | Nhập ngày mất âm/dương/chỉ năm; hiện phương án khi lệch, chọn, ghi nguồn; trạng thái ngày mất (Hình 3.4) | TV2 | TV1 | 6 | C-02, F-03 | `app/lib/features/death_date/**` | TC08, TC09 đạt trên giao diện; ngày “Cần xác nhận” không sinh lịch giỗ (BR-02, BR-03) |
| K-00 | Nội dung | 10 thẻ đầu (TV1 soạn, TV2 duyệt) + sổ nguồn | TV1 | TV2 | 10 | — | `content/cards/*.yaml`, `content/sources.yaml` | 10 thẻ có nguồn bậc A/B, vị trí trích, người duyệt ≠ người soạn (BR-08) |
| K-00R | Nội dung | Duyệt 10 thẻ đầu | TV2 | — | 2,5 | K-00 | `content/cards/*.yaml` (chỉ trường `reviewed_by`) | Mỗi thẻ có `reviewed_by` = TV2 và ghi chú duyệt |
| Q-00 | Khảo sát | Phát phiếu khảo sát (≥100), phỏng vấn 8 người lớn tuổi | TV1 | TV2 | 6 | — | `research/**` (thư mục chung, không nằm trong repo mã) | Có dữ liệu thô cho H1–H7 |
| Q-00b | Khảo sát | Hỗ trợ khảo sát, phỏng vấn | TV2 | — | 4 | — | `research/**` | Phần phỏng vấn được giao đã có ghi âm, biên bản |

**Tổng S2:** TV1 55 h · TV2 49,5 h


#### S3a — 30/11–06/12

| Mã | Mô-đun | Nhiệm vụ | Làm | Review | Giờ | Phụ thuộc | File / thư mục | Tiêu chí nghiệm thu |
|---|---|---|---|---|---:|---|---|---|
| A-01 | Quản lý | Rà repo đối chiếu bảng trạng thái mục 2.3; cập nhật kế hoạch theo kịch bản A/B | TV1 | TV2 | 2 | — | `docs/planning/PROJECT_PLAN.md` | Mọi việc S2 có trạng thái Đạt/Chưa kèm bằng chứng (PR, test) |
| A-02 | Quản lý | Rà repo (phần ứng dụng, Firebase, Play Console) | TV2 | TV1 | 2 | — | — | Như A-01; xác nhận tình trạng tài khoản Play |
| C-04 | Lịch giỗ | GioScheduler: lịch giỗ 20 năm, lễ tết (Thanh minh theo 15°, tất niên), BR-03…BR-07, mốc nhắc 7/3/1/0 ngày — **làm đầu tiên, xong trước 2/12** | TV1 | TV2 | 6 | C-02 | `core/lib/src/gio/**`, `core/test/gio/**` | TC15 (Tết 06/02/2027, Thanh minh 05/04/2027, ông Công ông Táo 19/01/2028) và TC17 đạt ở mức đơn vị; lịch 20 năm khớp bộ ca |
| C-07 | Tra cứu | Pipeline nội dung: lược đồ YAML (thẻ, nguồn, mẫu văn khấn), công cụ dựng `content.db` có FTS5 (có dấu + bỏ dấu), cổng phát hành chặn thẻ thiếu nguồn A/B | TV1 | TV2 | 6 | F-02 | `content/schema/**`, `tools/build_content_db.dart`, `app/assets/content.db` (tệp sinh) | CI dựng lại `content.db` từ YAML; thẻ chỉ có nguồn bậc C bị loại (TC13, BR-08); `isPublishable()` có test |
| C-08 | Lời kể | PromptService: ≥15 câu hỏi gợi ý thuộc 3 chủ đề (Phụ lục C); xét 6 mục còn thiếu để đưa câu hỏi lên đầu | TV1 | TV2 | 3 | F-02 | `core/lib/src/prompts/**`, `content/prompts.yaml` | TC10 (mục lời dặn còn thiếu → câu hỏi lời dặn đứng đầu) đạt ở mức đơn vị |
| K-01a | Nội dung | Soạn 6 thẻ (tổng đạt 20 trước 6/12 — mốc mục 6.4.3) | TV1 | TV2 | 6 | C-07 | `content/cards/*.yaml` | 6 thẻ đủ trường, có nguồn A/B và vị trí trích |
| K-01aR | Nội dung | Duyệt 4 thẻ của TV2 | TV1 | — | 1 | K-01b | `content/cards/*.yaml` | `reviewed_by` = TV1 |
| U2-03 | Lịch giỗ | Màn hình Hôm nay (ngày âm/dương, can chi, giỗ sắp tới, mục Cần xem) và Lịch tháng (ngày âm dưới mỗi ngày dương, đánh dấu giỗ/lễ) | TV2 | TV1 | 7 | C-04, F-03 | `app/lib/features/today/**`, `app/lib/features/calendar/**` | Ngày luôn hiện cả âm và dương; ngày giỗ/lễ khớp GioScheduler; widget test luồng chính |
| U2-04 | Nhắc | Nhắc 7/3/1/0 ngày (exact alarm, đặt lại sau khởi động máy), xin quyền đúng lúc; thêm vào lịch điện thoại (.ics); soạn lời mời giỗ qua chia sẻ | TV2 | TV1 | 7 | C-04 (từ 3/12) | `app/lib/services/notification_service.dart`, `app/lib/services/ics_service.dart`, `app/lib/features/reminders/**` | Nhắc đến đúng ngày sau khởi động lại trên máy dev; tệp .ics mở được trong Google Calendar; lời mời gửi được qua Zalo |
| K-01b | Nội dung | Soạn 4 thẻ | TV2 | TV1 | 4 | C-07 | `content/cards/*.yaml` | Như K-01a |
| K-01bR | Nội dung | Duyệt 6 thẻ của TV1 | TV2 | — | 1,5 | K-01a | `content/cards/*.yaml` | `reviewed_by` = TV2 |
| K-03 | Kiểm thử | Bộ ≥60 câu hỏi thử có đáp án (gồm 10 câu bói toán, xem ngày; câu viết khác mẫu) — TV2 lập để độc lập với người soạn đa số thẻ | TV2 | TV1 | 3 | — | `core/test/qa/fixtures/questions.yaml` | ≥60 câu, mỗi câu có đáp án mong đợi (mã thẻ / từ chối / “chưa có giải đáp”) |
| — | Chung | Review mã của người kia (2,5 h) + buổi tích hợp (1,5 h) | Cả hai | — | 4+4 | — | — | Mục 10 |

**Tổng S3a:** TV1 28 h · TV2 28,5 h


#### S3b — 07/12–13/12

| Mã | Mô-đun | Nhiệm vụ | Làm | Review | Giờ | Phụ thuộc | File / thư mục | Tiêu chí nghiệm thu |
|---|---|---|---|---|---:|---|---|---|
| C-06 | Hỏi đáp | QaService: chuẩn hóa, bỏ dấu, lọc câu bói toán, ngưỡng 0,6/0,34, gợi ý tối đa 3 câu; hiệu chỉnh ngưỡng trên K-03 | TV1 | TV2 | 6 | C-07, K-03 | `core/lib/src/qa/**`, `core/test/qa/**` | Trên bộ K-03: 0 câu thiếu nguồn được trả lời, 10/10 câu bói toán bị từ chối (NFR-02, TC13, TC14) |
| U1-02 | Tra cứu | Màn hình Phong tục: tìm có dấu/không dấu, lọc 6 chủ đề, chi tiết thẻ (bậc nguồn, vị trí, vùng miền, lịch sử), hỏi đáp; ContentRepository đọc `content.db` | TV1 | TV2 | 7 | C-06, C-07 | `app/lib/features/customs/**` (gồm `data/content_repository.dart`) | TC12 (“ban tho” = “bàn thờ”), TC13, TC14 đạt trên giao diện; tra cứu < 0,3 s (NFR-07) |
| U1-01 | Xưng hô | Màn hình xưng hô: chọn hai người, chọn miền, hiện hai chiều kèm giải thích | TV1 | TV2 | 4 | C-05 | `app/lib/features/kinship/**` | TC11 đạt; ngoài phạm vi hiện “chưa hỗ trợ” |
| C-12 | Xuất sổ | ExportPolicy: lọc thông tin người còn sống (chỉ họ tên, quan hệ) dùng chung cho PDF và .nepnha “Gửi họ hàng” — **xong trước 13/12** | TV1 | TV2 | 1,5 | F-02 | `core/lib/src/export/export_policy.dart` | Test: bản lọc không còn trường nào khác của người còn sống (NFR-06) |
| K-01c | Nội dung | Soạn 5 thẻ (tổng 30) | TV1 | TV2 | 5 | C-07 | `content/cards/*.yaml` | Như K-01a |
| K-01cR | Nội dung | Duyệt 5 thẻ của TV2 | TV1 | — | 1,25 | K-01d | `content/cards/*.yaml` | `reviewed_by` = TV1 |
| U2-05 | Nếp nhà | Màn hình nếp nhà (FR-16): tiên thường, cách giỗ khi mất ngày 30 / tháng nhuận, lễ tết nhà làm, giờ nhắc, quy tắc riêng | TV2 | TV1 | 3 | C-04 | `app/lib/features/family_rules/**` | TC17 đạt trên giao diện: lựa chọn được lưu và áp dụng cho năm sau |
| U2-06 | Lời kể | Ghi âm theo câu hỏi gợi ý; xin quyền micro khi bấm; lời đồng ý ở đầu; gắn người kể, người được kể; phát lại | TV2 | TV1 | 6 | C-08, F-03 | `app/lib/features/recording/**` | TC10 đạt trên máy thật; không gợi ý ghi âm trẻ em |
| K-01d | Nội dung | Soạn 5 thẻ (tổng 30) | TV2 | TV1 | 5 | C-07 | `content/cards/*.yaml` | Như K-01a |
| K-01dR | Nội dung | Duyệt 5 thẻ của TV1 | TV2 | — | 1,25 | K-01c | `content/cards/*.yaml` | `reviewed_by` = TV2 |
| R-01 | Phát hành | Bản phát hành có ký, khai báo An toàn dữ liệu, hồ sơ cửa hàng; đẩy lên kênh thử nghiệm kín **trước 11/12**; mời 20 người, ≥12 người đã opt-in trước 13/12 | TV2 | TV1 | 4 | U2-03…U2-06, U1-01, U1-02 | `app/android/app/build.gradle.kts`, `docs/release/**` | Bản được Google duyệt trên kênh kín; ≥12 người tham gia từ 14/12 |
| R-02 | Kiểm thử | Thử trên máy thật 3 hãng: nhắc sau khởi động lại, khi tiết kiệm pin; chế độ máy bay | TV2 | TV1 | 4 | U2-04 | `docs/testing/device-matrix.md` | TC16, TC21 đạt trên 3 hãng (NFR-03, NFR-04); có ảnh chụp làm minh chứng |
| — | Chung | Review mã của người kia (2,5 h) + buổi tích hợp (1,5 h) | Cả hai | — | 4+4 | — | — | Mục 10 |

**Tổng S3b:** TV1 28,75 h · TV2 27,25 h


#### S4a — 14/12–20/12

| Mã | Mô-đun | Nhiệm vụ | Làm | Review | Giờ | Phụ thuộc | File / thư mục | Tiêu chí nghiệm thu |
|---|---|---|---|---|---:|---|---|---|
| C-11 | Xuất sổ | Phát hiện người trùng khi nhập .nepnha và đề xuất gộp (họ tên, năm sinh, cha mẹ) — **làm ngày 14/12** | TV1 | TV2 | 2 | F-02 | `core/lib/src/export/merge_detector.dart` | Test: người trùng được phát hiện; không gộp khi chưa hỏi |
| C-09 | Văn khấn | RitualService: tự điền ngày âm, năm can chi, danh xưng (Hiển khảo, Hiển tổ khảo…), ngoài phạm vi để trống “cần người am hiểu xác nhận” | TV1 | TV2 | 4 | C-01, C-05 | `core/lib/src/ritual/**` | TC18, TC19 đạt ở mức đơn vị (BR-09) |
| K-02 | Nội dung | ≥3 mẫu văn khấn nguyên lời từ sách bậc B; đối chiếu bộ cặp xưng hô và danh xưng với sách bậc B | TV1 | TV2 | 6 | C-07 | `content/rituals/*.yaml`, `core/test/kinship/fixtures/**` | 3 mẫu có nguồn bậc B kèm trang; đáp án xưng hô ghi nguồn đối chiếu (Bảng 5.6 mục 1.3, 3.2) |
| U1-03 | Văn khấn | Màn hình văn khấn: ô tự điền tô màu, sửa tay, ô trống có ghi chú | TV1 | TV2 | 4 | C-09, K-02 | `app/lib/features/ritual/**` | TC18, TC19 đạt trên giao diện |
| R-03 | Kiểm thử | Kiểm thử chấp nhận: 5 người thêm người đã khuất đầu tiên (< 60 s), 10 phiếu SUS (5 trẻ, 5 lớn tuổi) | TV1 | TV2 | 4 | R-01 | `docs/testing/acceptance.md` | 5/5 người < 60 s; SUS ≥ 68 (NFR-05, H4) |
| R-04a | Kiểm thử | Kiểm thử chéo: chạy TC01–TC07, TC16, TC20–TC22 (phần do TV2 làm) | TV1 | — | 3 | U2-* | `docs/testing/test-report.md` | Mỗi ca có kết quả Đạt/Không đạt và bằng chứng; lỗi mở thành issue |
| U2-07 | Sao lưu | BackupService/Repository: nén, chia phần < 900 KiB, ghi tài liệu mô tả sau cùng, giữ 2 bản, khôi phục trên máy khác; chỉ cho khi email đã xác minh | TV2 | TV1 | 8 | F-03, F-04 | `app/lib/services/backup_service.dart`, `app/lib/data/backup_repository.dart`, `app/lib/features/backup/**` | TC03, TC04 đạt (BR-11) |
| U2-08 | Bảo mật | Luật Firestore + kiểm thử trên Firebase Local Emulator Suite (chủ tài khoản, tài khoản khác, chưa đăng nhập) | TV2 | TV1 | 3 | U2-07 | `firebase/firestore.rules`, `firebase/test/**` | TC05 đạt 100 % ca; CI chạy test luật |
| U2-10 | Xuất sổ | Xuất/nhập .nepnha: “Sao lưu của tôi” (bắt buộc mật khẩu) và “Gửi họ hàng” (lọc theo C-12); nhập trùng hỏi gộp (C-11) | TV2 | TV1 | 6 | C-11, C-12 | `app/lib/services/nepnha_archive_service.dart`, `app/lib/features/export/**` | TC22 đạt; xuất rồi nhập không mất dữ liệu (Bảng 5.6 mục 3.3) |
| U2-11 | Xuất sổ | Xuất “Sổ gia phả – nếp nhà” PDF (bìa, cây theo đời, hồ sơ, lịch giỗ năm tới, nếp nhà, lời kể, nguồn ngày mất), phông tiếng Việt, chia sẻ | TV2 | TV1 | 7 | C-12, C-04 | `app/lib/services/pdf_export_service.dart`, `app/assets/fonts/**` | TC20 đạt; gửi được qua Zalo |
| — | Chung | Review mã của người kia (2,5 h) + buổi tích hợp (1,5 h) | Cả hai | — | 4+4 | — | — | Mục 10 |

**Tổng S4a:** TV1 27 h · TV2 28 h


#### S4b — 21/12–23/12 (đóng băng mã 23/12)

| Mã | Mô-đun | Nhiệm vụ | Làm | Review | Giờ | Phụ thuộc | File / thư mục | Tiêu chí nghiệm thu |
|---|---|---|---|---|---:|---|---|---|
| Q-01 | Khảo sát | Tổng hợp khảo sát, phỏng vấn; kết luận H1–H7 | TV1 | TV2 | 3 | Q-00 | `docs/research/hypotheses.md` | Mỗi giả thuyết có số liệu và kết luận đạt/không đạt |
| D-01 | Tài liệu | Tài liệu mô-đun lõi (lịch, giỗ, xưng hô, hỏi đáp, văn khấn) | TV1 | TV2 | 2 | — | `docs/modules/core-*.md` | Mỗi mô-đun: mục đích, API, quy tắc, cách chạy test |
| U2-09 | Tài khoản | Xóa tài khoản: hỏi lại mật khẩu, xóa users/{uid} rồi xóa tài khoản | TV2 | TV1 | 2 | U2-07 | `app/lib/features/account/delete_account_*.dart` | TC06 đạt (FR-04, yêu cầu Google Play) |
| R-04b | Kiểm thử | Kiểm thử chéo: chạy TC08–TC15, TC17–TC19 (phần do TV1 làm) | TV2 | — | 3 | U1-* | `docs/testing/test-report.md` | Như R-04a |
| D-02 | Tài liệu | Tài liệu mô-đun ứng dụng + README cài đặt, chạy, cấu hình Firebase | TV2 | TV1 | 2 | — | `README.md`, `docs/modules/app-*.md` | Người mới clone về chạy được theo README |
| — | Chung | Review mã của người kia (2,5 h) + buổi tích hợp (1,5 h) | Cả hai | — | 2+2 | — | — | Mục 10 |

**Tổng S4b:** TV1 7 h · TV2 9 h


#### S5 — 24/12–27/12 (tài liệu, không thêm tính năng)

| Mã | Mô-đun | Nhiệm vụ | Làm | Review | Giờ | Phụ thuộc | File / thư mục | Tiêu chí nghiệm thu |
|---|---|---|---|---|---:|---|---|---|
| D-03 | Tài liệu | Cập nhật báo cáo: kết quả kiểm thử (Chương 5), tiến độ thực tế (Chương 6), hạn chế | TV1 | TV2 | 8 | R-04a, R-04b | `docs/report/**` | 22 ca có trạng thái thực; Bảng 5.6 có cột kết quả |
| D-04 | Tài liệu | Slide phần lõi, nội dung, khảo sát | TV1 | TV2 | 4 | D-03 | `docs/slides/**` | Slide xong, đã tập 1 lượt |
| D-05 | Tài liệu | Tổng hợp thử nghiệm kín (số người, phản hồi, lỗi) | TV2 | TV1 | 3 | R-01 | `docs/release/closed-test-report.md` | ≥12 người × 14 ngày có ảnh chụp Play Console |
| D-06 | Tài liệu | Chuẩn bị vấn đáp phần của mình | TV1 | — | 3 | — | — | Tự giải thích được mọi file mình sở hữu |
| D-07 | Tài liệu | Ảnh chụp ứng dụng thật thay ảnh thiết kế; video demo | TV2 | TV1 | 4 | M4 | `docs/report/media/**` | Ảnh Hình 4.9–4.11 là ảnh ứng dụng chạy thật |
| D-08 | Tài liệu | Slide phần ứng dụng, Firebase, phát hành | TV2 | TV1 | 4 | D-07 | `docs/slides/**` | Như D-04 |
| D-09 | Phát hành | Theo dõi thử nghiệm kín, nhắc người tham gia, sửa lỗi nóng (chỉ lỗi chặn) | TV2 | TV1 | 3 | R-01 | — | Không ai rời đợt thử vì lỗi chặn |
| D-10 | Tài liệu | Chuẩn bị vấn đáp phần của mình | TV2 | — | 3 | — | — | Như D-06 |

**Tổng S5:** TV1 15 h · TV2 17 h

---

## 7. Thứ tự và phụ thuộc giữa các nhiệm vụ

### 7.1. Sơ đồ phụ thuộc

```mermaid
flowchart LR
  subgraph S2["S2 (xác minh)"]
    F01[F-01 Khung app] ; F02[F-02 Hợp đồng lõi]
    C01[C-01 Lịch âm] --> C02[C-02 Thời kỳ/vùng] --> C03[C-03 Test lịch]
    F02 --> C05[C-05 Xưng hô] ; F02 --> C10[C-10 FamilyGraph]
    F02 --> F03[F-03 CSDL drift] ; F01 --> F04[F-04 Tài khoản]
    F03 --> U201[U2-01 Gia phả] ; C10 --> U201
    C02 --> U202[U2-02 Nhập ngày mất]
  end
  C02 --> C04[C-04 Lịch giỗ]:::crit
  C04 --> U203[U2-03 Hôm nay/Lịch]:::crit
  C04 --> U204[U2-04 Nhắc]:::crit
  C04 --> U205[U2-05 Nếp nhà]
  F02 --> C07[C-07 content.db] --> K01[K-01 Thẻ 11→30]
  K03[K-03 Bộ 60 câu] --> C06[C-06 Hỏi đáp]
  C07 --> C06 --> U102[U1-02 Phong tục]
  C05 --> U101[U1-01 Xưng hô]
  C08[C-08 Câu hỏi gợi ý] --> U206[U2-06 Ghi âm]
  U203 & U204 & U206 & U101 & U102 --> R01[R-01 Thử nghiệm kín ≤11/12]:::crit
  U204 --> R02[R-02 Máy thật 3 hãng]
  C05 --> C09[C-09 Văn khấn] --> U103[U1-03 Văn khấn]
  K02[K-02 Mẫu bậc B] --> U103
  F04 --> U207[U2-07 Sao lưu] --> U208[U2-08 Luật Firestore] ; U207 --> U209[U2-09 Xóa TK]
  C12[C-12 ExportPolicy] --> U210[U2-10 .nepnha] ; C11[C-11 Gộp trùng] --> U210
  C12 --> U211[U2-11 PDF]
  R01 --> R03[R-03 Chấp nhận, SUS]
  U210 & U211 & U209 & U103 --> M4((M4 Đóng băng 23/12))
  classDef crit fill:#fdd,stroke:#c00
```

### 7.2. Đường găng và các điểm bàn giao giữa hai người

**Đường găng:** C-02 → **C-04 (TV1, xong 2/12)** → U2-03, U2-04 (TV2) → R-01 (lên kênh kín trước 11/12) → 14 ngày thử nghiệm kín → 27/12.

| Bàn giao | Từ → đến | Hạn | Nếu trễ |
|---|---|---|---|
| `GioScheduler` API (C-04) | TV1 → TV2 | **02/12** | TV2 làm U2-03 với lịch giả, U2-04 dời sang 4/12 |
| Bộ 60 câu hỏi thử (K-03) | TV2 → TV1 | 05/12 | C-06 chạy với 20 câu đầu, hiệu chỉnh lại ở S3b |
| `content.db` có ≥20 thẻ (C-07, K-01a, K-01b) | TV1 + TV2 | **06/12** | Quy tắc 6.4.3: báo giảng viên, đề xuất mỗi chủ đề ≥3 thẻ |
| U1-01, U1-02 gộp vào `main` | TV1 → TV2 | 10/12 | R-01 phát hành không có màn hình đó, cập nhật vào bản tuần sau |
| `ExportPolicy` (C-12) | TV1 → TV2 | 12/12 | U2-10, U2-11 dùng bộ lọc tạm, TV1 thay sau |
| `MergeDetector` (C-11) | TV1 → TV2 | 14/12 | U2-10 làm phần xuất trước |
| 3 mẫu văn khấn bậc B (K-02) | TV1 | 17/12 | Báo giảng viên theo quy tắc 6.4.4 |

### 7.3. Thứ tự trong từng sprint (việc nào làm trước)
- **S3a:** TV1: A-01 → **C-04** → C-07 → C-08 → K-01a. TV2: A-02 → U2-03 (dùng bản giả cho tới 2/12) → U2-04 → K-03 → K-01b.
- **S3b:** TV1: C-06 → U1-02 → U1-01 → **C-12** → K-01c. TV2: U2-05 → U2-06 → R-02 → **R-01 (≤11/12)** → K-01d.
- **S4a:** TV1: **C-11 (14/12)** → C-09 → K-02 → U1-03 → R-03 → R-04a. TV2: U2-07 → U2-08 → U2-10 → U2-11.
- **S4b:** sửa lỗi theo issue (dùng dự phòng) → U2-09, R-04b, Q-01, D-01, D-02 → **đóng băng 23/12 lúc 22:00**.

---

## 8. Roadmap, sprint và milestone

### 8.1. Roadmap

```mermaid
gantt
  title Nếp Nhà — roadmap 30/11–28/12/2026
  dateFormat YYYY-MM-DD
  axisFormat %d/%m
  section Mốc
  M0 Rà soát, chốt kịch bản      :milestone, m0, 2026-11-30, 0d
  M1 Lõi giỗ + 20 thẻ            :milestone, m1, 2026-12-06, 0d
  M2 Bản thử nghiệm kín          :milestone, m2, 2026-12-11, 0d
  M3 RC1 đủ tính năng            :milestone, m3, 2026-12-20, 0d
  M4 Đóng băng mã                :milestone, m4, 2026-12-23, 0d
  M5 Hết thử nghiệm kín, tài liệu xong :milestone, m5, 2026-12-27, 0d
  M6 Bảo vệ                      :milestone, m6, 2026-12-28, 0d
  section TV1 – lõi, nội dung
  C-04 Lịch giỗ                  :crit, 2026-11-30, 3d
  C-07 content.db, C-08          :2026-12-02, 3d
  Thẻ 6 + duyệt                  :2026-12-03, 4d
  C-06 Hỏi đáp, U1-02 Phong tục  :2026-12-07, 4d
  U1-01 Xưng hô, C-12            :2026-12-10, 2d
  Thẻ 5 + duyệt                  :2026-12-11, 3d
  C-11, C-09, K-02 Văn khấn      :2026-12-14, 4d
  U1-03, R-03, R-04a             :2026-12-17, 4d
  Q-01, D-01, sửa lỗi            :2026-12-21, 3d
  D-03, D-04, D-06 Báo cáo, slide:2026-12-24, 4d
  section TV2 – ứng dụng, Firebase
  U2-03 Hôm nay, Lịch            :2026-11-30, 3d
  U2-04 Nhắc                     :crit, 2026-12-03, 2d
  K-03, thẻ 4 + duyệt            :2026-12-04, 3d
  U2-05, U2-06 Ghi âm            :2026-12-07, 3d
  R-02 Máy thật, R-01 Phát hành  :crit, 2026-12-09, 3d
  Thẻ 5 + duyệt                  :2026-12-11, 3d
  U2-07, U2-08 Sao lưu, luật     :2026-12-14, 3d
  U2-10, U2-11 .nepnha, PDF      :2026-12-16, 4d
  U2-09, R-04b, D-02, sửa lỗi    :2026-12-21, 3d
  D-05, D-07, D-08, D-09, D-10   :2026-12-24, 4d
  section Ngoài nhóm
  Thử nghiệm kín (≥12 người × 14 ngày) :crit, 2026-12-14, 14d
```

### 8.2. Mục tiêu sprint

| Sprint | Mục tiêu sprint | Điều kiện xong (đối chiếu Bảng 5.6) | Demo Chủ nhật |
|---|---|---|---|
| **S3a** 30/11–06/12 | Lịch giỗ và nhắc chạy trên máy; pipeline nội dung; đạt 20 thẻ | TC15, TC17 (đơn vị); nhắc đến đúng hạn trên máy dev; `content.db` dựng từ CI; 20 thẻ đạt BR-08 | 06/12: thêm người → có ngày giỗ trên Hôm nay/Lịch → nhận thông báo |
| **S3b** 07/12–13/12 | Đủ FR-05…FR-16; bản thử nghiệm kín lên Play | TC07–TC17, TC21 đạt; 30 thẻ; bản ở kênh kín trước 11/12; ≥12 người opt-in | 13/12: chạy bản cài từ Play trên 3 máy |
| **S4a** 14/12–20/12 | Đủ FR-03, FR-04, FR-17, FR-18; kiểm thử chấp nhận | TC03–TC05, TC18–TC20, TC22; SUS ≥ 68; 3 mẫu văn khấn bậc B | 20/12: sao lưu máy A, khôi phục máy B; xuất PDF gửi Zalo |
| **S4b** 21/12–23/12 | Ổn định hóa, kiểm thử chéo đủ 22 ca | 22/22 ca có kết quả; Bảng 5.6 đạt trừ tiêu chí thử nghiệm kín; không còn lỗi mức chặn | 23/12: đóng băng, gắn tag `v1.0.0-rc` |
| **S5** 24/12–27/12 | Báo cáo, slide, vấn đáp | Bảng 5.6 đủ cột kết quả; thử nghiệm kín đủ 14 ngày | 27/12: tập bảo vệ trọn vẹn |

### 8.3. Milestone và tiêu chí đạt

| Mốc | Ngày | Tiêu chí đạt | Người xác nhận |
|---|---|---|---|
| M0 | 30/11 | Bảng trạng thái ở mục 2.3 đã điền trạng thái thật; đã chọn kịch bản A hoặc B | Cả hai |
| M1 | 06/12 | C-04 xong; nhắc hoạt động; ≥20 thẻ đạt; nếu chưa đạt thì đã báo giảng viên (6.4.3) | TV1 |
| M2 | 11/12 (hạn cứng 13/12) | Bản ở kênh kín đã qua xét duyệt; ≥12 người opt-in | TV2 |
| M3 | 20/12 | Mọi FR có màn hình chạy được; RC1 ở kênh kín | TV2 |
| M4 | 23/12 | 22 ca có kết quả; Bảng 5.6 đạt (trừ thử nghiệm kín); tag `v1.0.0-rc` | TV1 (chủ sản phẩm) |
| M5 | 27/12 | ≥12 người × 14 ngày; báo cáo, slide xong | Cả hai |
| M6 | 28/12 | Bảo vệ | — |

---

## 9. Phân công theo vai trò: lập trình, kiểm thử, review, tích hợp, tài liệu

| Mô-đun | Lập trình | Kiểm thử đơn vị | Kiểm thử chức năng (chéo) | Review mã | Tích hợp | Tài liệu |
|---|---|---|---|---|---|---|
| Lõi lịch, lịch giỗ | TV1 | TV1 | TV2 (TC08, TC09, TC15, TC17) | TV2 | TV1 xuất API, TV2 gắn vào app | TV1 `core-calendar.md` |
| Xưng hô | TV1 | TV1 | TV2 (TC11) | TV2 | TV1 | TV1 |
| Phong tục, hỏi đáp, content.db | TV1 | TV1 | TV2 (TC12–TC14) | TV2 | TV1 dựng `content.db` | TV1 |
| Văn khấn | TV1 | TV1 | TV2 (TC18, TC19) | TV2 | TV1 | TV1 |
| Lời kể | TV1 (lõi) + TV2 (màn hình) | TV1 | TV1 (TC10) | chéo | TV2 | TV2 |
| Gia phả, hồ sơ, nhập ngày | TV2 (+ C-10 của TV1) | TV2 | TV1 (TC07) | TV1 | TV2 | TV2 |
| Hôm nay, Lịch, Nhắc, Nếp nhà | TV2 | TV2 | TV1 (TC16 trên máy) | TV1 | TV2 | TV2 |
| Tài khoản, sao lưu, luật, xóa | TV2 | TV2 | TV1 (TC01–TC06) | TV1 | TV2 | TV2 |
| Xuất PDF, .nepnha | TV2 (+ C-11, C-12 của TV1) | TV2 | TV1 (TC20, TC22) | TV1 | TV2 | TV2 |
| Phát hành Google Play | TV2 | — | TV1 (cài từ Play) | TV1 | TV2 | TV2 |
| Nội dung thẻ | TV1 11 + TV2 9 (đợt S3) | Cổng BR-08 | — | Duyệt chéo | TV1 | — |
| Báo cáo, slide | TV1 (chính), TV2 | — | — | chéo | TV1 | cả hai |

**Kiểm thử chéo:** người không viết phần nào thì chạy ca kiểm thử chức năng của phần đó, để không ai tự chấm việc của mình.

---

## 10. Quy trình review, tích hợp và Definition of Done

**Review mã** (2,5 h/người/sprint): phản hồi PR trong **24 giờ**, theo quy trình 6.2. Review xem 5 điểm: (1) đúng tiêu chí nghiệm thu của việc; (2) có test, CI xanh; (3) không sửa file ngoài thư mục sở hữu; (4) lõi không import Flutter/Firebase; (5) không có nội dung bói toán, xem ngày (BR-10).

**Tích hợp** (1,5 h/người/sprint):
- **Thứ Tư:** 30 phút đồng bộ. Kiểm tra các bàn giao ở mục 7.2, cập nhật bảng việc.
- **Chủ nhật:** cài bản dựng từ `main` lên máy thật, trình diễn mục tiêu sprint, ghi biên bản, đối chiếu Bảng 5.6.
- TV2 chịu trách nhiệm bản dựng ứng dụng; TV1 chịu trách nhiệm `content.db`.

**Definition of Done cho mỗi việc:**
1. Đạt tiêu chí nghiệm thu ghi trong bảng ở mục 6.
2. Mã lõi có kiểm thử đơn vị; màn hình có ít nhất 1 widget test cho luồng chính.
3. Đã được người kia review và gộp vào `main`, CI xanh.
4. Chạy được trên máy thật (với việc có giao diện).
5. Đã chuyển thẻ việc sang Done, ghi link PR và link bằng chứng kiểm thử.

**Quy tắc khi trễ:** trễ quá 2 ngày thì báo để chia lại việc (theo 6.2). Mỗi tối người làm tự ghi số giờ còn lại của việc mình vào bảng việc.

---

## 11. Hai kịch bản sau khi rà soát ngày 30/11

| | Kịch bản A — S2 đạt | Kịch bản B — S2 chưa xong |
|---|---|---|
| Điều kiện | Các việc S2 đạt tiêu chí, hoặc mỗi người còn tồn ≤ 10 h | Mỗi người còn tồn > 10 h |
| Khối lượng S2 tối đa nếu chưa làm gì | — | TV1 55 h, TV2 49,5 h |
| Xử lý | Theo đúng mục 6 | 1) Đưa việc S2 tồn lên đầu S3a (lõi lịch, CSDL và tài khoản trước tiên). 2) Dùng khoảng còn trống (khoảng 8–10 h/người). 3) Phần vượt quá thì tiêu dự phòng, **tối đa một nửa** (12,6 h/người). 4) Nếu vẫn vượt: **báo giảng viên trong tuần 30/11–06/12** theo quy tắc 6.4.4, kèm mức thay thế đề xuất |
| Mức thay thế có thể đề xuất | — | Mỗi chủ đề ≥3 thẻ (18 thẻ, theo 6.4.3); văn khấn chỉ đời cha mẹ, ông bà; .nepnha chỉ chế độ “Sao lưu của tôi”; PDF chỉ dạng danh sách theo đời. **Không** hạ chuẩn nguồn, **không** tự bỏ mục đăng ký |

Phần làm thêm ở mục 6.4.2 (sơ đồ cây đồ họa, chọn phần khi xuất sổ, tra xưng hô không cần cây, danh xưng bên ngoại, lịch cúng sau khi mất, Hỏi kịp) **không có trong lịch**. Chỉ bắt đầu khi M4 đã đạt và còn dự phòng chưa dùng; khi đó Hỏi kịp làm đầu tiên vì là điểm khác biệt.

---

## 12. Rủi ro của kế hoạch triển khai

| Mã | Rủi ro | Khả năng | Tác động | Biện pháp | Theo dõi |
|---|---|---|---|---|---|
| P1 | Google xét duyệt bản kín lâu hoặc từ chối (khai báo dữ liệu, trang xóa tài khoản) | TB | Cao | Lên kênh kín trước 11/12; F-05 làm sẵn trang web; khai báo An toàn dữ liệu đúng Bảng 6.4 | TV2 |
| P2 | C-04 trễ làm nghẽn U2-03, U2-04 | TB | Cao | C-04 làm đầu tiên; TV2 dùng bản giả theo interface | TV1 |
| P3 | Không đủ 30 thẻ hoặc 3 mẫu văn khấn bậc B (R3) | Cao | Cao | Chia soạn cho cả hai; mốc 06/12 và 17/12; mượn sách thư viện ngay tuần đầu | TV1 |
| P4 | Xung đột mã ở file nóng | Thấp | TB | Mục 4.3; gộp hằng ngày | TV2 |
| P5 | Ước lượng thiếu cho phần nhắc nền và tiết kiệm pin trên máy hãng (R4) | TB | Cao | R-02 làm ngay khi U2-04 xong, trước khi phát hành | TV2 |
| P6 | Một người ốm hoặc bận thi | TB | Cao | Mỗi người hiểu phần của người kia nhờ review; dự phòng 20 %; quy tắc trễ 2 ngày | TV1 |
| P7 | Thiếu người thử nghiệm kín (R6) | TB | Cao | Mời 20 người từ 08/12, nhắc giữa đợt (D-09) | TV2 |

---

## 13. Việc cần làm ngay (Thứ Hai 30/11)

1. **A-01, A-02:** clone repo, điền cột “Trạng thái” ở mục 2.3 kèm link PR hoặc test, rồi chọn kịch bản A hoặc B.
2. TV2 bật bảo vệ nhánh `main`, thêm `CODEOWNERS`, `.gitignore` cho `*.g.dart` (nếu F-01 chưa làm).
3. Tạo thẻ việc trên GitHub Projects theo đúng mã ở mục 6 (mỗi việc một thẻ, có người làm, hạn, tiêu chí).
4. TV2 kiểm tra trạng thái xác minh tài khoản Google Play Console. Nếu chưa xong, đây là rủi ro P1 cấp bách nhất.
5. TV1 bắt đầu C-04 ngay trong ngày; TV2 bắt đầu U2-03 với bản giả của `GioScheduler`.

---

## Cập nhật 28/11 — đã chuyển sang BMAD (track Enterprise)

Kế hoạch này được chi tiết hóa thành bộ BMAD trong `bmad-output/`. Khi có khác biệt, **bộ BMAD là bản mới hơn**.

| Tài liệu | Nội dung |
|---|---|
| `bmad-output/project-context.md` | Mục tiêu, người dùng, ràng buộc, ngoài phạm vi, vai trò, thuật ngữ |
| `bmad-output/prd.md` | FR-001…FR-024 (FR-019…FR-024 là COULD), NFR-001…NFR-015 (thêm 5 NFR Enterprise), traceability |
| `bmad-output/architecture.md` | 18 ADR (LOCKED), ranh giới module = ranh giới sở hữu, Security (STRIDE), DevOps |
| `bmad-output/epics.md` | 10 epic, 51 story |
| `bmad-output/stories/*.story.md` | 51 story context object `ready-for-dev`: AC, Tasks ↔ AC, Dev Notes có nguồn, Testing, Owned Scope |
| `bmad-output/sprint-status.yaml` | Hệ thống ghi nhận trạng thái: 9 wave theo phụ thuộc, owner, giờ, sprint |
| `bmad-output/parallelization-plan.md` | Lịch theo ngày cho 2 làn (TV1, TV2), kịch bản A/B, quy trình merge |
| `bmad-output/decision-log.md` | Mọi quyết định và lý do |

**Thay đổi so với bản trên:**
- **Chia thẻ theo chủ đề:** TV1 soạn Thờ cúng tổ tiên, Văn khấn, Cách xưng hô, Bàn thờ; TV2 soạn Lễ vật, Lễ tết; người kia duyệt chéo (thay cho chia TV1 11 / TV2 9).
- **Bỏ file dùng chung** `providers.dart` và `vi.arb`: provider và chuỗi giao diện đặt theo từng tính năng (ADR-005, ADR-007 v1.1).
- **Lịch thực tế (kịch bản A):** TV1 xong 19/12, TV2 xong 21/12; bản thử nghiệm kín 10–11/12; 20 thẻ xong 05/12.
- **Kịch bản B:** nếu S2 chưa làm gì thì xong 2–4/1/2027, nên phải báo giảng viên trong tuần 30/11–06/12.
- **Vẫn chỉ theo dõi ở file này:** A-01, A-02 (rà repo) và D-03…D-10 (báo cáo, slide, vấn đáp, theo dõi thử nghiệm kín).

**Bảng đối chiếu mã việc → story BMAD**

| Mã việc (file này) | Story BMAD |
|---|---|
| F-01 | 1.1 |
| F-02 | 1.2 |
| F-03 | 1.3 |
| F-04 | 1.4 |
| F-05 | 1.5 |
| C-01 | 2.1 + 2.2 |
| C-02 | 2.3 |
| C-03 | 2.4 |
| C-10 | 2.5 |
| U2-01 | 2.6 + 2.7 |
| U2-02 | 2.8 |
| C-04 | 3.1 |
| U2-03 | 3.2 |
| U2-04 | 3.3 |
| U2-05 | 3.4 |
| C-05 | 4.1 + 4.2 |
| U1-01 | 4.3 |
| C-08 | 5.1 |
| U2-06 | 5.2 |
| C-07 | 6.1 |
| K-03 | 6.2 |
| C-06 | 6.3 |
| U1-02 | 6.4 |
| K-00 | 6.5 + 6.6 |
| K-01a…d | 6.7 – 6.10 (chia lại theo chủ đề) |
| K-02 | 7.1 |
| C-09 | 7.2 |
| U1-03 | 7.3 |
| C-12 | 8.1 |
| C-11 | 8.2 |
| U2-10 | 8.3 |
| U2-11 | 8.4 |
| U2-07 | 9.1 |
| U2-08 | 9.2 |
| U2-09 | 9.3 |
| R-01 | 10.1 |
| R-02 | 10.2 |
| R-03 | 10.3 |
| R-04a | 10.4 |
| R-04b | 10.5 |
| Q-00 | 10.6 |
| Q-01 | 10.7 |
| D-01 | 10.8 |
| D-02 | 10.9 |
