import 'package:nepnha/presentation/auth/ui/strings_vi.dart';
import 'package:nepnha/services/backup_service.dart';
import 'package:nepnha_core/nepnha_core.dart';

/// Chuỗi màn Sao lưu (story 9.1, ADR-007).
abstract final class BackupStrings {
  static const title = 'Sao lưu và khôi phục';
  static const intro =
      'Sao lưu gia phả, ngày giỗ và nếp nhà lên tài khoản của bạn. '
      'Máy giữ 2 bản mới nhất.';
  static const noMedia =
      'Ảnh và ghi âm không có trong bản sao lưu. Để giữ cả ảnh, ghi âm, '
      'vào Hôm nay → Thêm → Xuất dữ liệu → Tệp .nepnha.';
  static const backupNow = 'Sao lưu ngay';
  static const backupDone = 'Đã sao lưu xong.';
  static const empty = 'Chưa có bản sao lưu nào trên tài khoản.';
  static const list = 'Các bản sao lưu';
  static const restore = 'Khôi phục';
  static const restoreTitle = 'Khôi phục bản này?';
  static const restoreBody =
      'Toàn bộ dữ liệu trên máy sẽ được thay bằng bản sao lưu. '
      'Ảnh, ghi âm trên máy không đổi.';
  static const restoreConfirm = 'Thay dữ liệu';
  static const restoreDone = 'Đã khôi phục dữ liệu.';
  static const cancel = 'Hủy';
  static const retry = 'Thử lại';
  static const needNetwork =
      'Cần có mạng để sao lưu, khôi phục. Hãy kết nối mạng rồi thử lại.';

  static String item(BackupInfo b) {
    final t = b.createdAt.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    final kb = (b.sizeBytes / 1024).ceil();
    return '${two(t.day)}/${two(t.month)}/${t.year} ${two(t.hour)}:${two(t.minute)} · $kb KB';
  }
}

/// Lỗi mạng ghi "cần mạng" (TC21), lỗi khác dùng thông điệp chung.
String backupMessage(NepNhaFailure f) => switch (f) {
  NetworkUnavailable() => BackupStrings.needNetwork,
  _ => authMessage(f),
};
