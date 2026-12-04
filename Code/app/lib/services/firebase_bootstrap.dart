import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

// Cấu hình dự án thật truyền bằng --dart-define (không commit google-services.json).
const _apiKey = String.fromEnvironment('FIREBASE_API_KEY');
const _appId = String.fromEnvironment('FIREBASE_APP_ID');
const _senderId = String.fromEnvironment('FIREBASE_SENDER_ID');
const _projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');

/// Máy chạy Firebase Emulator Suite. Không truyền cấu hình dự án thật thì app chạy
/// dự án `demo-nepnha` trên emulator của laptop (10.0.2.2 là máy chủ nhìn từ trình giả lập Android).
/// shortcut: chỉ dùng cho demo trên trình giả lập; phát hành thật cần --dart-define của dự án dev/prod.
const firebaseEmulatorHost = String.fromEnvironment(
  'FIREBASE_EMULATOR_HOST',
  defaultValue: _apiKey == '' ? '10.0.2.2' : '',
);

bool _ready = false;

/// Khởi tạo Firebase một lần, trước runApp, để đọc được người đã đăng nhập khi
/// không có mạng (NFR-003). Lỗi thì trả false; phần không cần mạng vẫn chạy.
Future<bool> initFirebase() async {
  if (_ready) return true;
  try {
    await Firebase.initializeApp(
      options: FirebaseOptions(
        apiKey: _apiKey == '' ? 'demo-api-key' : _apiKey,
        appId: _appId == ''
            ? '1:000000000000:android:0000000000000000'
            : _appId,
        messagingSenderId: _senderId == '' ? '000000000000' : _senderId,
        projectId: _projectId == '' ? 'demo-nepnha' : _projectId,
      ),
    );
    if (firebaseEmulatorHost.isNotEmpty) {
      await FirebaseAuth.instance.useAuthEmulator(firebaseEmulatorHost, 9099);
      FirebaseFirestore.instance.useFirestoreEmulator(
        firebaseEmulatorHost,
        8080,
      );
    }
    _ready = true;
  } catch (_) {
    _ready = false;
  }
  return _ready;
}

bool get firebaseReady => _ready;
