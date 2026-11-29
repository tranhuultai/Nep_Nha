import 'package:nepnha_core/nepnha_core.dart';

SolarDate addDays(SolarDate d, int n) {
  final t = DateTime.utc(d.year, d.month, d.day).add(Duration(days: n));
  return SolarDate(t.year, t.month, t.day);
}
