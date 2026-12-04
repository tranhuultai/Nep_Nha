import 'package:nepnha_core/nepnha_core.dart';

import '../../today/ui/strings_vi.dart';

/// Chuỗi giao diện tiếng Việt của màn Lịch (ADR-007).
abstract final class CalendarStrings {
  static const title = 'Lịch';
  static const previous = 'Tháng trước';
  static const next = 'Tháng sau';
  static const weekdays = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
  static const eventsEmpty = 'Tháng này không có giỗ hay lễ tết';
  static const today = 'hôm nay';

  static String month(int y, int m) => 'Tháng $m/$y';

  /// Ngày âm trong ô: "{d}", riêng mùng 1 là "1/{m}" hoặc "1/{m} nhuận".
  static String lunarCell(LunarDate l) =>
      l.day != 1 ? '${l.day}' : '1/${l.month}${l.isLeap ? ' nhuận' : ''}';

  static String gio(String name) => 'Giỗ $name';
  static String tienThuong(String name) => 'Tiên thường $name';
  static String event(SolarDate d, String label) =>
      '${TodayStrings.dm(d)} · $label';

  /// Nhãn trợ năng của ô ngày.
  static String cellLabel(SolarDate d, LunarDate l, List<String> extra) => [
    TodayStrings.dmy(d),
    'âm lịch ${l.day}/${l.month}${l.isLeap ? ' nhuận' : ''}',
    ...extra,
  ].join(', ');
}
