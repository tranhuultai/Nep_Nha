import 'package:nepnha_core/nepnha_core.dart';

import '../../today/ui/strings_vi.dart';

/// Chuỗi giao diện tiếng Việt của màn Nhắc giỗ (story 3.3, ADR-007).
abstract final class RemindersStrings {
  static const title = 'Nhắc giỗ';
  static const on = 'Nhắc đang bật';
  static String onDetail(int hour) =>
      'Nhắc trước 7, 3, 1 ngày và đúng ngày, lúc ${hour.toString().padLeft(2, '0')}:00.';
  static const off = 'Thông báo đang tắt';
  static const offDetail =
      'Bật thông báo để được nhắc trước ngày giỗ và lễ tết.';
  static const enable = 'Bật nhắc';
  static const denied =
      'Chưa được phép gửi thông báo. Mở Cài đặt → Ứng dụng → Nếp Nhà → Thông báo để bật.';
  static const battery =
      'Để nhắc đến đúng giờ: mở Cài đặt → Ứng dụng → Nếp Nhà → Pin, chọn '
      '"Không hạn chế" (tắt tối ưu pin).';
  static const gioHeading = 'Giỗ sắp tới';
  static const gioEmpty = 'Chưa có ngày giỗ nào';
  static const addToCalendar = 'Thêm vào lịch';
  static const invite = 'Gửi lời mời';
  static const inviteTitle = 'Lời mời giỗ';
  static const place = 'Nơi làm giỗ';
  static const placeRequired = 'Cần nhập nơi làm giỗ';
  static const inviteName = 'Người được giỗ';
  static const nameRequired = 'Cần nhập tên người được giỗ';
  static const send = 'Gửi';
  static const cancel = 'Hủy';

  static String _leap(LunarDate l) => l.isLeap ? ' nhuận' : '';
  static String lunar(LunarDate l) =>
      'ngày ${l.day} tháng ${l.month}${_leap(l)} âm lịch';

  static String gioEvent(String name) => TodayStrings.gio(name);

  /// Nội dung thông báo theo số ngày còn lại.
  static String notifyBody(
    int offsetDays,
    SolarDate date,
    LunarDate lunarDate,
  ) {
    final when = offsetDays == 0 ? 'Hôm nay' : 'Còn $offsetDays ngày';
    return '$when: ${TodayStrings.solar(date)}, ${lunar(lunarDate)}.';
  }

  /// Nội dung sự kiện lịch.
  static String icsDescription(LunarDate l) =>
      'Ngày giỗ ${lunar(l)}. Tạo từ Nếp Nhà.';

  /// Lời mời giỗ (AC5): ngày dương, ngày âm, người được giỗ, nơi.
  static String inviteText({
    required String name,
    required SolarDate solar,
    required LunarDate lunarDate,
    required String place,
  }) =>
      'Kính mời cả nhà về dự giỗ $name vào ${TodayStrings.solar(solar)} '
      '(tức ${lunar(lunarDate)}) tại $place. '
      'Mong cả nhà thu xếp về đông đủ.';
}
