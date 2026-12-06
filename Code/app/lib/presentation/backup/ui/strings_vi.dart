import 'package:nepnha/services/restore_merge.dart';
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
      'Gia phả, ngày giỗ và nếp nhà trên máy sẽ được thay bằng bản sao lưu. '
      'Nên xuất tệp .nepnha trước để có thêm một bản dự phòng.';
  static String restoreKept(int recordings, int photos) =>
      'Ghi âm và ảnh đang có của những người trong bản sao lưu được giữ: '
      '$recordings ghi âm, $photos ảnh.';
  static String restoreAtRisk(int recordings, int photos) =>
      recordings == 0 && photos == 0
          ? 'Bản sao lưu chỉ chứa thông tin liên kết. Trên máy mới, tệp có thể thiếu.'
          : 'Chưa thể khôi phục vì sẽ mất liên kết của $recordings ghi âm và $photos ảnh. '
              'Dữ liệu trên máy vẫn được giữ. Bạn có thể xuất tệp .nepnha trước.';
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
  Unknown(cause: RestoreFileConflict()) =>
    'Chưa thể khôi phục vì có tệp trên máy chưa xác định được thuộc về ai.',
  NetworkUnavailable() => BackupStrings.needNetwork,
  _ => authMessage(f),
};
