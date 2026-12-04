import '../models/dates.dart';
import '../result/failures.dart';
import '../result/result.dart';
import 'era_rules.dart';
import 'lunar_converter.dart';

/// Kết quả đổi ngày mất (story 2.3).
final class ConversionOutcome {
  const ConversionOutcome(
    this.options, {
    this.needsFamilyChoice = false,
    this.verified = false,
    this.estimated = false,
  });

  final List<ConversionOption> options;

  /// true khi có từ 2 phương án khác nhau: hỏi gia đình, không tự chọn (BR-02).
  final bool needsFamilyChoice;
  final bool verified;

  /// true khi chỉ biết năm: không có phương án.
  final bool estimated;
}

/// Đúng một trong [solar], [lunar], [year] khác null (sai thì ném [ArgumentError], lỗi lập trình).
Result<ConversionOutcome> convertDeathDate({
  SolarDate? solar,
  LunarDate? lunar,
  int? year,
  Region? region,
}) {
  if ([solar, lunar, year].where((e) => e != null).length != 1) {
    throw ArgumentError('Cần đúng một trong solar, lunar, year');
  }
  if (year != null) return const Ok(ConversionOutcome([], estimated: true));
  if (solar != null) return _fromSolar(solar, region);
  return _fromLunar(lunar!, region);
}

Result<ConversionOutcome> _fromSolar(SolarDate d, Region? region) {
  if (d.year < 1900 || d.year > 2100) {
    return const Err(
      InvalidLunarDate(InvalidLunarDateReason.outOfSupportedRange),
    );
  }
  final ruling = EraRules.rulingFor(d, region);
  final options = <ConversionOption>[];
  for (final tz in ruling.tzs) {
    final l = toLunar(d, tz);
    // Hai lịch ra cùng ngày âm thì chỉ giữ một phương án.
    if (options.every((o) => o.lunarDate != l)) {
      options.add(ConversionOption(tz, l));
    }
  }
  return Ok(
    ConversionOutcome(
      options,
      needsFamilyChoice: options.length > 1,
      verified: ruling.verified,
    ),
  );
}

Result<ConversionOutcome> _fromLunar(LunarDate l, Region? region) {
  // Kiểm hợp lệ bằng âm -> dương, thử mọi lịch có thể áp dụng cho năm âm này.
  // 1968–1975: ngày âm miền Nam ghi theo lịch UTC+8 nên thử UTC+8 trước (K15).
  final zones = l.year >= 1976
      ? const [CalendarTz.utc7]
      : l.year >= 1968
      ? region == Region.south
            ? const [CalendarTz.utc8, CalendarTz.utc7]
            : const [CalendarTz.utc7, CalendarTz.utc8]
      : const [CalendarTz.utc8];
  final options = <ConversionOption>[];
  NepNhaFailure? firstError;
  for (final tz in zones) {
    switch (toSolar(l, tz)) {
      case Ok():
        // Cùng một ngày âm thì chỉ giữ một phương án, không hỏi gia đình.
        if (options.isEmpty) options.add(ConversionOption(tz, l));
      case Err(:final failure):
        firstError ??= failure;
    }
  }
  if (options.isEmpty) return Err(firstError!);
  return Ok(ConversionOutcome(options, verified: l.year >= 1976));
}
