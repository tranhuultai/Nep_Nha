# Product Requirements Document (PRD) — Nếp Nhà

**Project Name:** Nếp Nhà
**Version:** 1.0
**Date:** 2026-11-28
**Author:** Claude (BMAD PM workflow), theo thuyết minh của TV1 Trần Hữu Tài, TV2 Huỳnh Văn Tại
**Status:** Draft — chờ TV1 (chủ sản phẩm) xác nhận
**Track:** Enterprise

> Nguồn sự thật về *cái gì* và *vì sao*. *Làm thế nào* nằm ở `architecture.md`. Chi tiết tràn, câu hỏi mở nằm ở `addendum.md`; quyết định ghi ở `decision-log.md`.
> **Nguồn:** Thuyết minh chi tiết (bản nộp mốc 16/11/2026), Chương 1–6. Mã yêu cầu ở thuyết minh (FR-01…FR-18, NFR-01…NFR-10) được đổi sang dạng BMAD 3 chữ số (FR-001…, NFR-001…) **giữ nguyên số thứ tự**, nên FR-007 = FR-07 của thuyết minh. Yêu cầu mới thêm bắt đầu từ FR-019 và NFR-011.

---

## Executive Summary

**Problem Statement:** Các gia đình Việt hay nhầm hoặc phải hỏi lại ngày giỗ âm lịch. Đặc biệt với người mất trước năm 1976, lịch âm hai miền tính theo hai múi giờ khác nhau (UTC+7 và UTC+8) nên cùng một ngày dương có thể ra hai ngày âm. Thông tin về ông bà nằm trong trí nhớ của người lớn tuổi và mất dần. Phong tục thờ cúng trên mạng lẫn nhiều nội dung không có nguồn, kể cả bói toán, xem ngày.

**Proposed Solution:** Ứng dụng Android chạy ngoại tuyến, gồm: gia phả nhiều đời; đổi ngày mất theo lịch đúng thời kỳ và vùng, khi các lịch lệch nhau thì để gia đình chọn; tự sinh lịch giỗ, lễ tết và nhắc chuẩn bị; ghi âm lời kể theo câu hỏi gợi ý; tính xưng hô theo vai vế và vùng miền; tra cứu phong tục chỉ từ thẻ có nguồn bậc A, B; văn khấn tự điền danh xưng; xuất "Sổ gia phả – nếp nhà" để chia sẻ.

**Business Value:** Đạt đủ 10 mục của phiếu đăng ký đồ án và phần bổ sung tài khoản, sao lưu. Kiểm chứng các giả thuyết H1–H7 làm cơ sở cho định hướng khởi nghiệp (mục 6.7 của thuyết minh). Phát hành trên Google Play.

**Target Outcome:** Mọi tiêu chí tối thiểu của Bảng 5.6 đạt trước khi đóng băng mã 23/12/2026; thử nghiệm kín ≥12 người × 14 ngày đến 27/12/2026; bảo vệ 28/12/2026.

---

## Project Overview

### Background
Đồ án Công nghệ phần mềm. Đặc tả và thiết kế đã nộp ở mốc 16/11/2026. Đến mốc đó nhóm chưa lập trình; phạm vi giữ nguyên, phần lập trình nén vào S2–S4. Thuyết minh đã khảo sát 23 sản phẩm hiện có; điểm khác biệt của Nếp Nhà là lịch theo thời kỳ có hỏi khi lệch, ghi nguồn của ngày mất, và tra cứu có cổng nguồn.

### Current State → Desired State
- **Current (28/11/2026):** Đã có đặc tả, thiết kế, kế hoạch kiểm thử. Lập trình S2 (16/11–29/11) **chưa xác minh** vì chưa truy cập được repo. 0/30 thẻ tại 16/11. Chưa có mẫu văn khấn bậc B. Chưa có tài khoản Google Play tại 16/11.
- **Desired (23/12/2026):** Ứng dụng đạt FR-001…FR-018 và NFR-001…NFR-015 ở mức tối thiểu; 22 ca kiểm thử có kết quả; bản ở kênh thử nghiệm kín.

### Stakeholders
| Stakeholder | Role | Interest | Influence |
|-------------|------|----------|-----------|
| TV1 — Trần Hữu Tài | Chủ sản phẩm; lõi nghiệp vụ, nội dung | Phạm vi, tiêu chí nghiệm thu, độ đúng của lịch, xưng hô, nội dung | Cao |
| TV2 — Huỳnh Văn Tại | Ứng dụng, Firebase, phát hành | Kiến trúc ứng dụng, độ tin cậy nhắc, phát hành | Cao |
| Giảng viên hướng dẫn | Đánh giá, duyệt thay đổi phạm vi | Đúng phiếu đăng ký, quy trình nhóm | Cao |
| Người lo giỗ, con cháu, người lớn tuổi | Người dùng | Ngày giỗ đúng, dễ dùng, riêng tư | TB |
| Người thử nghiệm kín (≥12) | Người dùng sớm | Phản hồi | TB |
| Google Play | Nền tảng phát hành | Chính sách dữ liệu, xóa tài khoản, targetSdk | Cao |

---

## Goals and Objectives

### Business Goals
1. **G1 — Đạt phạm vi đăng ký:** 10 mục và phần tài khoản, sao lưu đạt mức tối thiểu (Bảng 5.6) trước 23/12/2026.
2. **G2 — Đúng và minh bạch:** ngày âm, xưng hô, nội dung phong tục đúng và luôn có nguồn (NFR-001, NFR-002).
3. **G3 — Phát hành:** thử nghiệm kín ≥12 người × 14 ngày (14/12–27/12), đủ điều kiện xin phát hành chính thức sau 28/12.
4. **G4 — Kiểm chứng thị trường:** đo H1–H7 (≥100 phiếu, 8 phỏng vấn).
5. **G5 — Riêng tư, chi phí 0:** chỉ gói Spark; dữ liệu gốc trên máy.

### User Goals
1. **U1:** Người lo giỗ biết đúng ngày giỗ của từng người và được nhắc trước 7, 3, 1 ngày.
2. **U2:** Con cháu ghi lại được lời kể của ông bà theo câu hỏi gợi ý, gắn đúng người.
3. **U3:** Biết cách xưng hô và phong tục kèm nguồn, không bị dẫn tới bói toán.
4. **U4:** Chia sẻ gia phả cho họ hàng mà không lộ thông tin người còn sống.
5. **U5:** Không mất dữ liệu khi đổi máy.

---

## Functional Requirements

> Định dạng `FR-###: <PRIORITY> — <capability>`. Mức MUST gồm mọi yêu cầu thuộc mức tối thiểu của phiếu đăng ký (quy tắc 6.4.1); phần làm thêm là COULD (FR-019…FR-024).

### Nhóm A — Tài khoản và dữ liệu (bổ sung theo đề xuất của nhóm; FR-003 có phần thuộc mục 3.3)

### FR-001: MUST — Đăng ký tài khoản email (TM FR-01, UC01)
**Description:** Người dùng tạo tài khoản bằng họ tên, email, mật khẩu ≥ 8 ký tự; ứng dụng gửi thư xác minh email.
**Acceptance Criteria:**
- Given email chưa dùng, when đăng ký với mật khẩu ≥ 8 ký tự, then tài khoản được tạo và thư xác minh được gửi.
- Given email đã có tài khoản, when đăng ký, then báo "email đã được dùng" và không tạo thêm tài khoản (TC01).
- Mật khẩu dưới 8 ký tự hoặc hai ô mật khẩu không khớp thì bị từ chối ngay trên form.
- Phải đánh dấu đồng ý điều khoản và chính sách riêng tư thì mới đăng ký được.
**Related Epic:** EPIC-001

### FR-002: MUST — Đăng nhập, đăng xuất, đặt lại mật khẩu (TM FR-02, UC02, UC03)
**Description:** Đăng nhập bằng email, mật khẩu; đăng xuất; quên mật khẩu thì nhận thư đặt lại.
**Acceptance Criteria:**
- Given tài khoản đã đăng ký, when chọn Quên mật khẩu và đặt mật khẩu mới theo thư, then đăng nhập được bằng mật khẩu mới và mật khẩu cũ bị từ chối (TC02).
- Sai mật khẩu thì báo lỗi, không lộ email có tồn tại hay không.
- Sau lần đăng nhập đầu, ứng dụng mở được khi không có mạng (NFR-003).
**Related Epic:** EPIC-001

### FR-003: MUST — Sao lưu, khôi phục, xuất/nhập .nepnha (TM FR-03, UC05)
**Description:** Sao lưu dữ liệu chữ lên Cloud Firestore và khôi phục trên máy khác cùng tài khoản. Xuất và nhập tệp .nepnha gồm cả ảnh, ghi âm, có hai chế độ: "Sao lưu của tôi" (đầy đủ, bắt buộc mật khẩu) và "Gửi họ hàng" (người còn sống chỉ có họ tên, quan hệ). Khi nhập mà gặp người trùng thì hỏi có gộp không.
**Acceptance Criteria:**
- Given máy A có gia phả mẫu 4 đời và đã sao lưu, when máy B cùng tài khoản khôi phục bản mới nhất, then người, quan hệ, ngày mất, nếp nhà trên máy B trùng máy A (TC03).
- Given đã có bản sao lưu, when mất mạng giữa lúc ghi bản mới, then không có tài liệu mô tả cho bản dở dang và vẫn khôi phục được bản trước (TC04, BR-11).
- Chỉ cho sao lưu khi email đã xác minh; mỗi tài khoản giữ tối đa 2 bản, bản cũ nhất chỉ bị xóa sau khi bản mới đã ghi đủ.
- Chế độ "Sao lưu của tôi" không xuất được khi chưa đặt mật khẩu. Chế độ "Gửi họ hàng" khi nhập vào máy khác không còn trường nào khác của người còn sống (TC22).
- Xuất rồi nhập lại tệp .nepnha không mất dữ liệu.
**Related Epic:** EPIC-008, EPIC-009

### FR-004: MUST — Xóa tài khoản trong ứng dụng (TM FR-04, UC04)
**Description:** Xóa tài khoản cùng mọi bản sao lưu trên Cloud Firestore. Có trang web nhận yêu cầu xóa tài khoản (chính sách Google Play).
**Acceptance Criteria:**
- Given tài khoản có bản sao lưu, when xóa tài khoản và nhập lại mật khẩu khi được hỏi, then không còn tài liệu nào dưới `users/{uid}` và tài khoản không còn trong Firebase Authentication (TC06).
- Dữ liệu trên Firestore được xóa trước, tài khoản được xóa sau.
- Trang web yêu cầu xóa tài khoản truy cập công khai được và có đường dẫn trong hồ sơ cửa hàng.
**Related Epic:** EPIC-009

### Nhóm B — Gia phả và lời dặn của ông bà (mục 1.1, 1.2, 1.3)

### FR-005: MUST — Quản lý thành viên gia phả (TM FR-05, UC06; mục 1.1)
**Description:** Thêm, sửa, xóa thành viên với các trường họ tên, giới, cha mẹ, vợ chồng theo thứ tự, thứ tự sinh, năm sinh, quê quán, nơi an táng, tiểu sử, ảnh. Thêm nhanh theo quan hệ với mình; tự tạo người trung gian "chưa rõ tên".
**Acceptance Criteria:**
- Given gia phả chưa có bố của người dùng, when thêm nhanh "ông nội", then bố "chưa rõ tên" được tạo và ông nội ở đúng đời +2 (TC07).
- Một người có tối đa hai cha mẹ và có thể có nhiều vợ hoặc chồng theo thứ tự.
- Không có trường bệnh tật hay nguyên nhân mất.
- Nhập được gia phả mẫu 4 đời, 25 người.
**Related Epic:** EPIC-002

### FR-006: MUST — Xem gia phả theo đời và theo nhánh (TM FR-06, UC07; mục 1.1)
**Description:** Xem theo đời, theo nhánh; hiện nét vợ chồng, cha mẹ – con; đánh dấu người cần bổ sung thông tin.
**Acceptance Criteria:**
- Mỗi người hiện đúng đời so với người dùng.
- Người thiếu ngày mất âm lịch hoặc quê quán có dấu "cần bổ sung" và xuất hiện ở mục Cần xem.
- Gia phả 200 người mở trong < 1 giây (NFR-007).
**Related Epic:** EPIC-002

### FR-007: MUST — Nhập ngày mất theo lịch đúng thời kỳ và vùng (TM FR-07, UC08–UC10; mục 1.1)
**Description:** Nhập ngày mất theo âm lịch, dương lịch hoặc chỉ năm. Đổi ngày theo lịch của đúng thời kỳ và vùng (Bảng 2.3); từ chối ngày không tồn tại; khi các lịch cho kết quả khác nhau thì để gia đình chọn; ghi nguồn của ngày.
**Acceptance Criteria:**
- Given ngày mất 29/1/1968, nơi mất "chưa rõ", when nhập, then hiện hai phương án có nhãn lịch là mùng 1 tháng Giêng Mậu Thân (Bắc) và 30 tháng Chạp Đinh Mùi (Nam); trạng thái "Cần xác nhận"; chưa sinh lịch giỗ (TC08, BR-02).
- Given nhập mùng 1 tháng Giêng nhuận năm 2021, then báo ngày không tồn tại, nêu lý do, không lưu (TC09).
- Chỉ biết năm thì lưu trạng thái "Ước lượng", chưa sinh lịch giỗ.
- Ngày mất trước 1945, và ngày trước 1976 tính theo quy tắc nhóm, đều mang nhãn "chưa kiểm chứng".
- Mỗi ngày mất có ít nhất một nguồn (bia mộ, giấy tờ, lời kể) và ghi người, thời điểm xác nhận.
**Related Epic:** EPIC-002

### FR-008: MUST — Ghi âm lời kể theo câu hỏi gợi ý (TM FR-08, UC12; mục 1.2)
**Description:** Ghi âm theo câu hỏi gợi ý (≥15 câu thuộc 3 chủ đề); gắn bản ghi vào người kể và người được kể; có lời đồng ý của người kể ở đầu bản ghi; câu hỏi về mục còn thiếu đứng đầu.
**Acceptance Criteria:**
- Given bà nội còn sống, ông nội đã khuất và chưa có lời dặn, when mở ghi âm với bà nội về ông nội, then câu hỏi về lời dặn đứng đầu; bản ghi gắn đúng hai người; đầu bản ghi có lời đồng ý (TC10).
- Quyền micro chỉ được xin khi người dùng bấm ghi âm.
- Không gợi ý ghi âm trẻ em.
**Related Epic:** EPIC-005

### FR-009: MUST — Xưng hô hai chiều theo vai vế và vùng miền (TM FR-09, UC11, UC13; mục 1.3)
**Description:** Xem cách xưng hô hai chiều giữa hai người theo miền Bắc hoặc miền Nam, kèm giải thích; ngoài phạm vi đã kiểm thì báo "chưa hỗ trợ".
**Acceptance Criteria:**
- Given gia phả có cậu và vợ của cậu, chọn miền Nam, then gọi vợ của cậu là "mợ" kèm thứ, giải thích "vợ của em trai mẹ", chiều ngược lại là "cháu" (TC11).
- Đúng 100 % trên bộ cặp đã đối chiếu sách bậc B, gồm cả cặp vai vế ngược tuổi.
- Cặp ngoài phạm vi đã kiểm (mục 4.6.1) trả "chưa hỗ trợ", không đoán.
**Related Epic:** EPIC-004

### Nhóm C — Phong tục, tập quán có nguồn kiểm chứng (mục 2.1–2.4)

### FR-010: MUST — Tra cứu theo chủ đề và từ khóa (TM FR-10, UC14; mục 2.1)
**Description:** Tra cứu theo 6 chủ đề đã đăng ký (thờ cúng tổ tiên, lễ tết, bàn thờ, lễ vật, văn khấn, cách xưng hô) và theo từ khóa có dấu hoặc không dấu.
**Acceptance Criteria:**
- Tìm "ban tho" cho cùng kết quả như "bàn thờ" (TC12).
- Lọc được theo từng chủ đề; ≥ 30 thẻ, mỗi chủ đề ≥ 5 thẻ.
- Kết quả trả về trong < 0,3 giây (NFR-007).
**Related Epic:** EPIC-006

### FR-011: MUST — Thẻ hiện nguồn, vùng miền, lịch sử; cổng phát hành (TM FR-11; mục 2.2, 2.3)
**Description:** Mỗi thẻ hiện nguồn (bậc, tài liệu, nơi ban hành hoặc nhà xuất bản, năm, trang hoặc điều), khác biệt vùng miền, lịch sử chỉnh sửa. Chỉ thẻ có nguồn bậc A, B đã được duyệt mới được đóng gói.
**Acceptance Criteria:**
- Thẻ chỉ có nguồn báo chí (bậc C) không có trong gói nội dung (TC13, BR-08).
- Người duyệt khác người soạn; mỗi lần sửa tạo một dòng lịch sử.
- Mở thẻ bất kỳ thấy đủ các trường nguồn.
**Related Epic:** EPIC-006

### FR-012: MUST — Hỏi đáp chỉ bằng thẻ đã duyệt (TM FR-12, UC15; mục 2.1, 2.3)
**Description:** Trả lời câu hỏi bằng thẻ đã duyệt khớp câu hỏi; gần khớp thì gợi ý tối đa 3 câu hỏi đã có thẻ; không có thẻ phù hợp thì trả "Chưa có giải đáp có nguồn". Không dùng mô hình ngôn ngữ.
**Acceptance Criteria:**
- Trên bộ ≥ 60 câu hỏi thử, không câu nào thiếu nguồn mà được trả lời (NFR-002).
- Câu không khớp thẻ nào được trả "Chưa có giải đáp có nguồn", không bị trả lời sai.
- Mọi câu trả lời hiện kèm nguồn bậc A hoặc B.
**Related Epic:** EPIC-006

### FR-013: MUST — Từ chối bói toán, xem ngày (TM FR-13; mục 2.4)
**Description:** Từ chối câu hỏi về bói toán, xem ngày giờ, tử vi, giải hạn; không màn hình nào có nội dung loại này (BR-10).
**Acceptance Criteria:**
- Hỏi "Cách cúng sao giải hạn?" thì bị từ chối và được dẫn tới thẻ ranh giới nội dung (TC14).
- 10/10 câu bói toán, xem ngày trong bộ thử bị từ chối.
- Rà soát mọi màn hình: không có ngày tốt xấu, giờ hoàng đạo, sao hạn, tuổi hợp.
**Related Epic:** EPIC-006

### Nhóm D — Giữ và truyền nếp nhà (mục 3.1, 3.2, 3.3)

### FR-014: MUST — Lịch giỗ 20 năm, lễ tết, lịch tháng âm dương (TM FR-14, UC16; mục 3.1)
**Description:** Tự sinh lịch giỗ 20 năm từ ngày mất đã xác nhận; lễ tết theo âm lịch Việt Nam (Thanh minh theo kinh độ Mặt Trời 15°, tất niên là ngày cuối tháng Chạp); lịch tháng hiện cả ngày âm lẫn ngày dương.
**Acceptance Criteria:**
- Với múi giờ máy UTC+7, bật lễ tết năm Đinh Mùi thì hiện Tết 06/02/2027, Thanh minh 05/04/2027, ông Công ông Táo 19/01/2028 (TC15).
- Chỉ ngày mất "Đã xác nhận" mới sinh lịch giỗ. Ngày "Có dị bản" giữ lịch theo ngày đã xác nhận trước đó (BR-03).
- Ngày giỗ từ 2026 trở đi tính theo lịch hiện hành UTC+7 (BR-04).
- Đối chiếu tay 24 ngày với lịch bloc đều khớp.
**Related Epic:** EPIC-003

### FR-015: MUST — Nhắc, thêm vào lịch điện thoại, lời mời giỗ (TM FR-15, UC16, UC17; mục 3.1)
**Description:** Nhắc trước 7, 3, 1 ngày và đúng ngày, kể cả sau khi khởi động lại máy; thêm ngày giỗ vào lịch điện thoại (.ics); soạn lời mời giỗ gửi qua ứng dụng nhắn tin.
**Acceptance Criteria:**
- Thông báo nhắc vẫn đến đúng ngày sau khởi động lại và khi bật tiết kiệm pin, trên máy của 3 hãng (TC16, NFR-004).
- Quyền thông báo được xin khi bật nhắc; nếu bị từ chối thì báo ở mục Cần xem.
- Tệp .ics mở được bằng ứng dụng lịch; lời mời gửi được qua Zalo.
**Related Epic:** EPIC-003

### FR-016: MUST — Ghi nếp nhà và quy tắc riêng (TM FR-16, UC18; mục 3.1)
**Description:** Ghi tiên thường, cách giỗ khi mất ngày 30 hoặc trong tháng nhuận, lễ tết nhà làm, giờ nhắc và các quy tắc riêng của gia đình.
**Acceptance Criteria:**
- Given người mất ngày 30 tháng Chạp, năm tính giỗ có tháng Chạp thiếu, when mở lịch giỗ năm đó lần đầu, then ứng dụng hỏi nhà chọn cách giỗ với phương án tính sẵn là ngày 29; lựa chọn được lưu và áp dụng cho năm sau (TC17, BR-05).
- Mất trong tháng nhuận cũng được hỏi khi gặp lần đầu (BR-06).
- Tiên thường chỉ hiện khi nhà bật (BR-07).
**Related Epic:** EPIC-003

### FR-017: MUST — Văn khấn tự điền danh xưng (TM FR-17, UC19; mục 3.2)
**Description:** Soạn văn khấn từ mẫu có nguồn bậc B (≥ 3 mẫu); tự điền ngày âm, năm can chi, danh xưng theo quan hệ giữa người khấn và người được cúng; ô tự điền được tô màu và sửa tay được; ngoài phạm vi đã kiểm thì để trống.
**Acceptance Criteria:**
- Cháu nội soạn văn khấn giỗ ông nội thì danh xưng "Hiển tổ khảo", ngày âm và can chi được tự điền, tô màu, sửa tay được (TC18).
- Soạn văn khấn giỗ ông ngoại thì ô danh xưng để trống, ghi "cần người am hiểu xác nhận"; không ô nào bị điền đoán (TC19, BR-09).
- Mỗi mẫu ghi nguồn bậc B kèm trang.
**Related Epic:** EPIC-007

### FR-018: MUST — Xuất "Sổ gia phả – nếp nhà" PDF (TM FR-18, UC20; mục 3.3)
**Description:** Xuất PDF gồm bìa, cây theo đời, hồ sơ từng người, lịch giỗ và lễ tết năm tới, nếp nhà, danh mục lời kể, nguồn của các ngày mất; chia sẻ qua ứng dụng khác. Người còn sống mặc định chỉ in họ tên, quan hệ.
**Acceptance Criteria:**
- Gia phả mẫu có người còn sống và người đã khuất, xuất với cài đặt mặc định thì PDF đủ phần và người còn sống chỉ có họ tên, quan hệ (TC20).
- Gửi được qua Zalo; tiếng Việt hiển thị đúng dấu.
**Related Epic:** EPIC-008

### Nhóm E — Phần làm thêm (chỉ khi mọi mục đạt tối thiểu; thứ tự cắt theo mục 6.4.2)

### FR-019: COULD — Hỏi kịp
**Description:** Tìm người đã khuất mà chỉ còn ít người trong nhà từng gặp, gợi ý hỏi ai, hỏi gì vào dịp cả nhà gặp nhau gần nhất (mục 4.6.3). Được giữ đến cuối vì là điểm khác biệt.
**Acceptance Criteria:**
- Trên gia phả mẫu (mục 5.1.4), buổi được ưu tiên nhất là hỏi bà nội Hòa về ông cố Lộc vào dịp giỗ ông nội Khang (20/12/2026).
- Không lời giải thích nào nêu tuổi; mỗi buổi tối đa 3 câu.
**Related Epic:** EPIC-005

### FR-020: COULD — Lịch cúng sau khi mất
**Description:** Các mốc cúng sau khi mất; tắt cho tới khi có nguồn bậc A/B (BR-07).
**Acceptance Criteria:**
- Chỉ bật được khi mỗi mốc có nguồn bậc A/B.
**Related Epic:** EPIC-003

### FR-021: COULD — Danh xưng bên ngoại trong văn khấn
**Description:** Mở rộng FR-017 cho bên ngoại, dâu, rể khi có nguồn bậc B.
**Acceptance Criteria:**
- Đúng 100 % trên bộ cặp bên ngoại đã đối chiếu sách bậc B.
**Related Epic:** EPIC-007

### FR-022: COULD — Tra xưng hô không cần cây
**Description:** Tra xưng hô bằng cách chọn chuỗi quan hệ, không cần nhập gia phả.
**Acceptance Criteria:**
- Kết quả trùng với FR-009 trên cùng cặp.
**Related Epic:** EPIC-004

### FR-023: COULD — Chọn phần khi xuất sổ
**Description:** Người dùng chọn phần nào của sổ được xuất.
**Acceptance Criteria:**
- Bỏ chọn một phần thì phần đó không có trong PDF.
**Related Epic:** EPIC-008

### FR-024: COULD — Sơ đồ cây đồ họa
**Description:** Vẽ gia phả dạng sơ đồ cây (ngoài dạng danh sách theo đời).
**Acceptance Criteria:**
- Gia phả 4 đời, 25 người hiện được trên một màn hình, có phóng to và thu nhỏ.
**Related Epic:** EPIC-002

---

## Non-Functional Requirements

### NFR-001: Nhất quán lịch — MUST (Reliability) (TM NFR-01)
**Description:** Đổi dương → âm → dương mọi ngày 1900–2100 theo cả UTC+7 lẫn UTC+8 đều về đúng ngày ban đầu; không ngày âm nào trả ra là "ngày 0" hay thuộc tháng nhuận không có thật.
**Acceptance / Threshold:** 146.828/146.828 lượt đúng.
**Measurement Method:** Kiểm thử đơn vị tự động trên lõi Dart, chạy trong CI.

### NFR-002: Đúng, minh bạch nội dung — MUST (Reliability) (TM NFR-02)
**Description:** Không câu nào được trả lời khi thiếu nguồn bậc A, B; xưng hô đúng 100 % trên bộ cặp có đáp án; mỗi ngày giỗ hiện cách tính và nguồn.
**Acceptance / Threshold:** 0 câu thiếu nguồn được trả lời trên ≥ 60 câu thử; 100 % cặp xưng hô đúng.
**Measurement Method:** Bộ câu hỏi thử có đáp án; bộ cặp xưng hô đã đối chiếu sách bậc B.

### NFR-003: Ngoại tuyến — MUST (Reliability) (TM NFR-03)
**Description:** Sau lần đăng nhập đầu, mọi chức năng trừ tài khoản và sao lưu chạy được khi không có mạng.
**Acceptance / Threshold:** 0 lỗi ở chế độ máy bay; tài khoản và sao lưu báo "cần mạng" (TC21).
**Measurement Method:** Kiểm thử thủ công ở chế độ máy bay trên máy thật.

### NFR-004: Tin cậy nhắc — MUST (Reliability) (TM NFR-04)
**Description:** Nhắc đến đúng ngày sau khi khởi động lại máy và khi bật tiết kiệm pin.
**Acceptance / Threshold:** Đạt trên máy của 3 hãng.
**Measurement Method:** Thử trên máy thật, có ảnh chụp minh chứng (TC16).

### NFR-005: Dễ dùng — MUST (Usability) (TM NFR-05)
**Description:** Người mới thêm người đã khuất đầu tiên kèm ngày mất trong dưới 60 giây; chữ, nút lớn, độ tương phản cao cho người lớn tuổi.
**Acceptance / Threshold:** 5/5 người thử < 60 s; điểm SUS ≥ 68 trên 10 phiếu (5 người trẻ, 5 người lớn tuổi).
**Measurement Method:** Kiểm thử chấp nhận có bấm giờ; phiếu SUS.

### NFR-006: Riêng tư, bảo mật — MUST (Security) (TM NFR-06)
**Description:** Không lưu mật khẩu; chỉ chủ tài khoản đọc, ghi được bản sao lưu của mình; ảnh, ghi âm không lên đám mây; không có trường sức khỏe; xóa được tài khoản và dữ liệu.
**Acceptance / Threshold:** 100 % ca luật bảo mật đúng (chủ tài khoản, tài khoản khác, chưa đăng nhập) (TC05).
**Measurement Method:** Kiểm thử luật trên Firebase Local Emulator Suite trong CI; rà mã.

### NFR-007: Hiệu năng — SHOULD (Performance) (TM NFR-07)
**Description:** Mở gia phả 200 người dưới 1 giây; tra cứu dưới 0,3 giây trên máy tầm trung.
**Acceptance / Threshold:** p95 < 1 s (mở gia phả), p95 < 0,3 s (tra cứu) qua 20 lần đo.
**Measurement Method:** Đo trên máy thật tầm trung với gia phả 200 người sinh tự động. *(Bổ sung so với thuyết minh: thuyết minh chưa có ca kiểm thử cho NFR này.)*

### NFR-008: Tương thích — MUST (Compatibility) (TM NFR-08)
**Description:** targetSdk 36 (Android 16) theo yêu cầu của Google Play từ 31/8/2026.
**Acceptance / Threshold:** `targetSdkVersion = 36` trong bản phát hành.
**Measurement Method:** Kiểm tra cấu hình bản dựng; Play Console chấp nhận bản tải lên.

### NFR-009: Bảo trì — MUST (Maintainability) (TM NFR-09)
**Description:** Lõi nghiệp vụ viết bằng Dart thuần, tách khỏi giao diện và Firebase, có kiểm thử đơn vị.
**Acceptance / Threshold:** Package lõi không phụ thuộc Flutter hay Firebase; CI chạy kiểm thử lõi và phải xanh trước khi gộp mã.
**Measurement Method:** `dart pub deps` trên package lõi; quy tắc bảo vệ nhánh.

### NFR-010: Chi phí — MUST (Cost) (TM NFR-10)
**Description:** Chỉ dùng dịch vụ có trong gói Spark (miễn phí) của Firebase.
**Acceptance / Threshold:** Dự án Firebase ở gói Spark; không bật Cloud Storage, SMS hay Functions trả phí.
**Measurement Method:** Kiểm tra cấu hình dự án Firebase.

### NFR-011: Tuân thủ bảo vệ dữ liệu cá nhân — MUST (Compliance) *(mới, Enterprise)*
**Description:** Xử lý thông tin về người thân (kể cả người đã khuất) và giọng nói như dữ liệu cá nhân theo quy tắc thiết kế của nhóm (mục 2.1.2, Luật 91/2025/QH15, Nghị định 356/2025/NĐ-CP): thu thập tối thiểu, lưu trên máy, không có dữ liệu sức khỏe, không gợi ý ghi âm trẻ em, có lời đồng ý của người kể. Đây là quy tắc thiết kế, không phải kết luận pháp lý.
**Acceptance / Threshold:** Chính sách riêng tư công khai liệt kê đúng dữ liệu thu thập; 0 trường sức khỏe trong schema; 100 % bản ghi có đoạn đồng ý ở đầu.
**Measurement Method:** Rà schema và chính sách theo checklist; kiểm tra luồng ghi âm (TC10).

### NFR-012: Tuân thủ chính sách Google Play — MUST (Compliance) *(mới, Enterprise)*
**Description:** Khai báo An toàn dữ liệu đúng (email, họ tên, dữ liệu chữ khi sao lưu, mã hóa khi truyền, xóa được); có xóa tài khoản trong ứng dụng và qua web; thử nghiệm kín ≥12 người liên tục ≥14 ngày; mô tả nêu rõ ứng dụng không có bói toán.
**Acceptance / Threshold:** Bản lên kênh thử nghiệm kín được Google duyệt trước 11/12/2026; ≥12 người opt-in trước 13/12; đủ 14 ngày đến 27/12.
**Measurement Method:** Trạng thái và báo cáo người thử trên Play Console.

### NFR-013: Bản quyền và nguồn nội dung — MUST (Compliance) *(mới, Enterprise)*
**Description:** Thuật toán lịch viết lại từ mô tả, không chép mã gốc (chỉ cho dùng phi thương mại); thẻ viết bằng lời của nhóm, trích nguyên văn ngắn đặt trong ngoặc kép và có dẫn nguồn; không dùng AI tạo nội dung phong tục, văn khấn, quy tắc ngày giỗ (rủi ro R10).
**Acceptance / Threshold:** 100 % thẻ và mẫu có nguồn kèm vị trí; mã lịch có ghi công thuật toán, không có đoạn mã sao chép.
**Measurement Method:** Review nội dung chéo (người duyệt ≠ người soạn); review mã lõi lịch.

### NFR-014: Vận hành và phát hành — MUST (Operability/DevOps) *(mới, Enterprise)*
**Description:** Mọi thay đổi vào `main` qua PR có CI (kiểm thử lõi, `flutter analyze`, kiểm thử luật Firestore, dựng `content.db`); bản phát hành được ký, có số phiên bản và ghi chú phát hành; theo dõi lỗi crash và ANR qua Android vitals của Play Console; trong đợt thử nghiệm kín, cập nhật bản mới mỗi tuần.
**Acceptance / Threshold:** 100 % commit vào `main` qua PR có CI xanh; lỗi mức chặn được sửa và đẩy bản mới trong ≤ 48 giờ trong đợt thử nghiệm kín.
**Measurement Method:** Lịch sử GitHub Actions, PR; lịch sử bản phát hành trên Play Console.

### NFR-015: Khả năng khôi phục — MUST (Reliability) *(mới, Enterprise)*
**Description:** Sao lưu là thao tác nguyên tử ở mức bản: tài liệu mô tả ghi sau cùng; khôi phục kiểm tra phiên bản schema; luôn giữ được ít nhất một bản khôi phục được.
**Acceptance / Threshold:** TC03, TC04 đạt; khôi phục từ schema cũ hơn cùng major version thành công.
**Measurement Method:** Kiểm thử tích hợp trên 2 máy thật và trên bộ giả lập Firestore.

---

## Epics and User Stories (Outline)

> Outline. Story file chi tiết sẽ do `bmad-epics-and-stories` biên soạn. Không dùng điểm story; giao hàng tính theo số story.

### EPIC-001: Nền tảng ứng dụng và tài khoản
**Business Value:** Khung để mọi tính năng khác chạy; điều kiện cho sao lưu và phát hành.
**User Segments:** Mọi người dùng.
**Related Requirements:** FR-001, FR-002, NFR-008, NFR-009, NFR-010, NFR-014
**User Stories (sketch):**
- **STORY-001:** As a nhóm phát triển, I want một khung monorepo có lõi Dart thuần, app Flutter và CI, so that hai người code song song không phụ thuộc nhau.
  - Given một PR, when mở, then CI chạy kiểm thử lõi và `flutter analyze`.
- **STORY-002:** As a người dùng mới, I want tạo tài khoản bằng email, so that sau này sao lưu được dữ liệu.
  - Given email đã dùng, when đăng ký, then báo đã được dùng (TC01).
- **STORY-003:** As a người dùng, I want đặt lại mật khẩu qua email, so that không mất đường khôi phục.

### EPIC-002: Gia phả và ngày mất theo lịch đúng thời kỳ
**Business Value:** Điểm khác biệt cốt lõi (mục 1.1); nền cho lịch giỗ, xưng hô, văn khấn.
**User Segments:** Người lo giỗ, con cháu.
**Related Requirements:** FR-005, FR-006, FR-007, FR-024, NFR-001, NFR-007
**User Stories (sketch):**
- **STORY-004:** As a người lo giỗ, I want ngày mất được đổi theo lịch đúng thời kỳ và vùng, so that ngày giỗ không sai suốt các năm sau.
  - Given 29/1/1968, nơi mất chưa rõ, then hiện 2 phương án, chưa sinh lịch giỗ (TC08).
- **STORY-005:** As a con cháu, I want thêm "ông nội" bằng một thao tác, so that không phải nhập người trung gian (TC07).
- **STORY-006:** As a người dùng, I want xem gia phả theo đời, theo nhánh, so that biết ai còn thiếu thông tin.

### EPIC-003: Lịch giỗ, lễ tết, nhắc và nếp nhà
**Business Value:** Giá trị dùng hằng ngày (mục 3.1).
**User Segments:** Người lo giỗ.
**Related Requirements:** FR-014, FR-015, FR-016, FR-020, NFR-004
**User Stories (sketch):**
- **STORY-007:** As a người lo giỗ, I want lịch giỗ 20 năm tự sinh, so that không phải tự tính.
  - Given múi giờ UTC+7, then Tết 06/02/2027 (TC15).
- **STORY-008:** As a người lo giỗ, I want được nhắc trước 7, 3, 1 ngày kể cả sau khi khởi động lại máy, so that kịp chuẩn bị (TC16).
- **STORY-009:** As a gia đình, I want ghi cách nhà mình giỗ khi mất ngày 30 hoặc trong tháng nhuận, so that ứng dụng tính theo nếp nhà (TC17).

### EPIC-004: Xưng hô theo vai vế và vùng miền
**Business Value:** Mục 1.3; nền cho danh xưng văn khấn.
**User Segments:** Con cháu trẻ tuổi.
**Related Requirements:** FR-009, FR-022, NFR-002
**User Stories (sketch):**
- **STORY-010:** As a con cháu, I want biết gọi một người họ hàng thế nào theo miền Nam hoặc Bắc kèm giải thích, so that xưng hô đúng (TC11).

### EPIC-005: Lời kể và lời dặn của ông bà
**Business Value:** Mục 1.2; kiểm chứng H3, H7.
**User Segments:** Con cháu, người kể.
**Related Requirements:** FR-008, FR-019, NFR-011
**User Stories (sketch):**
- **STORY-011:** As a con cháu, I want câu hỏi gợi ý về điều nhà còn thiếu, so that biết hỏi ông bà gì (TC10).
- **STORY-012:** As a người kể, I want nói lời đồng ý trước khi được ghi âm, so that giọng nói của tôi được dùng có sự đồng ý.

### EPIC-006: Tra cứu, hỏi đáp phong tục có nguồn
**Business Value:** Mục 2.1–2.4; tách biệt với nội dung bói toán trên mạng.
**User Segments:** Mọi người dùng.
**Related Requirements:** FR-010, FR-011, FR-012, FR-013, NFR-002, NFR-007, NFR-013
**User Stories (sketch):**
- **STORY-013:** As a người dùng, I want tìm "ban tho" mà vẫn ra "bàn thờ", so that gõ không dấu vẫn tìm được (TC12).
- **STORY-014:** As a người dùng, I want mọi câu trả lời đều có nguồn, câu chưa có nguồn thì được nói thẳng, so that tin được nội dung (TC13).
- **STORY-015:** As a nhóm biên soạn, I want cổng phát hành chặn thẻ thiếu nguồn A/B, so that không thẻ nào lọt (BR-08).
- **STORY-016:** As a người dùng, I want câu hỏi giải hạn bị từ chối, so that ứng dụng không dẫn tôi tới mê tín (TC14).

### EPIC-007: Văn khấn tự điền danh xưng
**Business Value:** Mục 3.2.
**User Segments:** Người lo giỗ.
**Related Requirements:** FR-017, FR-021, NFR-013
**User Stories (sketch):**
- **STORY-017:** As a cháu nội, I want văn khấn giỗ ông tự điền "Hiển tổ khảo", ngày âm, can chi, so that không phải tra (TC18).
- **STORY-018:** As a người khấn bên ngoại, I want ô danh xưng để trống kèm ghi chú thay vì bị đoán, so that không khấn sai (TC19).

### EPIC-008: Xuất "Sổ gia phả – nếp nhà" và tệp .nepnha
**Business Value:** Mục 3.3; lan tỏa tới họ hàng; kiểm chứng H6.
**User Segments:** Người lo giỗ, họ hàng.
**Related Requirements:** FR-003 (phần .nepnha), FR-018, FR-023, NFR-006, NFR-011
**User Stories (sketch):**
- **STORY-019:** As a người dùng, I want xuất sổ PDF gửi qua Zalo mà người còn sống chỉ hiện họ tên, quan hệ, so that chia sẻ an toàn (TC20).
- **STORY-020:** As a họ hàng, I want nhập tệp .nepnha "Gửi họ hàng" vào máy mình, so that có gia phả chung (TC22).

### EPIC-009: Sao lưu, bảo mật, xóa tài khoản
**Business Value:** Không mất dữ liệu khi đổi máy (U5); yêu cầu Google Play.
**User Segments:** Mọi người dùng có tài khoản.
**Related Requirements:** FR-003 (phần Firestore), FR-004, NFR-006, NFR-015
**User Stories (sketch):**
- **STORY-021:** As a người dùng, I want sao lưu và khôi phục trên máy mới, so that không mất dữ liệu (TC03, TC04).
- **STORY-022:** As a người dùng, I want chỉ mình đọc được bản sao lưu của mình (TC05).
- **STORY-023:** As a người dùng, I want xóa tài khoản và mọi bản sao lưu ngay trong ứng dụng (TC06).

### EPIC-010: Phát hành, kiểm thử chấp nhận và nghiệm thu
**Business Value:** G3, G4; bằng chứng cho buổi bảo vệ.
**User Segments:** Người thử nghiệm kín, giảng viên.
**Related Requirements:** NFR-003, NFR-004, NFR-005, NFR-012, NFR-014
**User Stories (sketch):**
- **STORY-024:** As a nhóm, I want bản thử nghiệm kín lên Google Play trước 11/12, so that đủ 14 ngày đến 27/12.
- **STORY-025:** As a chủ sản phẩm, I want 22 ca kiểm thử chạy chéo và có bằng chứng, so that Bảng 5.6 có cột kết quả.

---

## Prioritization Summary (MoSCoW)

| Priority | Requirements | Rationale |
|----------|--------------|-----------|
| Must | FR-001…FR-018; NFR-001…NFR-006, NFR-008…NFR-015 | Mức tối thiểu của 10 mục đăng ký và phần bổ sung là bắt buộc (quy tắc 6.4.1); các NFR Enterprise là điều kiện để phát hành và không vi phạm pháp lý |
| Should | NFR-007 (hiệu năng) | Có ngưỡng đo được, nhưng không nằm trong Bảng 5.6; nếu không đạt thì ghi vào hạn chế |
| Could | FR-019 Hỏi kịp, FR-020 Lịch cúng sau khi mất, FR-021 Danh xưng bên ngoại, FR-022 Tra xưng hô không cần cây, FR-023 Chọn phần khi xuất sổ, FR-024 Sơ đồ cây đồ họa | Phần làm thêm; thứ tự cắt khi trễ theo mục 6.4.2 (cắt từ FR-024 lên, giữ FR-019 đến cuối) |
| Won't (this release) | iOS; máy chủ riêng; đồng bộ tức thời nhiều máy, nhiều người cùng sửa; bói toán, xem ngày; nội dung do AI sinh; hỏi đáp bằng mô hình ngôn ngữ; ảnh, ghi âm lên đám mây | Ngoài phạm vi phiếu đăng ký hoặc trái nguyên tắc nội dung và gói Spark |

Không dùng RICE: thứ tự đã do phiếu đăng ký và quy tắc 6.4 quyết định.

---

## Success Metrics

| Metric | Baseline | Target | Measurement Method | Frequency |
|--------|----------|--------|--------------------|-----------|
| Tiêu chí Bảng 5.6 đạt | 0/12 dòng (16/11) | 11/12 trước 23/12; 12/12 ngày 27/12 | Đối chiếu từng dòng có bằng chứng | Cuối mỗi sprint |
| Ca kiểm thử TC01–TC22 đạt | 0/22 | 22/22 | Báo cáo kiểm thử chéo | Cuối S4 |
| Thẻ phong tục đã phát hành | 0 | ≥ 20 ngày 06/12; ≥ 30 ngày 13/12 | Đếm thẻ qua cổng phát hành | Hằng tuần |
| Người thử nghiệm kín liên tục | 0 | ≥ 12 người × 14 ngày | Play Console | Hằng ngày trong 14/12–27/12 |
| Thời gian thêm người đã khuất đầu tiên | — | 5/5 người < 60 s | Bấm giờ | Một lần (S4a) |
| Điểm SUS | — | ≥ 68 | 10 phiếu | Một lần (S4a) |
| Giả thuyết H1–H7 có số liệu | 0/7 | 7/7 có kết luận | Khảo sát ≥ 100 phiếu, 8 phỏng vấn | S4b |

---

## Assumptions and Dependencies

### Assumptions
1. Mỗi thành viên làm khoảng 6 giờ/ngày, 6 ngày/tuần từ 30/11 đến 23/12/2026.
2. Trạng thái S2 (16/11–29/11) chưa được xác minh; kế hoạch có hai kịch bản (xem `addendum.md`).
3. Thư viện Flutter cho thông báo hẹn giờ chính xác, ghi âm, PDF, nén và mã hóa hoạt động với targetSdk 36.
4. Có thể mượn được sách bậc B về văn khấn và xưng hô trước 13/12/2026.
5. Ngày bảo vệ 28/12/2026 còn cần giảng viên xác nhận.

### Dependencies
| Dependency | Type | Owner | Status | Risk | Mitigation |
|------------|------|-------|--------|------|------------|
| Tài khoản Google Play Console đã xác minh | Bên ngoài | TV2 | Chưa xác minh | Cao — chặn thử nghiệm kín | Kiểm tra ngày 30/11; nếu chưa xác minh thì làm ngay |
| Dự án Firebase gói Spark | Bên ngoài | TV2 | Dự kiến S2 | TB | Tạo sớm; dùng emulator khi phát triển |
| Sách bậc B (văn khấn, xưng hô) | Nội dung | TV1 | Chưa có | Cao (R3) | Mượn thư viện tuần đầu; báo giảng viên nếu 13/12 chưa có |
| Nguồn bậc A/B cho 30 thẻ | Nội dung | TV1, TV2 | 0/30 tại 16/11 | Cao | Soạn rải đều; mốc 06/12 |
| ≥ 12 người thử nghiệm kín | Con người | TV2 | Chưa mời | TB (R6) | Mời 20 người từ 08/12 |
| 3 máy thật của 3 hãng | Thiết bị | TV2 | Chưa xác nhận | TB | Mượn máy của người thân |

---

## Constraints

- **Technical:** Flutter + Riverpod; drift/SQLite; lõi Dart thuần; Firebase Authentication (email + mật khẩu) và Cloud Firestore; Android targetSdk 36; ngoại tuyến là mặc định.
- **Business:** Chi phí 0 (gói Spark); không quảng cáo theo dõi; nội dung chỉ nguồn bậc A, B; không AI sinh nội dung phong tục.
- **Timeline:** Đóng băng mã 23/12/2026; thử nghiệm kín 14/12–27/12; bảo vệ 28/12/2026; xin phát hành chính thức sau buổi bảo vệ.

---

## Out of Scope

| Excluded | Reason | Revisit? |
|----------|--------|----------|
| Phiên bản iOS | Ngoài phiếu đăng ký | Sau đồ án |
| Máy chủ riêng; đồng bộ tức thời nhiều máy, nhiều người cùng sửa | Chi phí và độ phức tạp; dữ liệu gốc trên máy | Khi chuyển sang gói Blaze |
| Bói toán, xem ngày giờ, tử vi, giải hạn | Mục 2.4; Nghị định 110/2018/NĐ-CP | Không |
| Nội dung phong tục, văn khấn do AI sinh; hỏi đáp bằng LLM | Mục 2.2–2.3; nguyên tắc "không trả lời bịa" | Không |
| Ảnh, ghi âm lên đám mây | Gói Spark không có Cloud Storage; riêng tư | Khi chuyển sang gói Blaze |
| FR-019…FR-024 (phần làm thêm) | COULD; chỉ làm khi M4 đạt | Sau 23/12 nếu còn dự phòng |

---

## Risks and Mitigations

| Risk | Impact | Probability | Mitigation | Owner |
|------|--------|-------------|------------|-------|
| R3 — Không đủ nguồn bậc A, B cho 30 thẻ và 3 mẫu văn khấn | Cao | Cao | Chia soạn cho cả hai; mốc 06/12, 17/12; báo giảng viên theo quy tắc 6.4.3, 6.4.4 | TV1 |
| R5 — Phạm vi rộng so với 2 người; S2 trễ | Cao | Cao | Kịch bản B; dự phòng 20 %; thứ tự cắt định trước | TV1 |
| P1 — Google xét duyệt bản kín chậm hoặc từ chối | Cao | TB | Lên kênh kín trước 11/12; làm sẵn trang xóa tài khoản và khai báo dữ liệu | TV2 |
| R4 — Nhắc không đến do tiết kiệm pin | Cao | TB | Exact alarm, nhận sự kiện khởi động máy; thử 3 hãng; hướng dẫn bật quyền | TV2 |
| R2 — Lịch sai ở ca hiếm hoặc ngày trước 1945 | Cao | Thấp | Quét toàn bộ; nhãn "chưa kiểm chứng"; hỏi khi lệch | TV1 |
| R9 — Lộ dữ liệu cá nhân của người thân | Cao | Thấp | Luật Firestore có kiểm thử; ExportPolicy ẩn người còn sống | TV2 |
| R10 — Vi phạm bản quyền | Cao | TB | NFR-013 | TV1 |
| R6 — Thiếu người thử nghiệm kín | Cao | TB | Mời 20 người, nhắc giữa đợt | TV2 |

---

## Traceability Matrix

| Requirement | Business Goal | Epic | User Story | Test / Acceptance | Status |
|-------------|---------------|------|------------|-------------------|--------|
| FR-001 | G1, G3 | EPIC-001 | STORY-002 | TC01 | Planned |
| FR-002 | G1 | EPIC-001 | STORY-003 | TC02 | Planned |
| FR-003 | G1, G5 | EPIC-008, EPIC-009 | STORY-020, STORY-021 | TC03, TC04, TC22 | Planned |
| FR-004 | G1, G3 | EPIC-009 | STORY-023 | TC06 | Planned |
| FR-005 | G1 | EPIC-002 | STORY-005 | TC07 | Planned |
| FR-006 | G1 | EPIC-002 | STORY-006 | Bảng 5.6 mục 1.1 | Planned |
| FR-007 | G1, G2 | EPIC-002 | STORY-004 | TC08, TC09 | Planned |
| FR-008 | G1, G4 | EPIC-005 | STORY-011, STORY-012 | TC10 | Planned |
| FR-009 | G1, G2 | EPIC-004 | STORY-010 | TC11 | Planned |
| FR-010 | G1 | EPIC-006 | STORY-013 | TC12 | Planned |
| FR-011 | G1, G2 | EPIC-006 | STORY-015 | TC12, TC13 | Planned |
| FR-012 | G1, G2 | EPIC-006 | STORY-014 | TC13 | Planned |
| FR-013 | G1, G2 | EPIC-006 | STORY-016 | TC14 | Planned |
| FR-014 | G1, G2 | EPIC-003 | STORY-007 | TC15 | Planned |
| FR-015 | G1 | EPIC-003 | STORY-008 | TC16 | Planned |
| FR-016 | G1 | EPIC-003 | STORY-009 | TC17 | Planned |
| FR-017 | G1, G2 | EPIC-007 | STORY-017, STORY-018 | TC18, TC19 | Planned |
| FR-018 | G1, G5 | EPIC-008 | STORY-019 | TC20 | Planned |
| FR-019…FR-024 | G1 (làm thêm) | EPIC-005, 003, 007, 004, 008, 002 | — | Mục 5.1.4 (FR-019) | Could |
| NFR-001 | G2 | EPIC-002 (cross-cutting) | STORY-004 | Mục 5.1.1 | Planned |
| NFR-002 | G2 | EPIC-004, EPIC-006 | STORY-010, STORY-014 | Mục 5.1.2, 5.1.3 | Planned |
| NFR-003 | G1 | (cross-cutting) | STORY-025 | TC21 | Planned |
| NFR-004 | G1 | EPIC-003 | STORY-008 | TC16 | Planned |
| NFR-005 | G1, G4 | EPIC-010 | STORY-025 | 5 người, SUS | Planned |
| NFR-006 | G5 | EPIC-009 | STORY-022 | TC05 | Planned |
| NFR-007 | G1 | EPIC-002, EPIC-006 | STORY-006, STORY-013 | Đo trên máy thật | Planned |
| NFR-008 | G3 | EPIC-001 | STORY-001 | Cấu hình bản dựng | Planned |
| NFR-009 | G1 | EPIC-001 | STORY-001 | `dart pub deps`, CI | Planned |
| NFR-010 | G5 | EPIC-001 | STORY-001 | Cấu hình Firebase | Planned |
| NFR-011 | G5 | EPIC-005, EPIC-008 | STORY-012, STORY-019 | Checklist, TC10 | Planned |
| NFR-012 | G3 | EPIC-010 | STORY-024 | Play Console | Planned |
| NFR-013 | G2 | EPIC-006, EPIC-007 | STORY-015, STORY-017 | Review chéo | Planned |
| NFR-014 | G3 | EPIC-001, EPIC-010 | STORY-001, STORY-024 | GitHub Actions | Planned |
| NFR-015 | G5 | EPIC-009 | STORY-021 | TC03, TC04 | Planned |

---

## Handoff

- **To Architecture:** Kiến trúc đã có ở Chương 4 của thuyết minh. `bmad-architecture` cần chuyển nó thành ADR, ánh xạ đủ NFR-001…NFR-015, và bổ sung phần Security (mô hình đe dọa, luật Firestore, mã hóa .nepnha — câu hỏi mở Q1) và DevOps (CI, nhánh, ký bản dựng, kênh Play, Android vitals) theo track Enterprise. Phải chốt ranh giới module, vì đây là căn cứ chia Owned File/Module Scope cho 2 người.
- **To Sprint/Story Planning:** Epics outline ở trên là nguồn để biên soạn story. Mỗi story có kích thước ~2–8 giờ.
- **Open questions / overflow:** xem `addendum.md`.

---

## Revision History

| Version | Date | Author | Changes |
|---------|------|--------|---------|
| 1.0 | 2026-11-28 | Claude (bmad-prd) | Bản đầu, chuyển từ thuyết minh 16/11/2026; thêm NFR-011…NFR-015 (Enterprise), FR-019…FR-024 (COULD) |
