import 'package:equatable/equatable.dart';

import '../models/dates.dart';
import 'astro.dart';

const _can = [
  'Giáp',
  'Ất',
  'Bính',
  'Đinh',
  'Mậu',
  'Kỷ',
  'Canh',
  'Tân',
  'Nhâm',
  'Quý',
];
const _chi = [
  'Tý',
  'Sửu',
  'Dần',
  'Mão',
  'Thìn',
  'Tỵ',
  'Ngọ',
  'Mùi',
  'Thân',
  'Dậu',
  'Tuất',
  'Hợi',
];

/// Cặp can chi (tên có dấu).
final class CanChi extends Equatable {
  const CanChi(this.can, this.chi);

  final String can;
  final String chi;

  @override
  List<Object?> get props => [can, chi];

  @override
  String toString() => '$can $chi';
}

CanChi _at(int canIndex, int chiIndex) =>
    CanChi(_can[canIndex % 10], _chi[chiIndex % 12]);

/// Can chi của năm âm: can = (năm-4) mod 10, chi = (năm-4) mod 12.
CanChi canChiOfYear(int lunarYear) => _at(lunarYear - 4, lunarYear - 4);

/// Can chi của tháng âm 1..12: tháng 1 chi Dần; can tháng 1 theo can năm
/// (Giáp/Kỷ -> Bính, Ất/Canh -> Mậu, ...), mỗi tháng tăng một can một chi.
CanChi canChiOfMonth(int lunarYear, int lunarMonth) {
  final yearCan = (lunarYear - 4) % 10;
  final firstMonthCan = (yearCan % 5) * 2 + 2;
  return _at(firstMonthCan + lunarMonth - 1, 2 + lunarMonth - 1);
}

/// Can chi của ngày dương: chu kỳ 60 ngày, chỉ số (jdn + 49) mod 60.
CanChi canChiOfDay(SolarDate d) {
  final i = (julianDayNumber(d.year, d.month, d.day) + 49) % 60;
  return _at(i, i);
}
