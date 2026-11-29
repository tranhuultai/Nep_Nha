import 'package:equatable/equatable.dart';
import 'package:nepnha_core/nepnha_core.dart';

final class HolidayOccurrence extends Equatable {
  const HolidayOccurrence({
    required this.id,
    required this.solarDate,
    this.lunarDate,
  });

  final String id;
  final SolarDate solarDate;

  /// null với Thanh minh (tính theo tiết khí).
  final LunarDate? lunarDate;

  @override
  List<Object?> get props => [id, solarDate, lunarDate];
}

SolarDate? _solar(LunarDate l) => switch (toSolar(l, CalendarTz.utc7)) {
  Ok(:final value) => value,
  Err() => null,
};

/// Lễ tết của năm âm [lunarYear], chỉ các id trong [FamilyRules.holidaysEnabled]; id lạ bị bỏ qua.
/// Tất niên và ông Công ông Táo thuộc tháng Chạp của chính [lunarYear].
List<HolidayOccurrence> holidays(int lunarYear, FamilyRules r) {
  final out = <HolidayOccurrence>[];
  void add(String id, LunarDate l) {
    final s = _solar(l);
    if (s != null) {
      out.add(HolidayOccurrence(id: id, solarDate: s, lunarDate: l));
    }
  }

  for (final id in r.holidaysEnabled) {
    switch (id) {
      case 'tet-nguyen-dan':
        add(id, LunarDate(lunarYear, 1, 1));
      case 'thanh-minh':
        out.add(
          HolidayOccurrence(id: id, solarDate: solarTermDate(lunarYear, 15)),
        );
      case 'tat-nien':
        final last = _solar(LunarDate(lunarYear, 12, 30)) != null ? 30 : 29;
        add(id, LunarDate(lunarYear, 12, last));
      case 'ong-cong-ong-tao':
        add(id, LunarDate(lunarYear, 12, 23));
      case 'mung-1' || 'ram':
        final day = id == 'ram' ? 15 : 1;
        for (var m = 1; m <= 12; m++) {
          add(id, LunarDate(lunarYear, m, day));
          add(id, LunarDate(lunarYear, m, day, isLeap: true));
        }
    }
  }
  return out;
}
