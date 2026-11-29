import '../models/dates.dart';
import 'astro.dart';

/// Ngày dương (UTC+7 cố định) Mặt Trời đạt kinh độ [longitudeDeg] (bội của 15, 0..345).
/// Tính từ Xuân phân của [year]: kinh độ 285..345 rơi vào tháng 1-2 của năm sau.
SolarDate solarTermDate(int year, int longitudeDeg) {
  // Ước lượng từ 20/3 (Xuân phân); nghiệm nằm trong ±20 ngày.
  final guess = julianDayNumber(year, 3, 20) + longitudeDeg * 365.2422 / 360;
  // Độ lệch kinh độ so với mục tiêu, chuẩn hóa về [-180, 180).
  double off(double jd) =>
      (sunLongitudeDeg(jd) - longitudeDeg + 540) % 360 - 180;
  var lo = guess - 20, hi = guess + 20;
  for (var i = 0; i < 40; i++) {
    final mid = (lo + hi) / 2;
    if (off(mid) < 0) {
      lo = mid;
    } else {
      hi = mid;
    }
  }
  final (y, m, d) = civilFromJulianDayNumber((lo + 0.5 + 7 / 24).floor());
  return SolarDate(y, m, d);
}
