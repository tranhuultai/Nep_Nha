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
| 9.2 AC4, Firebase thật | Tạo dự án Firebase thật | Chưa có. Không có secret `FIREBASE_*` thì AAB nối vào Emulator `10.0.2.2`, chỉ dùng để demo. |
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
| `FIREBASE_API_KEY`, `FIREBASE_APP_ID`, `FIREBASE_SENDER_ID`, `FIREBASE_PROJECT_ID` | Cấu hình dự án Firebase thật (tùy chọn khi còn demo) |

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

Settings → Pages → Source: **GitHub Actions**, hoặc Deploy from a branch.

Pages chỉ phục vụ được thư mục gốc hoặc `/docs` của nhánh, nên nếu dùng nhánh thì cần một workflow đẩy `Code/site` lên. Việc này đổi cấu hình repo công khai, nên chủ repo tự làm.

Sau khi bật, kiểm hai đường dẫn trong `store-listing.md` mở được.
