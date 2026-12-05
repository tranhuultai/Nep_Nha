# Firebase của Nếp Nhà

Chưa có dự án Firebase thật. Khi demo, app dùng Firebase Emulator với dự án `demo-nepnha` (không cần tài khoản Google, không tốn phí).

## Chạy demo trên laptop

1. Cần Node 20 trở lên và Java 21.
2. Mở Emulator (giữ cửa sổ này mở suốt buổi demo):

   ```sh
   cd Code/firebase
   npm ci
   npm run emulators
   ```

   Giao diện xem dữ liệu: http://127.0.0.1:4000 (Authentication, Firestore).
3. Chạy app trên trình giả lập Android: `cd Code/app && flutter run`. App tự nối tới `10.0.2.2:9099` (Auth) và `10.0.2.2:8080` (Firestore).
4. Thư xác minh, thư đặt lại mật khẩu không gửi thật. Mở http://127.0.0.1:4000/auth hoặc lấy liên kết ở
   `http://127.0.0.1:9099/emulator/v1/projects/demo-nepnha/oobCodes` rồi mở liên kết đó trong trình duyệt.
   Đặt lại mật khẩu: thêm `&newPassword=<mật khẩu mới>` vào cuối liên kết.

Tắt Emulator thì mọi tài khoản, bản sao lưu bị xóa.

## Test luật Firestore (story 9.2, TC05)

```sh
npm test
```

## Khi có dự án thật

Chạy app với `--dart-define=FIREBASE_API_KEY=… --dart-define=FIREBASE_APP_ID=… --dart-define=FIREBASE_SENDER_ID=… --dart-define=FIREBASE_PROJECT_ID=…`.
Triển khai luật (`firebase deploy --only firestore:rules`) do người giữ dự án làm.
