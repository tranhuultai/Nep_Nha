import 'package:nepnha_core/nepnha_core.dart';

import '../../family_rules/ui/strings_vi.dart';

/// Chuỗi giao diện tiếng Việt của màn Hôm nay (ADR-007).
abstract final class TodayStrings {
  static const title = 'Hôm nay';
  static const more = 'Thêm';
  static const menuReminders = 'Nhắc giỗ';
  static const menuKinship = 'Xưng hô';
  static const menuRitual = 'Văn khấn';
  static const menuExport = 'Xuất dữ liệu';
  static const menuAccount = 'Tài khoản, sao lưu';
  static const unknownName = 'Chưa rõ tên';
  static const addPerson = 'Thêm người';
  static const record = 'Ghi lời ông bà';
  static const openCalendar = 'Xem lịch';
  static const gioHeading = 'Giỗ sắp tới';
  static const gioEmpty = 'Chưa có ngày giỗ nào';
  static const holidayHeading = 'Lễ tết sắp tới';
  static const holidayEmpty = 'Chưa có lễ tết sắp tới';
  static const reviewHeading = 'Cần xem';
  static const reviewEmpty = 'Không có việc cần xem';
  static const notificationsOff = 'Thông báo đang tắt';
  static const notificationsOffHint =
      'Bật nhắc giỗ và tắt tối ưu pin cho Nếp Nhà để nhắc đến đúng giờ.';

  static const _weekdays = [
    'Thứ Hai',
    'Thứ Ba',
    'Thứ Tư',
    'Thứ Năm',
    'Thứ Sáu',
    'Thứ Bảy',
    'Chủ nhật',
  ];

  static String _two(int n) => n.toString().padLeft(2, '0');

  /// dd/MM/yyyy
  static String dmy(SolarDate d) => '${_two(d.day)}/${_two(d.month)}/${d.year}';

  /// dd/MM
  static String dm(SolarDate d) => '${_two(d.day)}/${_two(d.month)}';

  static String _leap(LunarDate l) => l.isLeap ? ' nhuận' : '';

  static String solar(SolarDate d) =>
      '${_weekdays[DateTime.utc(d.year, d.month, d.day).weekday - 1]}, ${dmy(d)}';
  static String lunar(LunarDate l) =>
      'Ngày ${l.day} tháng ${l.month}${_leap(l)} âm lịch';
  static String canChi(CanChi c) => 'Năm ${c.can} ${c.chi}';
  static String gio(String name) => 'Giỗ $name';
  static String gioDates(SolarDate s, LunarDate l, SolarDate? tienThuong) =>
      '${dmy(s)} · ${l.day}/${l.month}${_leap(l)} âm'
      '${tienThuong == null ? '' : ' · Tiên thường ${dm(tienThuong)}'}';
  static String confirmDate(String name) => 'Xác nhận ngày mất: $name';
  static String personInfo(String name) => 'Bổ sung thông tin: $name';
  static String familyRule(String name) => 'Chọn cách tính giỗ: $name';

  /// Nhãn lễ tết theo id của màn Nếp nhà; id lạ hiện nguyên id.
  static String holiday(String id) => FamilyRulesStrings.holidays
      .firstWhere((h) => h.$1 == id, orElse: () => (id, id))
      .$2;
}
