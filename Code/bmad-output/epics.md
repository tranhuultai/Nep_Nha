# Epics — Nếp Nhà

> The epic MAP. Chi tiết của từng story nằm trong `stories/{epic}.{story}.{slug}.story.md`.
> Track: Enterprise · Sources: prd.md v1.0, architecture.md v1.0 · Ngôn ngữ: tiếng Việt
> Cột **Sprint** theo `docs/planning/PROJECT_PLAN.md`. Story có Sprint **S2** đã được lên kế hoạch cho 16/11–29/11, **cần xác minh trong repo**: nếu đã đạt AC thì đóng (done); nếu chưa thì đưa lên đầu S3a.

> Stream Security và DevOps (Enterprise): 1.1 (CI), 1.5 (trang chính sách), 9.2 (luật Firestore), 9.3 (xóa tài khoản), 10.1 (phát hành), 8.3 (mã hóa .nepnha).

---

## Epic 1: Nền tảng ứng dụng và tài khoản

**Goal:** Khung monorepo, hợp đồng lõi, CSDL, tài khoản email, tài khoản Play và trang chính sách — nền cho mọi epic khác.

**In scope (cited):**
- FR-001 [Source: prd.md#fr-001]
- FR-002 [Source: prd.md#fr-002]
- NFR-008 [Source: prd.md#nfr-008]
- NFR-009 [Source: prd.md#nfr-009]
- NFR-010 [Source: prd.md#nfr-010]
- NFR-014 [Source: prd.md#nfr-014]

**Architecture touchpoints:** ADR-002, ADR-003, ADR-004, ADR-005, ADR-007, ADR-008, ADR-015, ADR-016, ADR-018 [Source: architecture.md]

**Out of scope:** Sao lưu (Epic 9).

**Stories (ordered):**

| ID | Slug | Intent | Owner | Giờ | Sprint | Status |
|---|---|---|---|---:|---|---|
| 1.1 | monorepo-ci-app-shell | Khung monorepo, CI và app shell | TV2 | 6 | S2 | backlog |
| 1.2 | core-contracts | Hợp đồng lõi: model, ports, Result | TV1 | 5 | S2 | backlog |
| 1.3 | family-db-repositories | CSDL family.db và các repository | TV2 | 8 | S2 | backlog |
| 1.4 | auth-email | Đăng ký, đăng nhập, quên mật khẩu | TV2 | 8 | S2 | backlog |
| 1.5 | play-console-policy-site | Tài khoản Play Console, trang chính sách và xóa tài khoản | TV2 | 3 | S2 | backlog |

**Cross-epic dependencies:**
- Blocked by: —
- Blocks: Mọi epic

---

## Epic 2: Gia phả và ngày mất theo lịch đúng thời kỳ

**Goal:** Dựng gia phả nhiều đời và nhập ngày mất được đổi theo lịch của đúng thời kỳ và vùng.

**In scope (cited):**
- FR-005 [Source: prd.md#fr-005]
- FR-006 [Source: prd.md#fr-006]
- FR-007 [Source: prd.md#fr-007]
- NFR-001 [Source: prd.md#nfr-001]
- NFR-007 [Source: prd.md#nfr-007]

**Architecture touchpoints:** LunarCalendarService, EraRules, FamilyGraph, features/family_tree, person, death_date; ADR-009 [Source: architecture.md]

**Out of scope:** Sơ đồ cây đồ họa (FR-024, COULD).

**Stories (ordered):**

| ID | Slug | Intent | Owner | Giờ | Sprint | Status |
|---|---|---|---|---:|---|---|
| 2.1 | lunar-converter | Bộ đổi dương ↔ âm có tham số múi giờ | TV1 | 6 | S2 | backlog |
| 2.2 | can-chi-solar-terms | Can chi và tiết khí | TV1 | 4 | S2 | backlog |
| 2.3 | era-rules-death-conversion | Chọn lịch theo thời kỳ, vùng cho ngày mất | TV1 | 5 | S2 | backlog |
| 2.4 | calendar-sweep-answer-key | Bộ kiểm thử quét 1900–2100 và bộ ca có đáp án | TV1 | 5 | S2 | backlog |
| 2.5 | family-graph | FamilyGraph: đời, nhánh, thêm nhanh theo quan hệ | TV1 | 2 | S2 | backlog |
| 2.6 | family-tree-screen | Màn hình Gia phả theo đời, theo nhánh | TV2 | 6 | S2 | backlog |
| 2.7 | person-profile-quick-add | Hồ sơ người và thêm nhanh theo quan hệ | TV2 | 6 | S2 | backlog |
| 2.8 | death-date-entry | Màn hình nhập ngày mất | TV2 | 6 | S2 | backlog |

**Cross-epic dependencies:**
- Blocked by: Epic 1
- Blocks: Epic 3, 4, 7, 8

---

## Epic 3: Lịch giỗ, lễ tết, nhắc và nếp nhà

**Goal:** Tự sinh lịch giỗ 20 năm, lễ tết, nhắc trước 7/3/1/0 ngày và áp nếp nhà.

**In scope (cited):**
- FR-014 [Source: prd.md#fr-014]
- FR-015 [Source: prd.md#fr-015]
- FR-016 [Source: prd.md#fr-016]
- NFR-004 [Source: prd.md#nfr-004]

**Architecture touchpoints:** GioScheduler, ReminderPlanner, NotificationService, IcsService; ADR-009, ADR-011 [Source: architecture.md]

**Out of scope:** Lịch cúng sau khi mất (FR-020).

**Stories (ordered):**

| ID | Slug | Intent | Owner | Giờ | Sprint | Status |
|---|---|---|---|---:|---|---|
| 3.1 | gio-scheduler | GioScheduler, lễ tết và ReminderPlanner | TV1 | 6 | S3a | backlog |
| 3.2 | today-calendar-screens | Màn hình Hôm nay và Lịch tháng | TV2 | 7 | S3a | backlog |
| 3.3 | reminders-ics-invite | Nhắc, thêm vào lịch, lời mời giỗ | TV2 | 7 | S3a | backlog |
| 3.4 | family-rules-screen | Màn hình Nếp nhà (quy tắc giỗ) | TV2 | 3 | S3b | backlog |

**Cross-epic dependencies:**
- Blocked by: Epic 2 (2.1–2.3)
- Blocks: Epic 7, 8, 10

---

## Epic 4: Xưng hô theo vai vế và vùng miền

**Goal:** Tính cách xưng hô hai chiều kèm giải thích, theo miền Bắc hoặc Nam.

**In scope (cited):**
- FR-009 [Source: prd.md#fr-009]
- NFR-002 [Source: prd.md#nfr-002]

**Architecture touchpoints:** KinshipService, features/kinship [Source: architecture.md]

**Out of scope:** Tra xưng hô không cần cây (FR-022).

**Stories (ordered):**

| ID | Slug | Intent | Owner | Giờ | Sprint | Status |
|---|---|---|---|---:|---|---|
| 4.1 | kinship-path-finder | Tìm đường quan hệ giữa hai người | TV1 | 6 | S2 | backlog |
| 4.2 | kinship-address-rules | Luật xưng hô Bắc/Nam và giải thích | TV1 | 6 | S2 | backlog |
| 4.3 | kinship-screen | Màn hình Xưng hô | TV1 | 4 | S3b | backlog |

**Cross-epic dependencies:**
- Blocked by: Epic 1 (1.2)
- Blocks: Epic 7

---

## Epic 5: Lời kể và lời dặn của ông bà

**Goal:** Ghi âm lời kể theo câu hỏi gợi ý, gắn đúng người, có lời đồng ý.

**In scope (cited):**
- FR-008 [Source: prd.md#fr-008]
- NFR-011 [Source: prd.md#nfr-011]

**Architecture touchpoints:** PromptService, features/recording [Source: architecture.md]

**Out of scope:** Hỏi kịp (FR-019).

**Stories (ordered):**

| ID | Slug | Intent | Owner | Giờ | Sprint | Status |
|---|---|---|---|---:|---|---|
| 5.1 | prompt-service | Câu hỏi gợi ý và thứ tự theo mục còn thiếu | TV1 | 3 | S3a | backlog |
| 5.2 | recording-screen | Ghi âm lời kể có lời đồng ý | TV2 | 6 | S3b | backlog |

**Cross-epic dependencies:**
- Blocked by: Epic 1, Epic 2 (2.5)
- Blocks: Epic 8

---

## Epic 6: Tra cứu, hỏi đáp phong tục có nguồn

**Goal:** Tra cứu và hỏi đáp chỉ bằng thẻ có nguồn bậc A/B, từ chối bói toán, đủ 30 thẻ.

**In scope (cited):**
- FR-010 [Source: prd.md#fr-010]
- FR-011 [Source: prd.md#fr-011]
- FR-012 [Source: prd.md#fr-012]
- FR-013 [Source: prd.md#fr-013]
- NFR-002 [Source: prd.md#nfr-002]
- NFR-007 [Source: prd.md#nfr-007]
- NFR-013 [Source: prd.md#nfr-013]

**Architecture touchpoints:** Content pipeline, QaService, ContentRepository, features/customs; ADR-010, ADR-017 [Source: architecture.md]

**Out of scope:** —

**Stories (ordered):**

| ID | Slug | Intent | Owner | Giờ | Sprint | Status |
|---|---|---|---|---:|---|---|
| 6.1 | content-pipeline | Pipeline nội dung và cổng phát hành | TV1 | 6 | S3a | backlog |
| 6.2 | qa-test-question-set | Bộ ≥ 60 câu hỏi thử có đáp án | TV2 | 3 | S3a | backlog |
| 6.3 | qa-service | QaService: chuẩn hóa, từ chối, khớp, gợi ý | TV1 | 6 | S3b | backlog |
| 6.4 | customs-screen | Màn hình Phong tục và ContentRepository | TV1 | 7 | S3b | backlog |
| 6.5 | cards-tho-cung-to-tien | 5 thẻ chủ đề Thờ cúng tổ tiên | TV1 | 5 | S2 | backlog |
| 6.6 | cards-van-khan | 5 thẻ chủ đề Văn khấn | TV1 | 5 | S2 | backlog |
| 6.7 | cards-xung-ho | 5 thẻ chủ đề Cách xưng hô | TV1 | 5 | S3a | backlog |
| 6.8 | cards-le-vat | 5 thẻ chủ đề Lễ vật | TV2 | 5 | S3a | backlog |
| 6.9 | cards-ban-tho | 5 thẻ chủ đề Bàn thờ | TV1 | 5 | S3b | backlog |
| 6.10 | cards-le-tet | 5 thẻ chủ đề Lễ tết | TV2 | 5 | S3b | backlog |

**Cross-epic dependencies:**
- Blocked by: Epic 1 (1.1, 1.2)
- Blocks: Epic 10

---

## Epic 7: Văn khấn tự điền danh xưng

**Goal:** Soạn văn khấn từ mẫu bậc B, tự điền ngày âm, can chi, danh xưng trong phạm vi đã kiểm.

**In scope (cited):**
- FR-017 [Source: prd.md#fr-017]
- NFR-013 [Source: prd.md#nfr-013]

**Architecture touchpoints:** RitualService, features/ritual; ADR-017 [Source: architecture.md]

**Out of scope:** Danh xưng bên ngoại (FR-021).

**Stories (ordered):**

| ID | Slug | Intent | Owner | Giờ | Sprint | Status |
|---|---|---|---|---:|---|---|
| 7.1 | ritual-templates-crosscheck | 3 mẫu văn khấn bậc B và đối chiếu xưng hô | TV1 | 6 | S4a | backlog |
| 7.2 | ritual-service | RitualService tự điền danh xưng | TV1 | 4 | S4a | backlog |
| 7.3 | ritual-screen | Màn hình Văn khấn | TV1 | 4 | S4a | backlog |

**Cross-epic dependencies:**
- Blocked by: Epic 2 (2.2), Epic 4, Epic 6 (6.1)
- Blocks: Epic 10

---

## Epic 8: Xuất sổ gia phả và tệp .nepnha

**Goal:** Xuất PDF và .nepnha hai chế độ, ẩn người còn sống khi gửi họ hàng.

**In scope (cited):**
- FR-003 (.nepnha) [Source: prd.md#fr-003]
- FR-018 [Source: prd.md#fr-018]
- NFR-006 [Source: prd.md#nfr-006]
- NFR-011 [Source: prd.md#nfr-011]

**Architecture touchpoints:** ExportPolicy, MergeDetector, NepnhaArchiveService, PdfExportService; ADR-013, ADR-014 [Source: architecture.md]

**Out of scope:** Chọn phần khi xuất sổ (FR-023).

**Stories (ordered):**

| ID | Slug | Intent | Owner | Giờ | Sprint | Status |
|---|---|---|---|---:|---|---|
| 8.1 | export-policy | ExportPolicy ẩn người còn sống | TV1 | 2 | S3b | backlog |
| 8.2 | merge-detector | Phát hiện người trùng khi nhập | TV1 | 2 | S4a | backlog |
| 8.3 | nepnha-archive | Xuất, nhập tệp .nepnha hai chế độ | TV2 | 6 | S4a | backlog |
| 8.4 | pdf-book-export | Xuất Sổ gia phả – nếp nhà PDF | TV2 | 7 | S4a | backlog |

**Cross-epic dependencies:**
- Blocked by: Epic 1, 2, 3
- Blocks: Epic 10

---

## Epic 9: Sao lưu, bảo mật và xóa tài khoản

**Goal:** Sao lưu/khôi phục lên Firestore, luật bảo mật được kiểm thử, xóa tài khoản.

**In scope (cited):**
- FR-003 (Firestore) [Source: prd.md#fr-003]
- FR-004 [Source: prd.md#fr-004]
- NFR-006 [Source: prd.md#nfr-006]
- NFR-015 [Source: prd.md#nfr-015]

**Architecture touchpoints:** BackupService, BackupRepository, firestore.rules; ADR-004, ADR-012 [Source: architecture.md]

**Out of scope:** Ảnh, ghi âm lên đám mây.

**Stories (ordered):**

| ID | Slug | Intent | Owner | Giờ | Sprint | Status |
|---|---|---|---|---:|---|---|
| 9.1 | firestore-backup-restore | Sao lưu, khôi phục Cloud Firestore | TV2 | 8 | S4a | backlog |
| 9.2 | firestore-rules-tests | Luật Firestore và kiểm thử trên Emulator | TV2 | 3 | S4a | backlog |
| 9.3 | delete-account | Xóa tài khoản trong ứng dụng | TV2 | 2 | S4b | backlog |

**Cross-epic dependencies:**
- Blocked by: Epic 1 (1.3, 1.4)
- Blocks: Epic 10

---

## Epic 10: Phát hành, kiểm thử chấp nhận và nghiệm thu

**Goal:** Thử nghiệm kín trên Play trước 11/12, kiểm thử máy thật, kiểm thử chéo, chấp nhận, giả thuyết, tài liệu.

**In scope (cited):**
- NFR-003 [Source: prd.md#nfr-003]
- NFR-004 [Source: prd.md#nfr-004]
- NFR-005 [Source: prd.md#nfr-005]
- NFR-012 [Source: prd.md#nfr-012]
- NFR-014 [Source: prd.md#nfr-014]

**Architecture touchpoints:** release.yml, Play Console, docs/testing; ADR-016 [Source: architecture.md]

**Out of scope:** Báo cáo, slide, vấn đáp (nằm ở PROJECT_PLAN S5, không phải story dev).

**Stories (ordered):**

| ID | Slug | Intent | Owner | Giờ | Sprint | Status |
|---|---|---|---|---:|---|---|
| 10.1 | release-closed-testing | Pipeline phát hành và kênh thử nghiệm kín | TV2 | 4 | S3b | backlog |
| 10.2 | device-matrix-tests | Thử trên máy thật 3 hãng và ngoại tuyến | TV2 | 4 | S3b | backlog |
| 10.3 | acceptance-sus | Kiểm thử chấp nhận và SUS | TV1 | 4 | S4a | backlog |
| 10.4 | cross-test-tv2-features | Kiểm thử chéo phần TV2 | TV1 | 3 | S4a | backlog |
| 10.5 | cross-test-tv1-features | Kiểm thử chéo phần TV1 | TV2 | 3 | S4b | backlog |
| 10.6 | survey-interviews | Khảo sát 100 phiếu, phỏng vấn 8 người | TV1 | 6 | S2 | backlog |
| 10.7 | hypotheses-summary | Tổng hợp giả thuyết H1–H7 | TV1 | 3 | S4b | backlog |
| 10.8 | docs-core-modules | Tài liệu mô-đun lõi | TV1 | 2 | S4b | backlog |
| 10.9 | docs-app-readme | README và tài liệu mô-đun ứng dụng | TV2 | 2 | S4b | backlog |

**Cross-epic dependencies:**
- Blocked by: Epic 2–7
- Blocks: —

---

## Delivery Tracking (count-based)

- Total stories: 51 (TV1 28, TV2 23)
- Đã lên kế hoạch ở S2 (cần xác minh): 18
- S3–S4: 33
- Done: 0 (chưa xác minh)
- Remaining: 51
- Completion rate: 0 %

## Notes

- Mọi story nằm trọn trong vùng sở hữu của một người (ADR-008), nên mỗi wave chạy song song 1 story của TV1 với 1 story của TV2.
- Đường găng: 2.1 → 2.3 → 3.1 → 3.2/3.3 → 10.1 (bản kín trước 11/12/2026).
- Rà repo (A-01, A-02 trong PROJECT_PLAN), báo cáo, slide và vấn đáp không phải story dev, nên vẫn theo dõi trong PROJECT_PLAN.
- Duyệt chéo thẻ: người kia ghi `reviewed_by` trong PR review của story thẻ (thời gian review nằm trong 2,5 h/sprint).
- Phần COULD (FR-019…FR-024) không có story; chỉ biên soạn khi M4 đạt.
