# Phát hành Nếp Nhà (story 10.1)

Quyết định zero budget (06/12/2026): phát hành **APK ký sẵn qua GitHub Releases**, không dùng Google Play. Việc cần quyền chủ repo nằm ở [owner-checklist.md](owner-checklist.md); mục nào chưa tick ở đó thì **chưa làm**.

## Đã có trong repo (mã và tài liệu)

| Việc | Ở đâu |
|---|---|
| Ký bản release bằng khóa đọc từ biến môi trường | `Code/app/android/app/build.gradle.kts` (khối `signingConfigs`) |
| CI dựng APK debug, kiểm targetSdk 36 và `vn.nepnha.app` | `.github/workflows/ci.yml` (job `apk`) |
| Tag `v1.0.N` → APK ký, SHA-256, Release nháp | `.github/workflows/release.yml` (job `apk`) |
| Trang chính sách, xóa tài khoản | `Code/site/privacy.html`, `Code/site/delete-account.html` |
| Hồ sơ cửa hàng (soạn cho Google Play, hiện không dùng) | `Code/docs/release/store-listing.md` |

Các workflow trên **chưa được chạy** khi viết tài liệu này. Chạy xanh lần đầu mới là bằng chứng.

## Chưa làm (cần chủ repo hoặc chủ dự án)

| Việc còn lại | Vì sao chưa làm |
|---|---|
| Tạo khóa ký, tạo environment `release`, secrets, ruleset tag, branch protection | Cài đặt repo, chỉ chủ repo làm được. Xem [owner-checklist.md](owner-checklist.md). |
| Tạo dự án Firebase thật (9.2 AC4) | Chưa có. Thiếu secret `FIREBASE_*` thì `release.yml` dừng, không dựng APK. Bản demo dựng trên máy (`flutter build apk --debug`), nối vào Emulator `10.0.2.2`. |
| Bật GitHub Pages, email liên hệ thật cho trang chính sách | Xem mục (b), (c) trong owner-checklist. |
| Google Play (1.5 AC1, 10.1 AC2-AC4) | Ngoài phạm vi theo quyết định zero budget. |

## Biến môi trường ký bản

| Biến | Nội dung |
|---|---|
| `NEPNHA_UPLOAD_STORE_FILE` | Đường dẫn tệp `.jks` |
| `NEPNHA_UPLOAD_STORE_PASSWORD` | Mật khẩu kho khóa |
| `NEPNHA_UPLOAD_KEY_ALIAS` | Bí danh khóa |
| `NEPNHA_UPLOAD_KEY_PASSWORD` | Mật khẩu khóa |

- Thiếu một biến thì bản release ký bằng khóa debug. Máy dev và CI vẫn build được. `release.yml` kiểm và **từ chối** APK ký bằng khóa debug.
- **Không bao giờ commit** `.jks`, `.keystore` hay `key.properties`; `.gitignore` đã chặn các tệp này.

### Tạo khóa ký (một lần, trên máy chủ dự án; việc của chủ dự án)

```sh
keytool -genkeypair -keystore nepnha-upload.jks -alias upload -keyalg RSA -keysize 2048 -validity 10000
```

> **Cảnh báo giữ keystore.** Khi không có Google Play App Signing, tệp `.jks` này chính là khóa ký của ứng dụng. Android chỉ cho cập nhật APK nếu cùng khóa ký. **Mất hoặc đổi khóa = người dùng phải gỡ cài đặt rồi cài lại, và mất dữ liệu cục bộ chưa sao lưu.** Giữ ít nhất hai bản sao ở hai nơi an toàn, ngoài repo, cùng mật khẩu và bí danh. Không gửi qua chat hay email.

### Ký thử trên máy

```sh
cd Code/app
NEPNHA_UPLOAD_STORE_FILE=/đường/dẫn/nepnha-upload.jks \
NEPNHA_UPLOAD_STORE_PASSWORD=... NEPNHA_UPLOAD_KEY_ALIAS=upload NEPNHA_UPLOAD_KEY_PASSWORD=... \
flutter build apk --release --build-name=1.0.1 --build-number=2
apksigner verify --print-certs build/app/outputs/flutter-apk/app-release.apk   # không được là "CN=Android Debug"
```

`apksigner` nằm trong `<Android SDK>/build-tools/<bản mới nhất>/`.

## GitHub Secrets cho `release.yml`

| Secret | Nội dung |
|---|---|
| `NEPNHA_UPLOAD_STORE_BASE64` | `base64 -w0 nepnha-upload.jks` |
| `NEPNHA_UPLOAD_STORE_PASSWORD` | Mật khẩu kho khóa |
| `NEPNHA_UPLOAD_KEY_ALIAS` | Bí danh khóa |
| `NEPNHA_UPLOAD_KEY_PASSWORD` | Mật khẩu khóa |
| `FIREBASE_API_KEY`, `FIREBASE_APP_ID`, `FIREBASE_SENDER_ID`, `FIREBASE_PROJECT_ID` | Cấu hình dự án Firebase thật. Bắt buộc: thiếu một secret, hoặc `FIREBASE_PROJECT_ID` là `demo-nepnha`, thì `release.yml` dừng. |

### Bảo vệ khóa ký (việc của chủ repo)

Workflow chạy theo bản `release.yml` nằm ở commit được gắn tag. Nếu secret để ở mức repo, ai đẩy được một tag `v1.0.*` cũng đọc được khóa. Vì vậy secret chỉ để ở **Environment secrets** của environment `release` (có người duyệt), cùng ruleset khóa tag `v1.0.*`. Các bước cụ thể và tick-box: [owner-checklist.md](owner-checklist.md), mục (a).

Job `apk` khai báo `environment: release`, nên mỗi lần chạy phải chờ người duyệt bấm **Approve** rồi mới đọc được secret.

### Trước khi bấm Approve

Người duyệt environment `release` là chốt chặn cuối trước khi secret được đọc. Trước khi bấm **Approve**:

1. Mở commit của tag (trang Actions > lượt chạy > commit SHA) và xác nhận commit **nằm trên `main`** (trang commit hiện nhãn `main`, hoặc `git branch -r --contains <sha>`).
2. Xác nhận `.github/workflows/release.yml` tại đúng commit đó là bản đã review (so với `main`; không có thay đổi lạ về `env`, `run`, nơi gửi dữ liệu ra ngoài).
3. Không khớp thì **Reject**, không duyệt.

`release.yml` cũng tự kiểm commit nằm trên `main`, nhưng kiểm này chạy bằng chính tệp ở commit được gắn tag nên không thay được bước duyệt bằng mắt.

### Giới hạn của bằng chứng

- CI job `apk` dựng **debug**. Tiêu chí "release build targetSdk 36" (1.1 AC1) chỉ được chứng minh ở **lần chạy `release.yml` đầu tiên** (bước kiểm `aapt`). Tùy chọn chưa bật: thêm vào CI một bước `flutter build apk --release` không ký rồi `aapt dump badging`.
- SHA-256 chỉ chứng minh tệp nguyên vẹn so với tệp `.sha256` đi kèm. Nguồn đáng tin là trang **Releases của repo chủ**; tệp tải từ nơi khác thì không có gì bảo đảm.
- Các lần chạy `release.yml` cùng một tag được xếp hàng (`concurrency`), không chạy song song và không tự hủy.

## Ra một bản

1. Main xanh CI (`ci / core`, `ci / app`, nên có cả `ci / apk`), mọi PR của bản đã merge.
2. Chủ dự án gắn tag trên commit của `main` và đẩy lên (agent không làm bước này):

   ```sh
   git tag v1.0.N
   git push origin v1.0.N
   ```

3. `release.yml` bắt đầu và **chờ người duyệt** của environment `release` bấm Approve.
4. Sau khi duyệt, workflow:
   - kiểm tag có dạng `v1.0.N`, commit nằm trên `main`, tag chưa có Release (nếu có thì lỗi);
   - kiểm các secret Firebase thật, chạy `flutter test`;
   - giải mã khóa ký ngay trước bước dựng (sau test) và xóa khỏi máy chạy khi xong;
   - dựng APK với `versionName = 1.0.N`, `versionCode = 100 + số lần chạy` (luôn tăng, kể cả khi gắn lại tag);
   - kiểm chữ ký bằng `apksigner verify --print-certs` (không phải khóa debug), `targetSdk` 36 và `vn.nepnha.app` bằng `aapt`;
   - tính SHA-256 và tự kiểm bằng `sha256sum -c`;
   - đưa APK và tệp `.sha256` lên **Artifacts** và tạo **GitHub Release bản nháp** (không công bố).
5. Chủ dự án mở **Releases**, kiểm bản nháp (tệp, SHA-256, ghi chú), rồi bấm **Publish release**. Chưa bấm thì người dùng chưa tải được.

## Hướng dẫn người dùng cài và cập nhật APK

1. Mở trang **Releases** của repo, tải `nepnha-<bản>-<mã>.apk` và `nepnha-<bản>-<mã>.apk.sha256` về cùng thư mục.
2. Kiểm SHA-256: chuỗi trong tệp `.sha256` phải khớp tệp APK.
   - Linux/macOS: `sha256sum -c nepnha-<bản>-<mã>.apk.sha256`
   - Windows (PowerShell): `Get-FileHash nepnha-<bản>-<mã>.apk -Algorithm SHA256`, so với chuỗi trong tệp `.sha256`.
   - Không khớp thì **không cài**.
3. Trên điện thoại, mở APK, cho phép "Cài ứng dụng không rõ nguồn" cho trình duyệt hoặc trình quản lý tệp khi được hỏi, rồi cài.
4. **Cập nhật**: tải APK bản mới và cài đè. Dữ liệu được giữ nếu cùng khóa ký và `versionCode` cao hơn. Android sẽ từ chối nếu khóa ký khác; khi đó phải gỡ cài đặt (mất dữ liệu cục bộ chưa sao lưu), nên hãy dùng **Sao lưu của tôi** trước.
5. Bản không cài qua cửa hàng nên không tự cập nhật; cần tự tải bản mới.

## Nhịp cập nhật và sửa lỗi (10.1 AC5)

- **Mỗi tuần một bản**, gắn tag vào thứ Sáu nếu main có thay đổi. Ghi thay đổi ở phần mô tả Release.
- **Lỗi mức chặn** (mất dữ liệu, không mở được app, sai ngày giỗ, nhắc sai ngày) sửa trong **≤ 48 giờ** kể từ khi nhận báo:
  1. mở issue có nhãn `blocker`;
  2. nhánh `fix/<mô tả>`, kèm test tái hiện lỗi;
  3. PR, review, merge;
  4. gắn tag bản vá `v1.0.N+1` ngay, không chờ bản tuần.
- Lỗi khác vào bản tuần kế tiếp.

## GitHub Pages cho `Code/site`

Workflow `.github/workflows/pages.yml` đăng thư mục `Code/site` lên Pages, chạy khi `Code/site/**` trên `main` đổi hoặc chạy tay. Việc bật Pages và kiểm đường dẫn là việc của chủ repo: xem [owner-checklist.md](owner-checklist.md), mục (b). Trang chính sách còn thiếu email liên hệ thật: mục (c).
