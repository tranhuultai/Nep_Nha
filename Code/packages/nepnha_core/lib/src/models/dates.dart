import 'package:equatable/equatable.dart';

/// Múi giờ dùng khi tính lịch âm (Bảng 2.3 thuyết minh, ADR-009).
enum CalendarTz {
  utc7(7),
  utc8(8);

  const CalendarTz(this.offsetHours);
  final int offsetHours;
}

enum Region { north, south }

/// Ngày dương không có giờ (ADR-007). Không tự kiểm hợp lệ: việc đó thuộc bộ đổi lịch (story 2.1).
final class SolarDate extends Equatable implements Comparable<SolarDate> {
  const SolarDate(this.year, this.month, this.day);

  final int year;
  final int month;
  final int day;

  SolarDate copyWith({int? year, int? month, int? day}) =>
      SolarDate(year ?? this.year, month ?? this.month, day ?? this.day);

  @override
  int compareTo(SolarDate other) => year != other.year
      ? year - other.year
      : month != other.month
      ? month - other.month
      : day - other.day;

  @override
  List<Object?> get props => [year, month, day];

  @override
  String toString() =>
      '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
}

/// Ngày âm; [isLeap] = thuộc tháng nhuận.
final class LunarDate extends Equatable {
  const LunarDate(this.year, this.month, this.day, {this.isLeap = false});

  final int year;
  final int month;
  final int day;
  final bool isLeap;

  LunarDate copyWith({int? year, int? month, int? day, bool? isLeap}) =>
      LunarDate(
        year ?? this.year,
        month ?? this.month,
        day ?? this.day,
        isLeap: isLeap ?? this.isLeap,
      );

  @override
  List<Object?> get props => [year, month, day, isLeap];

  @override
  String toString() => '$day/$month${isLeap ? ' nhuận' : ''}/$year âm';
}

/// Một phương án đổi ngày khi các lịch cho kết quả khác nhau (BR-01, BR-02).
final class ConversionOption extends Equatable {
  const ConversionOption(this.tz, this.lunarDate);

  final CalendarTz tz;
  final LunarDate lunarDate;

  ConversionOption copyWith({CalendarTz? tz, LunarDate? lunarDate}) =>
      ConversionOption(tz ?? this.tz, lunarDate ?? this.lunarDate);

  @override
  List<Object?> get props => [tz, lunarDate];
}
