# Việc của chủ repo (chưa làm, tick khi xong)

Mọi mục dưới đây cần quyền chủ repo hoặc quyết định của chủ dự án. Agent không làm và không tick thay. Bối cảnh: [README.md](README.md).

## (a) Bảo vệ repo và khóa ký

### Branch protection cho `main` (Settings > Branches, hoặc Rules > Rulesets)

- [ ] Require a pull request before merging, **1 approval**.
- [ ] Require review from Code Owners (dùng `.github/CODEOWNERS`).
- [ ] Require status checks: `ci / core`, `ci / app`.
- [ ] Sau lần chạy CI đầu: mở một PR/commit, vào Checks và **đọc tên check thật** (kỳ vọng `ci / core`, `ci / app`, `ci / apk`). Tên trong ô tìm "status checks" phải khớp đúng từng ký tự; nếu khác (vd. chỉ `core`), dùng tên thật hiển thị.
- [ ] (Tùy chọn) thêm `ci / apk` **sau khi** job này chạy xanh ít nhất một lần trên `main`; thêm sớm thì PR có thể treo vì chưa thấy check.
- [ ] Require branches to be up to date before merging (nếu muốn).
- [ ] Không cho bypass (tắt "Allow bypass", bật "Do not allow bypassing the above settings" / không đưa ai vào bypass list).
- [ ] Chặn force-push và chặn xóa nhánh `main`.

### Ruleset tag `v1.0.*` (Settings > Rules > Rulesets > New tag ruleset)

- [ ] Target: tag khớp `v1.0.*`.
- [ ] Bật Restrict creations, Restrict updates, Restrict deletions.
- [ ] Bypass list chỉ có chủ dự án.

### Environment `release` (Settings > Environments > New environment)

- [ ] Tên đúng `release`.
- [ ] Bật **Required reviewers** (chủ dự án), tắt "Allow administrators to bypass" nếu có.
- [ ] Deployment branches and tags: Selected branches and tags, thêm tag `v1.0.*`.
- [ ] Tạo khóa ký bằng `keytool` trên máy chủ dự án (lệnh trong [README.md](README.md)), cất `.jks` và mật khẩu ở **hai** nơi an toàn ngoài repo. Đổi hoặc mất khóa = người dùng phải gỡ cài đặt.
- [ ] Environment secrets (chỉ tên, không ghi giá trị vào đâu trong repo):
  - [ ] `NEPNHA_UPLOAD_STORE_BASE64`
  - [ ] `NEPNHA_UPLOAD_STORE_PASSWORD`
  - [ ] `NEPNHA_UPLOAD_KEY_ALIAS`
  - [ ] `NEPNHA_UPLOAD_KEY_PASSWORD`
  - [ ] `FIREBASE_API_KEY`
  - [ ] `FIREBASE_APP_ID`
  - [ ] `FIREBASE_SENDER_ID`
  - [ ] `FIREBASE_PROJECT_ID` (không được là `demo-nepnha`)
- [ ] Không tạo các secret trên ở mức repo.

### Trước khi bấm Approve (mỗi lần phát hành)

- [ ] Mở commit của tag trong lượt chạy `release`; xác nhận commit **nằm trên `main`**.
- [ ] Xác nhận `.github/workflows/release.yml` ở commit đó đúng bản đã review (không có thay đổi lạ).
- [ ] Không khớp thì Reject.

### Giới hạn bằng chứng (đọc để khỏi tin quá)

- [ ] Hiểu rằng CI `apk` dựng debug: AC1 "release build targetSdk 36" chỉ được chứng minh ở lần chạy `release.yml` đầu. Sau lần đó, kiểm log bước "Kiểm chữ ký, targetSdk 36, applicationId".
- [ ] (Tùy chọn, chưa bật) thêm vào CI bước `flutter build apk --release` không ký + `aapt dump badging`.
- [ ] Nhớ: SHA-256 chỉ chứng minh tệp nguyên vẹn; nguồn tin cậy là trang Releases của repo chủ.

### (Tùy chọn) Ghim action

- [ ] Các `uses:` đang theo tag (`@v4`, `@v5`, `@v2`), tag có thể bị trỏ lại. Cách giảm rủi ro: ghim theo SHA commit đầy đủ (kèm chú thích phiên bản) và/hoặc bật Dependabot cho `github-actions` (`.github/dependabot.yml`). Việc này cần tra SHA trực tuyến nên chưa làm; làm qua PR riêng.

## (b) Bật GitHub Pages cho `Code/site`

- [ ] Settings > Pages > Build and deployment > **Source: GitHub Actions**.
- [ ] Actions > `pages` > Run workflow (`workflow_dispatch`) trên `main`.
- [ ] Mở được `https://tranhuultai.github.io/Nep_Nha/privacy.html`.
- [ ] Mở được `https://tranhuultai.github.io/Nep_Nha/delete-account.html`.
- [ ] Đừng công khai hai trang trước khi xong mục (c).

## (c) BLOCKER: email liên hệ thật cho trang chính sách

Hiện trạng đã đọc trong `Code/site/*.html`: **không có địa chỉ email nào, cũng không có placeholder**.

- `Code/site/privacy.html` dòng 56: "khi Nếp Nhà đã lên Google Play, gửi email tới địa chỉ liên hệ của nhà phát triển ghi trên trang của ứng dụng (hiện chưa có, vì ứng dụng chưa phát hành)".
- `Code/site/delete-account.html` dòng 35: "Khi đã phát hành, bạn gửi email tới địa chỉ liên hệ của nhà phát triển ghi trên trang Nếp Nhà ở Google Play".

Vì không phát hành qua Google Play, cả hai câu trỏ tới một nơi không tồn tại. Người dùng không có cách liên hệ hay yêu cầu xóa tài khoản.

- [ ] Chủ dự án quyết định và cung cấp **một email liên hệ thật** (hộp thư riêng cho dự án, không đăng thư cá nhân nếu không muốn). Không ai được tự đặt địa chỉ thay.
- [ ] Sửa hai trang trên cho trỏ vào email đó và bỏ nội dung nhắc Google Play (làm qua PR riêng, có review; ngoài phạm vi tệp này).
- [ ] Chỉ sau đó mới công khai Pages và Release.

## (d) Dự án Firebase Spark và luật Firestore (liên kết 9.2 AC4, đang BLOCKED)

- [ ] Tạo dự án Firebase gói Spark (miễn phí) trên console.firebase.google.com bằng tài khoản chủ dự án.
- [ ] Bật Authentication (Email/Password) và tạo cơ sở dữ liệu Firestore.
- [ ] Đăng ký ứng dụng Android `vn.nepnha.app`; lấy các giá trị cho secret `FIREBASE_*` ở mục (a) (API key, App ID, Sender ID, Project ID).
- [ ] Triển khai luật Firestore từ `Code/firebase/firestore.rules` (chủ dự án tự chạy, ví dụ `firebase deploy --only firestore:rules --project <id>`; agent không chạy lệnh deploy).
- [ ] Kiểm lại luật đã triển khai khớp tệp trong repo, rồi báo để mở khóa 9.2 AC4.
- [ ] Spark có hạn mức miễn phí; xem lại trước khi mời nhiều người dùng.
