# Nếp Nhà

Ứng dụng Android giúp gia đình Việt giữ nếp nhà: gia phả nhiều đời, ngày giỗ âm lịch tính đúng lịch của từng thời kỳ, cách xưng hô theo miền, hỏi đáp phong tục có nguồn dẫn, văn khấn điền sẵn, ghi âm chuyện đời của ông bà, sao lưu và xuất sổ cho họ hàng. Ứng dụng không xem ngày tốt xấu, không bói toán.

Đồ án thực tế của hai thành viên: **TV1** Trần Hữu Tài ([@tranhuultai](https://github.com/tranhuultai)) phụ trách lõi nghiệp vụ, nội dung và kiểm thử nghiệm thu; **TV2** Huỳnh Văn Tại ([@hvt426](https://github.com/hvt426)) phụ trách ứng dụng Flutter, dữ liệu, sao lưu, CI/CD và phát hành.

## Cấu trúc repo

```text
.
├── Code/                       monorepo của dự án
│   ├── packages/nepnha_core/   lõi Dart thuần: lịch âm, giỗ, gia phả, xưng hô, hỏi đáp, văn khấn, xuất sổ
│   ├── tools/                  công cụ dựng content.db từ YAML, kiểm định dạng và cổng phát hành
│   ├── content/                thẻ phong tục, mẫu văn khấn, nguồn, câu gợi ý ghi âm (người soạn)
│   ├── app/                    ứng dụng Flutter: app shell, router, theme, dữ liệu, dịch vụ, màn hình
│   ├── firebase/               luật Firestore, cấu hình và test trên Firebase Emulator
│   ├── site/                   trang chính sách quyền riêng tư, xóa tài khoản (GitHub Pages)
│   ├── docs/                   tài liệu module (core-*, app-*), phát hành, kiểm thử
│   └── bmad-output/            kế hoạch: PRD, kiến trúc (ADR-001…018), epics, 51 story, decision-log
├── .claude/                    agent Claude Code của TV1 (tv1-*) và TV2 (tv2-*), guard, audit
├── .github/                    CI (ci.yml, core.yml, content.yml, firestore-rules.yml), release.yml, CODEOWNERS, mẫu PR
├── Doc/  Slides/  Extra/       tài liệu nộp giảng viên, slide, tài liệu phụ
└── requirements.txt            yêu cầu môi trường
```

## Yêu cầu môi trường

| Công cụ | Phiên bản | Ghi chú |
| --- | --- | --- |
| Flutter (kèm Dart) | 3.50.1 (Dart 3.14.0) | bắt buộc |
| Python | ≥ 3.9 | guard và audit của agent, chỉ dùng thư viện chuẩn |
| Git | ≥ 2.40 | bắt buộc |
| GitHub CLI (`gh`) | bản mới | tùy chọn, để mở PR |
| Android SDK Platform 37, JDK 17 | compileSdk 37, targetSdk 36, minSdk 24 | khi dựng `Code/app` |

SQLite không cần cài: gói `sqlite3` 3.x của `Code/tools` tự tải bản có FTS5. Chi tiết trong [requirements.txt](requirements.txt).

Trên Windows, nếu repo nằm trong thư mục OneDrive có chữ "Tài liệu", nên clone ra một đường dẫn không dấu (ví dụ `C:\dev\Nep_Nha`) để tránh lỗi đường dẫn Unicode.

## Bắt đầu nhanh

```bash
git clone https://github.com/tranhuultai/Nep_Nha.git
cd Nep_Nha/Code

# Lõi nghiệp vụ
cd packages/nepnha_core
dart pub get
dart test

# Công cụ nội dung
cd ../../tools
dart pub get
dart test

# Dựng lại cơ sở dữ liệu nội dung (app/assets/content.db)
cd ..
dart run tools/build_content_db.dart

# Ứng dụng (mã sinh *.g.dart không commit, phải sinh trước khi phân tích, test)
cd app
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter test
flutter run        # cần máy Android hoặc emulator
```

Chưa cần cấu hình Firebase để dựng app shell: plugin google-services chỉ bật khi có `Code/app/android/app/google-services.json` (story 1.4). Tệp này của riêng nhóm, không commit.

## Chạy trên trình giả lập (demo)

1. **Trình giả lập Android**: tạo một AVD (Android Studio, Device Manager; API 34 trở lên) rồi mở nó, hoặc chạy:

   ```bash
   emulator -avd <tên_avd>
   flutter devices          # phải thấy emulator-5554
   ```

2. **Firebase Emulator** (đăng nhập, sao lưu), giữ cửa sổ này mở suốt buổi demo:
   - cần Node 20 trở lên và Java 21;
   - chạy lệnh:

     ```bash
     cd Code/firebase
     npm ci
     npm run emulators       # Auth 9099, Firestore 8080, giao diện http://127.0.0.1:4000
     ```

3. **App**:
   - chạy lệnh:

     ```bash
     cd Code/app
     flutter run
     ```

   - Không truyền `--dart-define=FIREBASE_*` thì app dùng dự án `demo-nepnha` và tự nối tới `10.0.2.2` (máy chủ nhìn từ trình giả lập).
   - Thư xác minh, thư đặt lại mật khẩu không gửi thật; lấy liên kết ở giao diện Emulator. Chi tiết ở [Code/firebase/README.md](Code/firebase/README.md).

Bản debug nạp sẵn một gia đình mẫu hư cấu; bản release bắt đầu với gia phả trống.

## Kiểm tra trước khi mở PR

Trong `Code/packages/nepnha_core` và `Code/tools`:

```bash
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
dart test
```

Trong `Code/app` (sau bước sinh mã ở trên):

```bash
flutter analyze
flutter test
```

CI trên GitHub:

- `ci.yml`, chạy cho mọi PR, hai check bắt buộc: `ci / core` (định dạng, phân tích, test của `nepnha_core`, chặn import Flutter, Firebase, drift vào lõi) và `ci / app` (sinh mã, `flutter analyze`, `flutter test`).
- `core.yml`: các bước của lõi, chạy khi đổi `Code/packages/nepnha_core/**`; test lõi gồm bài quét 146.828 lượt đổi lịch.
- `content.yml`: định dạng, phân tích, test của `tools` và dựng lại `content.db`, chạy khi đổi nội dung, công cụ hoặc `lib/src/qa`.

## Phát hành

Đẩy tag `v1.0.N` thì `.github/workflows/release.yml` dựng AAB đã ký bằng khóa upload (lấy từ GitHub Secrets) và để ở mục Artifacts.

Bản demo chạy trên trình giả lập (APK debug, dùng Firebase Emulator, chưa phải bản phát hành): [GitHub Release `demo-2026-12-06`](https://github.com/tranhuultai/Nep_Nha/releases/tag/demo-2026-12-06). Cách chạy xem mục "Chạy trên trình giả lập (demo)" ở trên.

Phần còn lại ở [Code/docs/release/README.md](Code/docs/release/README.md):
- tạo khóa upload, các biến môi trường và secret;
- ký thử trên máy;
- nhịp cập nhật hằng tuần và sửa lỗi chặn trong 48 giờ;
- bật GitHub Pages: chọn Source là GitHub Actions, workflow `pages.yml` đăng `Code/site/` mỗi khi `main` đổi thư mục này.

Hồ sơ cửa hàng nằm ở [store-listing.md](Code/docs/release/store-listing.md).

## Soạn nội dung

Thẻ phong tục nằm ở `Code/content/cards/<chủ-đề>/`, mẫu văn khấn ở `Code/content/rituals/`, nguồn ở `Code/content/sources.yaml` (và `Code/content/sources/` nếu tách theo chủ đề); schema trong `Code/content/schema/`. Mỗi thẻ cần:

- câu trả lời viết bằng lời của nhóm, trích nguyên văn thì ngắn và đặt trong ngoặc kép;
- ít nhất 3 câu hỏi mẫu và ghi chú khác biệt vùng miền (tối thiểu Bắc, Nam);
- ít nhất 1 nguồn bậc A hoặc B kèm vị trí (trang hoặc điều);
- `reviewed_by` khác `author`.

Nội dung do người soạn, không dùng AI để soạn. Không có nội dung xem ngày tốt xấu, bói toán. Chạy `dart run tools/build_content_db.dart` để xem thẻ nào bị cổng phát hành loại và vì sao (thiếu nguồn, tự duyệt, còn `TODO(người soạn)`).

## Quy trình làm việc

- Mỗi story một nhánh `story/<id>-<slug>` tách từ `main`, một PR; thông điệp commit `<id>: <mô tả>`.
- PR điền theo mẫu `.github/pull_request_template.md` (AC, output kiểm thử thật, file ngoài phạm vi, kiểm bảo mật); `CODEOWNERS` tự mời người review theo thư mục.
- PR cần thành viên còn lại review và CI xanh trước khi merge.
- Phân công file theo ADR-008: lõi và nội dung thuộc TV1; app shell, dữ liệu, dịch vụ, Android, CI chung, phát hành thuộc TV2. Hợp đồng lõi (`models`, `ports`, `result`) chỉ đổi khi cả hai đồng ý.
- Agent Claude Code: mở phiên ở gốc repo; agent `tv1-*`, `tv2-*` chỉ ghi được trong phần việc của story đang mở (`.claude/<tv>/work/active-story.json`), guard chặn phần còn lại.

## Tài liệu

- Yêu cầu: [prd.md](Code/bmad-output/prd.md)
- Kiến trúc và ADR: [architecture.md](Code/bmad-output/architecture.md)
- Epics và story: [epics.md](Code/bmad-output/epics.md), [stories/](Code/bmad-output/stories/)
- Quyết định: [decision-log.md](Code/bmad-output/decision-log.md)
- Tiến độ: [sprint-status.yaml](Code/bmad-output/sprint-status.yaml)
- Module lõi (`core-*.md`) và app (`app-data.md`, `app-services.md`, `app-features.md`): [Code/docs/modules/](Code/docs/modules/)
- Phát hành: [Code/docs/release/](Code/docs/release/)
