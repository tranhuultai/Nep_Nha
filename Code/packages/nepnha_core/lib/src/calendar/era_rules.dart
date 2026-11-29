import '../models/dates.dart';

/// Kết quả chọn lịch cho một ngày: [tzs] có 1 phần tử = lịch dùng; 2 phần tử = hỏi gia đình, thứ tự [utc7, utc8].
final class EraRuling {
  const EraRuling(this.tzs, {required this.verified});

  final List<CalendarTz> tzs;

  /// Chỉ true từ 1/1/1976 (AC #5); trước đó chưa có lịch tham chiếu độc lập.
  final bool verified;
}

/// Bảng 2.3 thuyết minh: chọn múi giờ lịch âm theo thời kỳ và miền.
abstract final class EraRules {
  static const _u7 = [CalendarTz.utc7];
  static const _u8 = [CalendarTz.utc8];
  static const _ask = [CalendarTz.utc7, CalendarTz.utc8];

  /// [region] null = chưa rõ miền.
  static EraRuling rulingFor(SolarDate date, Region? region) {
    if (date.compareTo(const SolarDate(1976, 1, 1)) >= 0) {
      return const EraRuling(_u7, verified: true);
    }
    final List<CalendarTz> zones;
    if (date.compareTo(const SolarDate(1968, 1, 1)) < 0) {
      zones = _u8;
    } else if (date.compareTo(const SolarDate(1975, 4, 30)) < 0) {
      zones = switch (region) {
        Region.north => _u7,
        Region.south => _u8,
        null => _ask,
      };
    } else {
      // 30/4-31/12/1975: miền Nam còn hai cách tính; miền Bắc vẫn UTC+7.
      zones = region == Region.north ? _u7 : _ask;
    }
    return EraRuling(zones, verified: false);
  }
}
