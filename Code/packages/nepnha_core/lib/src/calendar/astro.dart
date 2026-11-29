import 'dart:math' as math;

// Thiên văn cho lịch âm. Viết lại từ mô tả công thức của Jean Meeus,
// "Astronomical Algorithms" (chương 7 ngày Julian, 25 Mặt Trời, 49 pha Mặt Trăng).
// Không dùng mã nguồn của bên thứ ba (ADR-009).

const double _synodicMonth = 29.530588861;
const double _newMoonEpochJde =
    2451550.09766; // Meeus ch.49: sóc k = 0 (6/1/2000)
const double _rad = math.pi / 180;

double _sinDeg(double d) => math.sin(d * _rad);

/// Số ngày Julian (nguyên, tính từ giữa trưa) của ngày dương lịch Gregorian.
int julianDayNumber(int y, int m, int d) {
  final a = (14 - m) ~/ 12;
  final yy = y + 4800 - a;
  final mm = m + 12 * a - 3;
  return d +
      (153 * mm + 2) ~/ 5 +
      365 * yy +
      yy ~/ 4 -
      yy ~/ 100 +
      yy ~/ 400 -
      32045;
}

/// Ngược lại của [julianDayNumber]; trả (năm, tháng, ngày).
(int, int, int) civilFromJulianDayNumber(int jdn) {
  final a = jdn + 32044;
  final b = (4 * a + 3) ~/ 146097;
  final c = a - 146097 * b ~/ 4;
  final d = (4 * c + 3) ~/ 1461;
  final e = c - 1461 * d ~/ 4;
  final m = (5 * e + 2) ~/ 153;
  return (
    100 * b + d - 4800 + m ~/ 10,
    m + 3 - 12 * (m ~/ 10),
    e - (153 * m + 2) ~/ 5 + 1,
  );
}

/// ΔT = TT - UT (giây), xấp xỉ đa thức Espenak-Meeus cho 1900-2150.
double deltaTSeconds(double year) {
  double t;
  if (year < 1920) {
    t = year - 1900;
    return -2.79 +
        1.494119 * t -
        0.0598939 * t * t +
        0.0061966 * t * t * t -
        0.000197 * t * t * t * t;
  } else if (year < 1941) {
    t = year - 1920;
    return 21.20 + 0.84493 * t - 0.076100 * t * t + 0.0020936 * t * t * t;
  } else if (year < 1961) {
    t = year - 1950;
    return 29.07 + 0.407 * t - t * t / 233 + t * t * t / 2547;
  } else if (year < 1986) {
    t = year - 1975;
    return 45.45 + 1.067 * t - t * t / 260 - t * t * t / 718;
  } else if (year < 2005) {
    t = year - 2000;
    return 63.86 +
        0.3345 * t -
        0.060374 * t * t +
        0.0017275 * t * t * t +
        0.000651814 * t * t * t * t +
        0.00002373599 * t * t * t * t * t;
  } else if (year < 2050) {
    t = year - 2000;
    return 62.92 + 0.32217 * t + 0.005589 * t * t;
  }
  final u = (year - 1820) / 100;
  return -20 + 32 * u * u - 0.5628 * (2150 - year);
}

double _deltaTDays(double jd) =>
    deltaTSeconds(2000 + (jd - 2451545) / 365.25) / 86400;

/// Chỉ số sóc k gần nhất (không vượt quá) ngày Julian [jd]; k = 0 là sóc 6/1/2000.
int newMoonIndexNear(double jd) =>
    ((jd - _newMoonEpochJde) / _synodicMonth).floor();

/// Thời điểm sóc thứ [k] theo UT, dạng ngày Julian (Meeus ch.49: các số hạng chính và hiệu chỉnh hành tinh).
double newMoonJdUt(int k) {
  final t = k / 1236.85;
  final t2 = t * t, t3 = t2 * t, t4 = t3 * t;
  var jde =
      _newMoonEpochJde +
      _synodicMonth * k +
      0.00015437 * t2 -
      0.000000150 * t3 +
      0.00000000073 * t4;
  final e = 1 - 0.002516 * t - 0.0000074 * t2;
  final m = 2.5534 + 29.10535670 * k - 0.0000014 * t2 - 0.00000011 * t3;
  final mp =
      201.5643 +
      385.81693528 * k +
      0.0107582 * t2 +
      0.00001238 * t3 -
      0.000000058 * t4;
  final f =
      160.7108 +
      390.67050284 * k -
      0.0016118 * t2 -
      0.00000227 * t3 +
      0.000000011 * t4;
  final om = 124.7746 - 1.56375588 * k + 0.0020672 * t2 + 0.00000215 * t3;
  jde +=
      -0.40720 * _sinDeg(mp) +
      0.17241 * e * _sinDeg(m) +
      0.01608 * _sinDeg(2 * mp) +
      0.01039 * _sinDeg(2 * f) +
      0.00739 * e * _sinDeg(mp - m) -
      0.00514 * e * _sinDeg(mp + m) +
      0.00208 * e * e * _sinDeg(2 * m) -
      0.00111 * _sinDeg(mp - 2 * f) -
      0.00057 * _sinDeg(mp + 2 * f) +
      0.00056 * e * _sinDeg(2 * mp + m) -
      0.00042 * _sinDeg(3 * mp) +
      0.00042 * e * _sinDeg(m + 2 * f) +
      0.00038 * e * _sinDeg(m - 2 * f) -
      0.00024 * e * _sinDeg(2 * mp - m) -
      0.00017 * _sinDeg(om) -
      0.00007 * _sinDeg(mp + 2 * m);
  final planetary = <(double, double)>[
    (299.77 + 0.107408 * k - 0.009173 * t2, 0.000325),
    (251.88 + 0.016321 * k, 0.000165),
    (251.83 + 26.651886 * k, 0.000164),
    (349.42 + 36.412478 * k, 0.000126),
    (84.66 + 18.206239 * k, 0.000110),
    (141.74 + 53.303771 * k, 0.000062),
    (207.14 + 2.453732 * k, 0.000060),
    (154.84 + 7.306860 * k, 0.000056),
    (34.52 + 27.261239 * k, 0.000047),
    (207.19 + 0.121824 * k, 0.000042),
    (291.34 + 1.844379 * k, 0.000040),
    (161.72 + 24.198154 * k, 0.000037),
    (239.56 + 25.513099 * k, 0.000035),
    (331.55 + 3.592518 * k, 0.000023),
  ];
  for (final (arg, c) in planetary) {
    jde += c * _sinDeg(arg);
  }
  return jde - _deltaTDays(jde);
}

/// Kinh độ biểu kiến của Mặt Trời (độ, 0..360) tại [jdUt] (Meeus ch.25).
double sunLongitudeDeg(double jdUt) {
  final jde = jdUt + _deltaTDays(jdUt);
  final t = (jde - 2451545) / 36525;
  final l0 = 280.46646 + 36000.76983 * t + 0.0003032 * t * t;
  final m = 357.52911 + 35999.05029 * t - 0.0001537 * t * t;
  final c =
      (1.914602 - 0.004817 * t - 0.000014 * t * t) * _sinDeg(m) +
      (0.019993 - 0.000101 * t) * _sinDeg(2 * m) +
      0.000289 * _sinDeg(3 * m);
  final omega = 125.04 - 1934.136 * t;
  final lon = l0 + c - 0.00569 - 0.00478 * _sinDeg(omega);
  return lon - 360 * (lon / 360).floor();
}
