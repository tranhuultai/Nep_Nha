# Decision Log — Nếp Nhà

A threaded, append-only record of decisions made across BMAD planning workflows.
Every later skill (brief, PRD, architecture, stories) appends here so the reasoning
behind the plan stays visible and consistent.

**How to use:** add a new entry at the top of the log (newest first). Never rewrite
or delete past entries — supersede them with a new entry that references the old one.

## Entry format

```
### YYYY-MM-DD — <short title>
- **Decision:** <what was decided>
- **Rationale:** <why; alternatives considered>
- **Made by:** <skill/workflow, e.g. bmad-init, prd, architecture>
- **Supersedes:** <link to prior entry, if any>
```

---

### 2026-12-06 — Đóng 7.1, 7.3: phát hành 3 mẫu văn khấn, đối chiếu xong xưng hô Nam
- **Decision:**
  - **AC1:** 3 mẫu `gio-cha-me`, `tet-chinh-dan`, `soc-vong` có `reviewed_by: Trần Hữu Tài (tự duyệt)` sau khi người soạn đọc đủ 3 mẫu ngày 06/12; `content.db` có 3 mẫu, màn Văn khấn dùng được.
  - **AC2:** "mợ Út" (TC11), "dượng Út" có `south_crosscheck`, bỏ cờ `pending_crosscheck`; không còn cặp nào chờ. Nguồn mới: *Từ điển Từ ngữ Nam Bộ* (Huỳnh Công Tín biên soạn, NXB Khoa học Xã hội, 2007), tr. 279 mục "Cậu" ("cậu Hai là anh của má tôi, má tôi thứ Ba, rồi tới dì Tư, cậu Út"), tr. 466 mục "Dượng" ("chồng của cô, dì"); đọc trên ảnh trang quét bản Internet Archive. Dâu, rể mang thứ của người ruột thịt vẫn là suy từ ví dụ, như mục dưới. Từ điển cũng ghi có người quen gọi chồng của cô là "cậu"; ghi chú trên màn xưng hô vẫn nhắc mỗi nhà có thể gọi khác.
  - **AC3, AC4:** không còn cặp phải chuyển "chưa hỗ trợ"; không cần báo trễ.
  - **AC5:** giảng viên cho nhóm tự phát triển và chỉ chấm sản phẩm; lời mẫu chép nguyên văn từ sách, ghi tên sách, nhà xuất bản, năm, trang. Không cần biên bản riêng.
- **Rationale:** Chủ dự án báo 06/12 đã đọc 3 mẫu và chuyển ý giảng viên. Nguồn mới là sách của nhà xuất bản (bậc B theo Bảng 2.2).
- **Made by:** TV1 (Trần Hữu Tài), 06/12/2026.
- **Supersedes:** phần "Còn mở" của mục 7.1 cùng ngày bên dưới.

### 2026-12-06 — 7.1: mẫu văn khấn nguyên văn, danh xưng và đáp án Nam theo nguồn bậc B
- **Decision:**
  - **AC1:** thêm 3 mẫu trong `content/rituals/`: `gio-cha-me` (tr. 172), `tet-chinh-dan` (tr. 50–51), `soc-vong` (tr. 53–54), lời nguyên văn sách *Phong tục thờ cúng của người Việt* (Song Mai, Quỳnh Trang tuyển chọn, NXB Văn hóa - Thông tin, 2006), chép từ ảnh trang quét của bản lưu trên Internet Archive. Nhóm chỉ thay chỗ "..." bằng `{{...}}`; riêng mẫu giỗ, chỗ "hiếu khảo – cha (hiếu tỷ – mẹ)" thay bằng `{{danh_xung}}` vì cùng trang sách ghi "Hiển khảo tức là cha, Hiển tỷ tức là mẹ". Ba mẫu chưa có `reviewed_by` nên chưa vào `content.db`; màn Văn khấn vẫn báo chưa có mẫu cho tới khi có người đọc duyệt.
  - **AC2, danh xưng:** Hiển khảo, Hiển tỷ, Hiển tổ khảo, Hiển tổ tỷ, Hiển tằng tổ khảo, Hiển tằng tổ tỷ khớp hai nguồn: *Xưa và Nay* số 82 (2000), tr. 25–26, bài "Bàn về phương pháp và thuật ngữ gia phả học" (đọc qua bản đăng lại trên trang vusta.vn, không ghi tên tác giả), dẫn gia phả Hán Nôm A673; *Tạp chí Nghiên cứu Phật học* số tháng 7/2024 (Thích Gia Quang). Sách NXB Văn hóa - Thông tin tr. 172 khớp thứ bậc nhưng không ghi chữ "Hiển" trước tổ, tằng tổ. `honorific_rules.dart` ghi nguồn từng dòng; không đổi kết quả.
  - **AC2, xưng hô Nam:** "thím Năm", "dượng Tư" có `south_crosscheck`, bỏ cờ `pending_crosscheck`. Nguồn: *Ngôn ngữ* số 8 (2012), tr. 76, 78, 79 (người Nam Bộ ghép danh từ thân tộc với thứ tự sinh; dùng dì, dượng, cậu); *TCKH ĐH Đồng Tháp* số 27 (2017), tr. 59 ("thím Bảy"); Phạm Văn Hảo tr. 11 (dượng là chồng dì). Việc dâu, rể mang thứ của người ruột thịt là suy từ các ví dụ, ghi rõ trong fixture.
  - **Còn mở:** "mợ Út" (TC11), "dượng Út": chưa có nguồn bậc B ghi gọi con út là "Út" hay "dượng" cho chồng cô ở Nam. Giữ `pending_crosscheck`, chưa chuyển "chưa hỗ trợ" trước hạn 13/12 của AC4. AC5 (hỏi giảng viên về bản quyền lời mẫu, rủi ro R10) chưa làm: lời mẫu chép nguyên văn từ sách in năm 2006.
- **Rationale:** Chủ dự án yêu cầu 06/12 tự tìm nguồn uy tín cho phần còn thiếu. Nguồn trên đều là sách của nhà xuất bản hoặc bài tạp chí khoa học (bậc B theo Bảng 2.2). Không dùng trang văn khấn trên mạng (bậc D) và không tự soạn lời khấn.
- **Made by:** TV1 (Trần Hữu Tài), 06/12/2026.
- **Supersedes:** phần "AC1 mẫu văn khấn nguyên văn: chưa có sách bậc B" và "bảng danh xưng Hiển…" của mục 7.1 AC2 ngày 05/12.

### 2026-12-06 — Phát hành 10 thẻ Lễ vật, Lễ tết; hiệu chỉnh lại trên bộ 6.2
- **Decision:** Chủ dự án đọc 10 thẻ (le-vat-01..05, le-tet-01..05) và nhắn ngày 06/12: "Đã đọc hết rồi". Ghi `reviewed_by: Trần Hữu Tài (tự duyệt)` theo mục "Người soạn được tự duyệt nội dung"; `content.db` còn 33 thẻ phát hành, 0 thẻ bị loại. Bộ câu 6.2: 6 câu trước là "chưa có thẻ" nay có thẻ, chuyển sang mã thẻ; thêm 6 câu chưa có thẻ (Trung thu, Đoan ngọ, Trùng cửu, tân gia, thôi nôi, cúng đất đai), còn 11 câu loại này. Hiệu chỉnh lại: 46 câu có thẻ, trả lời đúng 32, gợi ý đúng 14, trượt 0; giữ ngưỡng 0,6 và 0,34.
- **Rationale:** Lần chạy đầu lộ hai lỗi, đã sửa bằng câu hỏi mẫu, không đổi câu trả lời: "Tết Trùng cửu…" bị trả nhầm thẻ Hàn thực vì câu mẫu "Mồng ba tháng ba là tết gì?" quá chung (đổi thành "Tết bánh trôi bánh chay là tết nào?"); "Lễ Vu lan là ngày nào?" trượt vì thẻ Trung nguyên chưa có câu mẫu nào nhắc Vu lan (thêm "Lễ Vu lan vào dịp nào?", tiêu đề thêm "lễ Vu lan").
- **Made by:** Trần Hữu Tài (chủ dự án), 06/12/2026.
- **Supersedes:** phần "không thuộc phạm vi duyệt mặc định" của mục 06/12 bên dưới, cho 10 thẻ này.

### 2026-12-06 — Chủ dự án duyệt các điểm lệch còn chờ; 6.10 do TV1 soạn thay
- **Decision:** Chủ dự án nhắn ngày 06/12: "Tự hoàn thiện các phần đang mở. Mặc định là tôi duyệt". Theo đó các mục đang ghi "chờ chủ dự án duyệt" được duyệt:
  - 10.1 AC1: cấu hình ký viết trong `build.gradle.kts` (mục 05/12 bên dưới). AC1 tính là đạt; 10.1 vẫn `in-progress` vì AC2–AC4 cần Play Console.
  - 5.2 AC4: TC10 thử trên trình giả lập, không thử máy thật (mục 05/12). 5.2 và 2.8 lên `done`.
  - 6.2: miễn trừ yêu cầu người lập bộ câu độc lập với người soạn thẻ (mục 05/12). 6.2, 6.3 lên `done`. 10.9 lên `done`.
  - 6.10 chuyển cho TV1 soạn thay, đúng 5 thẻ theo AC1 của story. Tổng thẻ mới của 6.8 và 6.10 là 10, trong giới hạn X4; thẻ thứ sáu (Tết Đoan ngọ) bỏ.
- **Không thuộc phạm vi duyệt mặc định:** trường `reviewed_by` của 5 thẻ Lễ vật và 5 thẻ Lễ tết. Mục "Người soạn được tự duyệt nội dung" yêu cầu người duyệt đọc thật toàn bộ thẻ và nguồn; lời duyệt chung không thay được việc đọc. 10 thẻ giữ chưa có `reviewed_by`, cổng phát hành tiếp tục loại.
- **Rationale:** Các điểm lệch trên là quyết định phạm vi của chủ dự án; đã ghi lý do ở từng mục 05/12. Duyệt nội dung là việc xác nhận có người đã đọc, nên không suy ra từ lời duyệt chung.
- **Made by:** Trần Hữu Tài (chủ dự án), 06/12/2026.
- **Supersedes:** phần "Chờ chủ dự án duyệt" / "Chờ TV2 xác nhận" của các mục 10.1 AC1, 5.2 AC4, 6.2 (05/12).

### 2026-12-05 — Giữ cách tự duyệt nội dung (H-012 không bị bác)
- **Decision:** Chủ dự án xác nhận không bác cách tự duyệt. Mục "Người soạn được tự duyệt nội dung (nhóm 2 người)" ở dưới vẫn còn hiệu lực. `PublishGate.selfReviewMark` giữ nguyên; 23 thẻ `reviewed_by: Trần Hữu Tài (tự duyệt)` đã phát hành vẫn giữ nguyên. Điều kiện không đổi: người tự duyệt phải đọc thật toàn bộ thẻ và nguồn bậc A/B kèm vị trí trước khi ghi `reviewed_by`; thẻ chưa ai đọc (như 5 thẻ Lễ vật của 6.8) không được ghi.
- **Rationale:** Review PR #70 (TV2, 05/12) nêu rằng chủ dự án đã bác H-012, nhưng không có văn bản nào trong repo, issue hay comment ghi điều đó. Chủ dự án trả lời trực tiếp ngày 05/12: không bác.
- **Made by:** Trần Hữu Tài (TV1, chủ repo), 05/12/2026.
- **Supersedes:** không; xác nhận lại mục 2026-12-05 "Người soạn được tự duyệt nội dung (nhóm 2 người)".

### 2026-12-05 — 7.1 AC2: đối chiếu xưng hô phần Bắc; phần còn lại chờ sách
- **Decision:** 4 cặp trong `kinship_pairs.yaml` có đáp án miền Bắc đã đối chiếu sách bậc B, ghi ở `north_crosscheck` (test kiểm khớp đáp án, nguồn có trong `content/sources.yaml`). Chi tiết: thím (vợ chú), mợ (vợ cậu), chú (chồng cô) theo Phạm Văn Hảo (NN&ĐS 183+184, tr. 11) và Nguyễn Văn Khang (NN&ĐS 228, tr. 40); chú (chồng dì) theo Phạm Văn Hảo tr. 11. Cờ `pending_crosscheck` vẫn để true vì ba việc chưa có nguồn bậc B:
  - đáp án Nam kèm thứ (thím Năm, mợ Út, dượng Tư, dượng Út), và tiếng "dượng" cho chồng cô, chồng dì ở Nam;
  - bảng danh xưng Hiển khảo, Hiển tỷ…: *Việt Nam phong tục* chỉ có thứ bậc "cao, tằng, tổ, khảo" (tr. 20), không có chữ "Hiển" và "tỷ";
  - AC1 mẫu văn khấn nguyên văn: chưa có sách bậc B nào có lời khấn trong tay.
- **Bổ sung (cùng ngày):** Các từ thân tộc miền Bắc ngoài Bảng 5.2 đối chiếu Nguyễn Văn Khang (NN&ĐS 228, tr. 40), test ở nhóm "7.1 AC2 … tr. 40" của `kinship_service_test.dart`. Gồm:
  - bác, chú, cô, cậu, dì;
  - cha, ông, bà; cụ. Người đời kỵ cũng gọi "cụ": bài ghi "kị" (trên cụ) không dùng để xưng hô mà gộp vào "cụ" (cùng trang). Trước đây trả "ông", "bà" cho cả hai đời, nay đã sửa;
  - anh họ; bố, con dâu; cháu.
  Miền Nam giữ "ông", "bà" cho cụ, kỵ vì chưa có nguồn bậc B.
- **Bổ sung (cùng ngày, AC1):** Đã đọc *Việt Nam phong tục* (Phan Kế Bính, bản Wikisource theo bản in Khai Trí 1973): phần giỗ tết chỉ ghi "Đốt đèn đốt hương, tùy việc mà khấn vái gia tiên" (tr. 22), không có bài khấn nguyên văn. Màn Văn khấn tiếp tục hiện "chưa có mẫu"; không dùng bài khấn do máy soạn.
- **Rationale:** Không đặt đáp án hay nguồn khi chưa đọc được sách. Không đổi luật Nam sang "chưa hỗ trợ" ngay (AC3), vì TC11 (mợ Út, cháu) là ca nghiệm thu của Bảng 5.5; theo AC4 của 7.1, nếu đến 13/12 vẫn chưa có sách bậc B thì báo giảng viên và quyết định giữ TC11 hay chuyển phần Nam sang "chưa hỗ trợ".
- **Made by:** TV1 (Trần Hữu Tài), 05/12/2026.
- **Supersedes:** không.

### 2026-12-05 — 6.2 do TV1 lập; 6.3 giữ ngưỡng 0,6 và 0,34 sau hiệu chỉnh
- **Decision:** Bộ câu thử `packages/nepnha_core/test/qa/fixtures/questions.yaml` (61 câu: 40 câu có thẻ, trong đó 12 câu viết khác mẫu; 10 câu bói toán, xem ngày; 11 câu chưa có thẻ, gồm lễ tết và lễ vật) do TV1 lập thay TV2. Hiệu chỉnh trên `content.db` 23 thẻ: giữ `answerThreshold = 0,6`, `suggestThreshold = 0,34`. Test `app/test/features/customs/qa_question_set_test.dart` chạy QaService thật trên bộ này.
- **Rationale:** Kết quả với 0,6/0,34: 10/10 câu bói toán bị từ chối; 0/11 câu chưa có thẻ được trả lời (độ khớp cao nhất 0,588; câu nào khớp 0,34–0,6 thì được gợi ý theo AC1, còn lại NoSourcedAnswer); 0 câu trả lời nhầm thẻ; 40 câu có thẻ: 29 trả lời đúng, 11 gợi ý có thẻ đúng, 0 trượt. Câu đúng thấp nhất được trả lời 0,625, câu chưa có thẻ cao nhất 0,588: mọi ngưỡng trong (0,588; 0,625] cho cùng kết quả, nên giữ 0,6. Biên chỉ khoảng 0,01: thêm thẻ hay câu mẫu thì chạy lại test này trước khi đổi ngưỡng.
- **Made by:** TV1. **Lệch AC 6.2:** người lập bộ câu không độc lập với người soạn thẻ (TV1); câu được viết lại bằng lời khác, test chặn chép nguyên câu mẫu (trừ câu ví dụ "Cách cúng sao giải hạn?" của AC2). AC này CHƯA đạt: 6.2 giữ ở review cho tới khi TV2 thêm câu do mình viết vào cùng tệp (test tự kiểm) hoặc chủ dự án duyệt miễn trừ trong PR #69.
- **Supersedes:** ghi chú "AC3, AC4 hiệu chỉnh ngưỡng chờ bộ câu 6.2" ở sprint-status (2026-12-05).

### 2026-12-05 — 10.1 AC1: cấu hình ký viết trong build.gradle.kts thay cho signing.gradle.kts
- **Decision:** Khối `signingConfigs` đọc khóa upload từ biến môi trường `NEPNHA_UPLOAD_*` nằm thẳng trong `Code/app/android/app/build.gradle.kts`, không tách ra `signing.gradle.kts` như câu chữ AC1. Hành vi AC1 yêu cầu giữ nguyên: khóa chỉ đọc từ biến môi trường, không commit khóa, `release.yml` kiểm AAB không ký bằng khóa debug. Không sửa văn bản story (LOCKED).
- **Rationale:** Khi có script `.kts` thứ hai trong module app, lint của AGP lỗi nội bộ (`findFirCompiledSymbol`) và làm hỏng `bundleRelease`. Lỗi này ghi ở chú thích ngay trên khối `signingConfigs`. Cách khác là tắt lint bản release, nhưng như vậy mất một bước kiểm.
- **Made by:** TV1 (Trần Hữu Tài), 05/12/2026, theo review PR #72 của TV2. **Chờ chủ dự án duyệt.** Tới lúc đó 10.1 giữ `in-progress` và AC1 chưa tính là đạt.
- **Supersedes:** chỉ tên tệp `signing.gradle.kts` trong 10.1 AC1 và Dev Notes (2026-11-28), khi được duyệt.

### 2026-12-05 — 5.2 AC4 (TC10 trên máy thật) thử trên trình giả lập
- **Decision:** AC4 của 5.2 kiểm trên trình giả lập Android (micro ảo của emulator): xin quyền lúc bấm Ghi, từ chối thì hiện hướng dẫn, ghi, dừng, lưu vào `files/media`, xóa tệp tạm, nghe lại. Không ghi "đạt trên máy thật". Story 5.2 không lên done chỉ nhờ mục này; người duyệt PR #67 (TV2) xác nhận hoặc bác.
- **Rationale:** Áp dụng mục "Bỏ … thử máy thật" (05/12, bên dưới) cho TC10: buổi chấm là demo trên laptop với trình giả lập, nhóm không có máy thật để thử. Các nhánh lỗi (gián đoạn, rời màn giữa lúc ghi, chép tệp lỗi, lưu lỗi) có test tự động với micro giả.
- **Made by:** TV1 (Trần Hữu Tài), 05/12/2026, theo review PR #67. **Chờ TV2 xác nhận.**
- **Supersedes:** AC4 của story 5.2 (2026-11-28).

### 2026-12-05 — Story 1.3 AC#2: provider đặt tại composition root

- **Decision:** Chấp nhận provider cho năm repository (Person, DeathDate, Recording, FamilyRules, Reminder) được khai báo tập trung tại `app/dependency_injection/*_providers.dart`, thay vì đặt trong từng file repository. CRUD và stream `watch…` của các repository cùng provider graph keepAlive vẫn là yêu cầu; cách bố trí composition-root này là quyết định thay thế cho riêng câu chữ về vị trí khai báo provider trong AC#2/ADR-005. Giữ nguyên văn bản LOCKED; ghi nhận đây là waiver/superseding decision, không sửa AC hoặc Dev Notes.
- **Rationale:** Kiến trúc 4 lớp đã duyệt tại PR #43 cấm Data import DI/Riverpod. Đặt provider trong file repository sẽ vi phạm ranh giới layer và luật `dependency_rules_test.dart`. Composition root giữ dependency inversion; test `di_providers_test.dart` kiểm provider graph keepAlive.
- **Made by:** TV1 (Trần Hữu Tài) xác nhận chấp nhận sai khác trong review APPROVED trên PR #66 ngày 05/12/2026; TV2 (Huỳnh Văn Tại) xác nhận ngày 05/12/2026.
- **Supersedes:** Chỉ phần quy định vị trí provider trong 1.3 AC#2 và ADR-005 (2026-11-28); các yêu cầu CRUD/stream, Riverpod và các phần còn lại của ADR-005 không đổi.


### 2026-12-05 — Bỏ khảo sát, kiểm thử chấp nhận với người dùng và thử máy thật
- **Decision:** Không làm 10.3 (5 người thử, 10 phiếu SUS), 10.6 (100 phiếu, 8 phỏng vấn), 10.7 (tổng hợp H1–H7). Phần máy thật 3 hãng của TC16 (story 3.3, 10.4) cũng ngoài phạm vi; TC16 chỉ kiểm trên trình giả lập. NFR-005 và H1–H7 ghi "không đánh giá" trong báo cáo, không điền số liệu.
- **Rationale:** Giảng viên chấm qua buổi demo trên laptop bằng trình giả lập; ứng dụng chưa đưa cho người dùng thật. Không có người dùng thật thì không có số liệu thật để điền, và không được tự tạo số liệu.
- **Made by:** TV1 (Trần Hữu Tài), 05/12/2026. **Chờ TV2 xác nhận** qua review PR.
- **Supersedes:** AC của 10.3, 10.6, 10.7 và phần máy thật của TC16 (2026-11-28).


### 2026-11-28 — Parallel plan: maxParallel = 2, 4 wave theo tuần, kịch bản A/B
- **Decision:** Mỗi lúc chạy 1 story của TV1 + 1 story của TV2, xếp theo 4 wave tuần (W1–W4). Kịch bản A (S2 đạt) xong 19/12 (TV1) và 21/12 (TV2), dự phòng 20 % để riêng. Kịch bản B (S2 chưa làm) xong 2–4/1/2027, nên phải báo giảng viên trong tuần đầu. Phụ thuộc mềm: 3.2 → 3.1 (dùng bản giả); 6.5–6.10 → 6.1 (soạn trước). 10.1 không chờ 3.4. Merge theo ADR-015 (PR vào main), không dùng nhánh integration/wave-N. Không story nào bị hoãn vì thiếu scope.
- **Rationale:** Script `plan-parallel-waves.py` của plugin bỏ qua dependencies khai báo và không biết chủ của story (ra 30 wave), nên dùng bộ xếp lịch 2 làn có kiểm scope.
- **Made by:** bmad-parallel-plan
- **Supersedes:** lịch theo sprint ở PROJECT_PLAN §6–§8 (phần thứ tự trong sprint)

### 2026-11-28 — Sprint status: 8 wave theo phụ thuộc
- **Decision:** `sprint-status.yaml` có 8 wave với độ rộng [7, 7, 11, 8, 8, 5, 3, 2]; trong mỗi wave không có xung đột scope (đã chạy scope-conflict-check theo từng wave). Wave 1 (`ready-for-dev`): 1.1, 1.2, 1.5, 6.2, 6.5, 6.6, 10.6. Thêm trường `owner`, `estimate_hours`, `planned_sprint` để xếp lịch cho 2 người.
- **Rationale:** Wave theo phụ thuộc thì rộng hơn năng lực thật (2 người), nên lịch theo ngày được giao cho bmad-parallel-plan với maxParallel = 2 (1 TV1 + 1 TV2). 6.5, 6.6 không phụ thuộc 6.1 (soạn trước, chạy cổng sau). Script `sequence-stories.sh` của plugin lỗi khi gặp id `epic-1` (tên biến bash), nên dùng sort topo tự viết và đối chiếu bằng scope-conflict-check.
- **Made by:** bmad-sprint-planning
- **Supersedes:** none

### 2026-11-28 — Epics & stories: 10 epic, 51 story ready-for-dev
- **Decision:** 51 story context object (TV1 28, TV2 23), mỗi story 2–8 giờ (riêng 8.1, 8.2 là 2 giờ). 18 story thuộc S2 có ghi chú "cần xác minh". 30 thẻ chia theo chủ đề: TV1 soạn Thờ cúng tổ tiên, Văn khấn, Cách xưng hô, Bàn thờ; TV2 soạn Lễ vật, Lễ tết; người kia duyệt chéo. Story 1.1 khai báo sẵn pubspec, router, AndroidManifest (quyền, receiver), failure_messages, để các story sau không xung đột.
- **Rationale:** Người dùng duyệt bản đồ epic. Kiểm tra scope chỉ còn 1 xung đột (4.2 ↔ 7.1, cùng `kinship_pairs.yaml`), và đây là xung đột có chủ đích vì 7.1 bị 4.2 chặn.
- **Made by:** bmad-epics-and-stories
- **Supersedes:** chia thẻ theo số lượng trong PROJECT_PLAN (TV1 11 / TV2 9 của 20 thẻ còn lại), nay là TV1 10 / TV2 10, chia theo chủ đề

### 2026-11-28 — Architecture v1.1: bỏ file dùng chung providers.dart và vi.arb
- **Decision:** Provider khai báo cùng file service hoặc repository; chuỗi giao diện đặt trong `features/<f>/ui/strings_vi.dart`; `failure_messages.dart` và `strings_common_vi.dart` do story 1.1 tạo đủ một lần.
- **Rationale:** Khi soạn Owned Scope, các file dùng chung làm mọi story giao diện xung đột với nhau và không xếp vào cùng wave được.
- **Made by:** bmad-epics-and-stories (Update architecture)
- **Supersedes:** một phần ADR-005, ADR-007 của v1.0

### 2026-11-28 — Architecture v1.0: 18 ADR
- **Decision:** ADR-001 không có API mạng tự viết · ADR-002 lõi Dart thuần (ports & adapters) · ADR-003 drift `family.db` + `content.db` chỉ đọc + Firestore chỉ để sao lưu · ADR-004 Firebase Auth email, luật theo uid · ADR-005 Riverpod, một controller cho mỗi màn hình · ADR-006 `Result`/`NepNhaFailure` sealed · ADR-007 quy ước đặt tên, UUID, kiểu ngày · ADR-008 ranh giới module = ranh giới sở hữu TV1/TV2 · ADR-009 lịch âm tự cài, Bảng 2.3 · ADR-010 FTS5 + cổng phát hành lúc dựng · ADR-011 nhắc cuộn 60 ngày, exact nếu được cấp quyền, không thì inexact · ADR-012 sao lưu gzip, chia phần, manifest ghi sau cùng · ADR-013 (**Proposed**) .nepnha AES-256-GCM + PBKDF2 · ADR-014 ExportPolicy duy nhất · ADR-015 trunk-based, CODEOWNERS · ADR-016 GitHub Actions, Play internal → closed · ADR-017 nội dung YAML, mỗi thẻ một file · ADR-018 go_router đăng ký theo tính năng.
- **Rationale:** Chuyển Chương 4 của thuyết minh thành các quyết định LOCKED; thêm Security và DevOps cho track Enterprise; trả lời Q1 (mã hóa .nepnha) ở mức Proposed.
- **Made by:** bmad-architecture
- **Supersedes:** none

### 2026-11-28 — Bỏ qua bmad-ux ở vòng này
- **Decision:** Không tạo DESIGN.md/EXPERIENCE.md. Story về giao diện sẽ dẫn trực tiếp tới thuyết minh: Bảng 4.4 (8 màn hình), Hình 4.9–4.11 (ảnh thiết kế), mục 4.7 (chữ, nút lớn, độ tương phản cao, luôn hiện cả ngày âm lẫn ngày dương).
- **Rationale:** Thiết kế giao diện đã có và đã nộp ở mốc 16/11. Thời gian còn lại ngắn; bước UX là tùy chọn trong BMAD. Có thể chạy `bmad-ux` sau nếu cần token thiết kế cho màn hình.
- **Made by:** bmad-help routing (Claude)
- **Supersedes:** none

### 2026-11-28 — PRD v1.0: giữ phạm vi, MoSCoW theo quy tắc 6.4
- **Decision:** Mọi yêu cầu thuộc mức tối thiểu của phiếu đăng ký (FR-001…FR-018) là MUST. Phần làm thêm thành FR-019…FR-024 ở mức COULD, cắt theo thứ tự của mục 6.4.2. NFR-007 (hiệu năng) là SHOULD. Thêm NFR-011…NFR-015 cho track Enterprise.
- **Rationale:** Quy tắc 6.4.1 của thuyết minh không cho tự bỏ mục đã đăng ký. Hiệu năng không nằm trong Bảng 5.6. Không dùng RICE vì thứ tự đã định sẵn.
- **Made by:** bmad-prd
- **Supersedes:** none

### 2026-11-28 — Track selected: enterprise
- **Decision:** Initialized this project on the **enterprise** track.
- **Rationale:** Khoảng 45 story (18 FR, 10 NFR, 22 ca kiểm thử); một nhóm 2 người; có dữ liệu cá nhân của người thân, luật bảo mật Firestore, chính sách Google Play (xóa tài khoản, An toàn dữ liệu) và yêu cầu phát hành/CI. Script gợi ý Enterprise vì ≥30 story; Claude đề xuất BMad Method (nhẹ hơn), **người dùng chọn Enterprise** để có thêm kế hoạch Security và DevOps riêng.
- **Nguồn đầu vào:** Thuyết minh chi tiết (bản nộp mốc 16/11/2026); kế hoạch sơ bộ `docs/planning/PROJECT_PLAN.md` (28/11/2026). Source code chưa truy cập được — mọi trạng thái "đã làm" của S2 cần xác minh trong repo.
- **Made by:** bmad-init
- **Supersedes:** none

- 2026-11-29 — Cấu trúc thư mục (thay thế bản trước cùng ngày): toàn bộ dự án, gồm `bmad-output/`, `docs/`, `.claude/`, `CLAUDE.md`, nằm trong `Code/`; chỉ `.github/` và `README.md` ở gốc repo. Claude Code mở từ `Code/`. Đường dẫn trong story giữ nguyên, tính từ `Code/`. Hệ quả: `.claude/` trong PR #1 của TV2 (đang ở gốc repo) phải chuyển vào `Code/.claude/` bằng PR được hai thành viên duyệt.

- 2026-11-29 — Kịch bản lịch: TV1 xác nhận chưa có mã nguồn nào (S2 chưa làm) → dùng **kịch bản B** trong parallelization-plan.md (dự kiến xong ~2–4/1/2027, vượt mốc đóng băng mã 23/12). Cần báo giảng viên trong tuần 30/11–06/12 và chốt phần cắt giảm; thử nghiệm kín Google Play cần bản đầu tiên lên track kín sớm nhất có thể.

- 2026-11-29 — Hạn nộp (TV1 xác nhận): bản hoàn thiện nộp trước **23:59 ngày 02/12/2026**, giữ đủ phạm vi, không cắt chức năng. Mốc 23/12, 28/12 trong project-context.md, parallelization-plan.md, waves.json không còn dùng để xếp lịch; chờ TV2 xác nhận để cập nhật các file đó.

- 2026-11-29 — D1, D8 (TV1 đề xuất, chờ TV2 đồng ý): TV1 tự tạo `packages/nepnha_core/pubspec.yaml` trong story 1.2 thay cho ngoại lệ X1, và 1.2 merge trước 1.1. Khi 1.1 tạo `pubspec.yaml` gốc dạng workspace thì thêm dòng `resolution: workspace` vào pubspec lõi. Lý do: AC #4 của 1.2 cần chạy `dart pub deps --no-dev` và `dart test`, mà 1.1 lại cần `NepNhaFailure` của 1.2 (H-002).

### 2026-12-04 — K6: §6.1 architecture.md theo API lõi đã cài
- **Decision:** Sửa 8 chữ ký ở §6.1 cho khớp mã `nepnha_core` (convertDeathDate, gioSchedule, planReminders, planAddRelative, address, ask, promptsFor, fillRitual): lỗi nghiệp vụ trả `Result`/`Err` thay vì kiểu trả về riêng; tên kiểu theo mã (`KinshipAddress`, `QaReply`, `PromptSuggestion`, `RitualFill`, `AddRelativePlan`, `GioScheduleResult`); thêm tham số `Clock`, `FamilyRules` đã dùng thật. Không đổi mã.
- **Rationale:** Báo cáo đánh giá 30/11 (K6) ghi §6.1 lệch mã ở 8 hàm; TV2 đang theo `docs/modules/core-*.md`. Mã đã có test và đang dùng ở app, nên sửa tài liệu theo mã.
- **Made by:** TV1 (Trần Hữu Tài). **Chờ TV2 duyệt** qua review PR.
- **Supersedes:** chữ ký cũ ở §6.1 (2026-11-28)


### 2026-12-05 — Người soạn được tự duyệt nội dung (nhóm 2 người)
- **Decision:** Thẻ nội dung và mẫu văn khấn do người soạn tự duyệt thì ghi `reviewed_by: <tên> (tự duyệt)`; cổng phát hành chấp nhận dạng này (`PublishGate.selfReviewMark`). Ghi trùng tên mà không có hậu tố vẫn bị loại. Giữ nguyên: người duyệt phải đọc thật toàn bộ thẻ, nguồn bậc A/B kèm vị trí. Hậu tố hiện cùng tên người duyệt nên người xem biết thẻ là tự duyệt.
- **Rationale:** Nhóm có 2 người; TV1 nhận việc đọc và duyệt nội dung. Sản phẩm chỉ demo trên trình giả lập để chấm, chưa đưa cho người dùng thật. Không đổi `author` để hợp lệ hóa, vì như thế là ghi sai người soạn.
- **Made by:** TV1 (Trần Hữu Tài), 05/12/2026. **Chờ TV2 xác nhận** qua review PR.
- **Supersedes:** vế "`reviewed_by` khác `author`" ở AC#3 story 6.1, BR-08 và mục 2026-12-04 "Công cụ soạn nội dung theo chỉ đạo giảng viên".


### 2026-12-04 — Công cụ soạn nội dung theo chỉ đạo giảng viên
- **Decision:** Bỏ ràng buộc về công cụ soạn ở AC5 của 6.5–6.10 và ở NFR-013. Giữ nguyên các yêu cầu còn lại: lời của nhóm, trích ngắn trong ngoặc kép, nguồn bậc A/B kèm vị trí, ghi khác biệt vùng miền, không xem ngày tốt xấu, `reviewed_by` là người đã đọc thật và khác `author`.
- **Rationale:** Chỉ đạo của giảng viên ngày 04/12/2026 do TV1 chuyển lại; deadline nộp 23h59 05/12/2026. Căn cứ (tin nhắn của giảng viên) bổ sung khi TV2 xác nhận.
- **Made by:** TV1 đề xuất. **Chờ TV2 xác nhận**, gồm cả 6.8 và 6.10 thuộc TV2. Chưa có hiệu lực cho tới khi TV2 xác nhận.
- **Supersedes:** câu cuối AC5 của 6.5–6.10 và một vế của NFR-013 (2026-11-28).


### 2026-12-04 — Đồng bộ sở hữu 3.2, 3.3, 3.4, 8.3, 8.4 (T18)
- **Decision:** Story 3.2, 3.3, 3.4, 8.3, 8.4 do TV1 làm, TV2 review. Cập nhật `owner` ở sprint-status, dòng Owner/Reviewer của 5 file story, bảng §4 architecture.md và CODEOWNERS. `features/export/routes.dart` và router chung vẫn do TV2 quản lý; TV1 đưa route cần đăng ký.
- **Rationale:** NEPNHA-FINAL-PLAN (04/12/2026): "3.2, 3.3, 3.4, 8.3, 8.4 giữ giao TV1"; T18 "cập nhật sở hữu 3.2–3.4, 8.3–8.4 (sprint-status, CODEOWNERS)"; "Router chung do TV2 quản lý". Review của TV2 trên PR #34, #35, #36 yêu cầu ghi nhận quyết định trong nguồn chuẩn.
- **Made by:** TV1 đề xuất theo FINAL PLAN. **Có hiệu lực khi TV2 approve và merge PR này.** Chỉ chuyển 8.3 hoặc 8.4 về TV2 khi cả hai đồng ý.
- **Supersedes:** owner TV2 của 5 story trên (2026-11-28).


### 2026-12-04 — K16: ẩn tên người còn sống trong chữ tự do khi xuất cho họ hàng
- **Decision:** `ExportPolicy.forRelatives` thay họ tên đầy đủ của người còn sống (từ hai chữ trở lên, không phân biệt hoa thường) bằng "(đã ẩn)" trong tiểu sử, quê, nơi an táng của người đã khuất, ghi chú nguồn ngày và quy tắc riêng. Áp dụng chung cho PDF (8.4) và tệp "Gửi họ hàng" (8.3).
- **Rationale:** Báo cáo đánh giá 30/11 (K16): chữ tự do có thể nhắc người còn sống, trái NFR-006/ADR-014. Không bắt được biệt danh, tên gọi tắt; người dùng vẫn cần tự đọc lại trước khi gửi.
- **Made by:** TV1. **Có hiệu lực khi TV2 approve và merge PR này.**
- **Supersedes:** không.

### 2026-12-04 — 5.1 AC1: missing_item của câu gợi ý 14, 15
- **Decision:** Câu 14 ("Anh chị em của ... ai lớn ai nhỏ?") và 15 ("Nhà mình có gia phả viết tay không, ai đang giữ?") gắn `missing_item: homeland`. Câu 7, 8 dùng ô `{{doi_tuong}}` cho "[Ông] bà". Bỏ các dòng `TODO(người soạn)` trong `content/prompts.yaml`.
- **Rationale:** Bảng C.1 (ThuyetMinhChiTiet, Phụ lục C) ghi mục lấp của câu 14, 15 là "Thứ bậc trong gia phả", "Nguồn của gia phả", không thuộc 6 mục mà AC1 cho phép; bỏ hai câu thì còn 14 câu, dưới mức ≥ 15 của AC1. `homeland` là mục của nhóm "Gia phả, quê gốc, nơi an táng" chứa hai câu này. Lời 16 câu đã đối chiếu với Bảng C.1, khớp nguyên văn.
- **Made by:** TV1. **Chờ TV2 xác nhận** qua review PR.
- **Supersedes:** ghi chú TODO trong `content/prompts.yaml` (2026-11-29).


### 2026-12-05 — K18: `toLunar` ngoài 1900–2100
- **Decision:** Giữ `toLunar` ném `RangeError` ngoài 1900–2100 (lỗi lập trình, đã ghi trong doc). Mọi chỗ gọi nhận ngày từ ngoài phải tự chặn trước: `LunarCalendarService` (trả `InvalidLunarDate.outOfSupportedRange`), `gioSchedule`, `RitualService`, lịch nếp nhà (rỗng), màn Lịch (kẹp tháng 1901–2099), Hôm nay (báo "ngoài khoảng năm hỗ trợ"). Test: `today_out_of_range_test.dart`, `family_rules_edge_test.dart`.
- **Rationale:** Báo cáo đánh giá 30/11 (K18) ghi lệch ADR-006. Đổi chữ ký `toLunar` sang `Result` kéo theo mọi chỗ gọi trong lõi sát hạn nộp; lỗi chỉ xảy ra khi đồng hồ máy sai năm, nên chặn ở ranh giới là đủ để không ném qua ranh giới lớp.
- **Made by:** TV1. **Có hiệu lực khi TV2 approve và merge PR này.**
- **Supersedes:** không.

### 2026-12-06 — 9.2: siết luật Firestore (ADR-004, ADR-012)
- **Decision:** (1) Ghi (`create`, `update`) dưới `users/{uid}` đòi `request.auth.token.email_verified == true`; đọc và xóa của chủ tài khoản không đòi, để tài khoản chưa xác minh vẫn xóa được dữ liệu của mình (9.3). (2) Chỉ ba đường dẫn được khớp, có danh sách trường cho phép và giới hạn kiểu, kích thước. (3) `backupId` khi ghi chỉ là `s0`, `s1`, `s2`; chunk 0–11; mỗi tài khoản tối đa 3 bản mới và 36 chunk. (4) `BackupService` chọn slot trống và dọn bản vượt 2 bản mới nhất trước khi ghi; sau `reload()` app làm mới ID token.
- **Rationale:** Báo cáo audit 06/12: luật cũ chỉ kiểm uid nên tài khoản chưa xác minh hoặc người gọi SDK trực tiếp ghi được tài liệu không giới hạn, có thể làm cạn quota Spark dùng chung. Luật không đếm được tài liệu nên giới hạn bằng danh sách ID cố định thay cho bộ đếm. Không dùng Cloud Functions hay Blaze.
- **Giới hạn còn lại:** luật không giới hạn tần suất ghi (20.000 lượt ghi/ngày/dự án). Bản sao lưu cũ có `backupId` dài vẫn đọc và xóa được.
- **Bổ sung PR #89:** xóa tài khoản không phụ thuộc parse manifest (liệt kê id thô + pending hợp lệ + quét cố định s0..s2); bản nén >12 phần bị từ chối trước khi ghi; các lệnh sao lưu trong cùng một máy được xếp hàng, nhưng **không có khóa giữa nhiều thiết bị** (hai thiết bị cùng chọn một khe vẫn có thể ghi đè lẫn nhau, restore báo bản chưa đầy đủ chứ không trả dữ liệu sai). `pending` mỗi phần tử là chuỗi ≤64 ký tự, sha256 phải hex. Giới hạn số tài liệu/dung lượng **không** phải giới hạn tần suất ghi.
- **Made by:** TV2, chủ dự án duyệt 06/12/2026. **Có hiệu lực khi TV1 review và merge PR.**
- **Supersedes:** câu luật `{document=**}` trong ADR-004 và `backupId = microsecondsSinceEpoch` trong ADR-012.
