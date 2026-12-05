import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/data/models/family_state.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';
import 'package:path_provider/path_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart' show Override;
import 'package:uuid/uuid.dart';

import 'app/app.dart';
import 'app/dependency_injection/bootstrap.dart';
import 'app/failure_messages.dart';
import 'app/strings_common_vi.dart';
import 'app/theme.dart';
import 'services/firebase_bootstrap.dart';

// Khởi tạo Firebase trước runApp để biết người đã đăng nhập ngay cả khi không có mạng.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initFirebase();
  Result<List<Override>> result;
  try {
    result = await bootstrap(
      dataDirectory: await getApplicationSupportDirectory(),
      newUuid: const Uuid().v4,
      // Chỉ debug nạp gia phả mẫu; release luôn bắt đầu từ gia đình trống.
      demoSeed: kDebugMode ? FamilyState(sampleFamily(), const []) : null,
    );
  } catch (e) {
    // Lỗi lấy thư mục dữ liệu/chuẩn bị trước bootstrap: hiện màn lỗi, không sập.
    result = Err<List<Override>>(Unknown(e));
  }
  runApp(buildRoot(result));
}

/// Gốc ứng dụng theo kết quả khởi tạo dữ liệu.
///
/// Ok: `ProviderScope` với đúng danh sách override của `bootstrap`.
/// Err: màn lỗi [BootstrapErrorApp]. Không bao giờ rơi về dữ liệu trong bộ nhớ.
Widget buildRoot(Result<List<Override>> bootstrapResult) =>
    switch (bootstrapResult) {
      Ok(:final value) => ProviderScope(
        overrides: value,
        child: const NepNhaApp(),
      ),
      Err(:final failure) => BootstrapErrorApp(failure: failure),
    };

/// Màn lỗi tối giản khi không mở được dữ liệu gia đình lúc khởi động.
///
/// Chỉ hiện thông điệp tiếng Việt từ [failureMessage]; không lộ chi tiết kỹ thuật.
class BootstrapErrorApp extends StatelessWidget {
  const BootstrapErrorApp({super.key, required this.failure});

  final NepNhaFailure failure;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: CommonStrings.appName,
      debugShowCheckedModeBanner: false,
      theme: buildNepNhaTheme(),
      darkTheme: buildNepNhaTheme(brightness: Brightness.dark),
      locale: const Locale('vi'),
      supportedLocales: const [Locale('vi')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Text(
                failureMessage(failure),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 20, height: 1.4),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
