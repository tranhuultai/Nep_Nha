# Phát hành Nếp Nhà (story 10.1)

## Đã làm trong repo

| Việc | Ở đâu |
|---|---|
| Ký bản release bằng khóa upload đọc từ biến môi trường | `Code/app/android/app/build.gradle.kts` (khối `signingConfigs`) |
| Tag `v1.0.N` → dựng AAB đã ký, tải về ở Artifacts | `.github/workflows/release.yml` |
| Trang chính sách, xóa tài khoản | `Code/site/privacy.html`, `Code/site/delete-account.html` |
| Hồ sơ cửa hàng, khai báo An toàn dữ liệu | `Code/docs/release/store-listing.md` |

## Chưa làm (cần chủ dự án)

| AC | Việc còn lại | Vì sao chưa làm |
|---|---|---|
| 1.5 AC1 | Tài khoản Play Console | Cần trả phí và xác minh danh tính. |
| 9.2 AC4, Firebase thật | Tạo dự án Firebase thật | Chưa có. Thiếu secret `FIREBASE_*` thì `release.yml` dừng, không dựng AAB. Bản demo dựng trên máy (`flutter build apk --debug`), nối vào Emulator `10.0.2.2`. |
| 10.1 | Tạo environment `release` có người duyệt và luật bảo vệ tag `v1.0.*` | Cài đặt repo, chỉ chủ repo làm được (mục "Bảo vệ khóa ký" dưới đây). |
| 1.5 AC2, AC3 | Đăng `Code/site` lên một địa chỉ công khai; điền email hỗ trợ trên Play | Cần Play Console và chọn nơi đăng trang. |
| 10.1 AC2–AC4 | Kênh internal, closed testing, mời 20 người | Ngoài phạm vi theo quyết định 05/12 (demo bằng trình giả lập). |

## Biến môi trường ký bản

| Biến | Nội dung |
|---|---|
| `NEPNHA_UPLOAD_STORE_FILE` | Đường dẫn tệp `.jks` |
| `NEPNHA_UPLOAD_STORE_PASSWORD` | Mật khẩu kho khóa |
| `NEPNHA_UPLOAD_KEY_ALIAS` | Bí danh khóa |
| `NEPNHA_UPLOAD_KEY_PASSWORD` | Mật khẩu khóa |

- Thiếu một biến thì bản release ký bằng khóa debug. Máy dev và CI vẫn build được.
- **Không bao giờ commit** `.jks`, `.keystore` hay `key.properties`; `.gitignore` đã chặn các tệp này.

### Tạo khóa upload (một lần, trên máy của người phát hành)

```sh
keytool -genkeypair -keystore nepnha-upload.jks -alias upload -keyalg RSA -keysize 2048 -validity 10000
```

Cất tệp `.jks` và mật khẩu ở nơi an toàn, ngoài repo. Mất khóa upload thì phải xin Google đặt lại.

### Ký thử trên máy

```sh
cd Code/app
NEPNHA_UPLOAD_STORE_FILE=/đường/dẫn/nepnha-upload.jks \
NEPNHA_UPLOAD_STORE_PASSWORD=... NEPNHA_UPLOAD_KEY_ALIAS=upload NEPNHA_UPLOAD_KEY_PASSWORD=... \
flutter build appbundle --release --build-name=1.0.1 --build-number=2
keytool -printcert -jarfile build/app/outputs/bundle/release/app-release.aab   # Owner phải là khóa upload, không phải "Android Debug"
```

## GitHub Secrets cho `release.yml`

| Secret | Nội dung |
|---|---|
| `NEPNHA_UPLOAD_STORE_BASE64` | `base64 -w0 nepnha-upload.jks` |
| `NEPNHA_UPLOAD_STORE_PASSWORD` | Mật khẩu kho khóa |
| `NEPNHA_UPLOAD_KEY_ALIAS` | Bí danh khóa |
| `NEPNHA_UPLOAD_KEY_PASSWORD` | Mật khẩu khóa |
| `FIREBASE_API_KEY`, `FIREBASE_APP_ID`, `FIREBASE_SENDER_ID`, `FIREBASE_PROJECT_ID` | Cấu hình dự án Firebase thật. Bắt buộc: thiếu một secret, hoặc `FIREBASE_PROJECT_ID` là `demo-nepnha`, thì `release.yml` dừng. |

### Bảo vệ khóa ký

Workflow chạy theo bản `release.yml` nằm ở commit được gắn tag. Nếu secret để ở mức repo, ai đẩy được một tag `v1.0.*` cũng đọc được khóa upload. Vì vậy:

1. **Settings > Environments > New environment** tên `release`. Bật **Required reviewers** (chủ dự án) và tắt **Allow administrators to bypass**. Ở **Deployment branches and tags** chọn **Selected branches and tags**, thêm luật tag `v1.0.*`.
2. Tạo 8 secret trong bảng trên ở mục **Environment secrets** của `release`, không tạo ở mức repo.
3. **Settings > Rules > Rulesets > New tag ruleset**: nhắm `v1.0.*`, bật **Restrict creations**, **Restrict updates** và **Restrict deletions**. Chỉ chủ dự án nằm trong **Bypass list**.

Job `aab` khai báo `environment: release`, nên mỗi lần chạy phải chờ người duyệt bấm **Approve** rồi mới đọc được secret.

## Ra một bản

1. Main xanh CI, mọi PR của bản đã merge.
2. Gắn tag và đẩy lên:

   ```sh
   git tag v1.0.N
   git push origin v1.0.N
   ```

3. `release.yml` chạy:
   - kiểm tag có dạng `v1.0.N`;
   - chạy `flutter test`;
   - dựng AAB với `versionName = 1.0.N`, `versionCode = 100 + số lần chạy`;
   - kiểm chữ ký không phải khóa debug;
   - tải AAB lên mục **Artifacts** của lần chạy.

   `versionCode` luôn tăng, kể cả khi gắn lại tag.
4. Tải `nepnha-1.0.N-<code>` về, rồi đưa lên Play Console bằng tay (internal → closed testing).

## Nhịp cập nhật và sửa lỗi (10.1 AC5)

- **Mỗi tuần một bản**, gắn tag vào thứ Sáu nếu main có thay đổi. Ghi thay đổi ở phần mô tả release trên Play.
- **Lỗi mức chặn** (mất dữ liệu, không mở được app, sai ngày giỗ, nhắc sai ngày) sửa trong **≤ 48 giờ** kể từ khi nhận báo:
  1. mở issue có nhãn `blocker`;
  2. nhánh `fix/<mô tả>`, kèm test tái hiện lỗi;
  3. PR, review, merge;
  4. gắn tag bản vá `v1.0.N+1` ngay, không chờ bản tuần.
- Lỗi khác vào bản tuần kế tiếp.

## Bật GitHub Pages cho `Code/site`

Workflow `.github/workflows/pages.yml` đăng thư mục `Code/site` lên Pages. Nó chạy khi `Code/site/**` trên `main` đổi, hoặc chạy tay ở **Actions > pages > Run workflow**.

Cần chủ repo bật một lần: **Settings > Pages > Build and deployment > Source: GitHub Actions**. Bật xong, chạy tay workflow `pages` một lần.

Sau khi bật, kiểm hai đường dẫn trong `store-listing.md` mở được.
