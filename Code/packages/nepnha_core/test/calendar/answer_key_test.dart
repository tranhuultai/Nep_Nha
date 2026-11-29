// Story 2.4 - Bộ ca có đáp án (AC #3, #4). Bước RED, viết từ AC.
//
// Không cần mã sản phẩm mới. API đã có dùng ở đây (package:nepnha_core/nepnha_core.dart):
//   toLunar, toSolar, convertDeathDate(solar:, region:) -> Result<ConversionOutcome>
//   ConversionOutcome.options (tz, lunarDate), .needsFamilyChoice; solarTermDate(year, longitude).
// Đáp án và nguồn: test/calendar/fixtures/answer_key.yaml.
import 'dart:io';

import 'package:nepnha_core/nepnha_core.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

const _groups = {
  'tet',
  'era_1968',
  'may_1975',
  'thanh_minh',
  'leap_real',
  'leap_fake',
  'day30',
};

CalendarTz _tz(Object? s) => CalendarTz.values.byName(s! as String);
SolarDate _solar(Object? iso) {
  final p = (iso! as String).split('-').map(int.parse).toList();
  return SolarDate(p[0], p[1], p[2]);
}

LunarDate _lunar(YamlMap m) => LunarDate(
  m['year'] as int,
  m['month'] as int,
  m['day'] as int,
  isLeap: (m['leap'] ?? false) as bool,
);

Region? _region(Object? s) => switch (s) {
  'north' => Region.north,
  'south' => Region.south,
  _ => null,
};

/// Chạy một ca; trả null nếu đúng, chuỗi mô tả nếu sai.
String? _run(YamlMap c) {
  switch (c['kind']) {
    case 'lunar_of':
      final got = toLunar(_solar(c['solar']), _tz(c['tz']));
      final want = _lunar(c['expect_lunar'] as YamlMap);
      return got == want ? null : 'có $got, đáp án $want';
    case 'solar_of':
      final got = toSolar(_lunar(c['lunar'] as YamlMap), _tz(c['tz']));
      return got == Ok(_solar(c['expect_solar']))
          ? null
          : 'có $got, đáp án ${c['expect_solar']}';
    case 'leap_exists':
      final l = _lunar(c['lunar'] as YamlMap);
      final s = toSolar(l, _tz(c['tz']));
      if (s is! Ok<SolarDate>) return 'tháng nhuận không đổi được: $s';
      final back = toLunar(s.value, _tz(c['tz']));
      return back == l ? null : 'khứ hồi $l -> ${s.value} -> $back';
    case 'invalid':
      final got = toSolar(_lunar(c['lunar'] as YamlMap), _tz(c['tz']));
      if (got is! Err<SolarDate> || got.failure is! InvalidLunarDate)
        return 'phải là InvalidLunarDate, có $got';
      final reason = (got.failure as InvalidLunarDate).reason.name;
      return reason == c['expect_reason']
          ? null
          : 'lý do $reason, đáp án ${c['expect_reason']}';
    case 'death':
      final r = convertDeathDate(
        solar: _solar(c['solar']),
        region: _region(c['region']),
      );
      if (r is! Ok<ConversionOutcome>) return 'phải Ok, có $r';
      final o = r.value;
      final got = [for (final x in o.options) (x.tz, x.lunarDate)];
      final want = [
        for (final e in (c['expect_options'] as YamlList).cast<YamlMap>())
          (
            _tz(e['tz']),
            LunarDate(e['year'] as int, e['month'] as int, e['day'] as int),
          ),
      ];
      if (o.needsFamilyChoice != c['needs_choice'])
        return 'needsFamilyChoice=${o.needsFamilyChoice}';
      return '$got' == '$want' ? null : 'có $got, đáp án $want';
    case 'term':
      final got = solarTermDate(c['year'] as int, c['longitude'] as int);
      return got == _solar(c['expect_solar'])
          ? null
          : 'có $got, đáp án ${c['expect_solar']}';
    case 'short_month_day30':
      final tz = _tz(c['tz']);
      for (var y = 1900; y <= 2100; y++) {
        for (var m = 1; m <= 12; m++) {
          final d29 = toSolar(LunarDate(y, m, 29), tz);
          final d30 = toSolar(LunarDate(y, m, 30), tz);
          if (d29 is Ok &&
              d30 is Err<SolarDate> &&
              (d30.failure as InvalidLunarDate).reason ==
                  InvalidLunarDateReason.dayNotInMonth) {
            return null;
          }
        }
      }
      return 'không tìm được tháng thiếu mà ngày 30 báo dayNotInMonth';
  }
  return 'kind lạ: ${c['kind']}';
}

bool _ruleOnly(YamlMap c) => c['rule_only'] == true;

/// Thống kê độ đúng: ca rule_only bị bỏ (AC#4).
({int sourced, int passed, int ruleOnly}) _accuracy(
  List<YamlMap> cases,
  String? Function(YamlMap) run,
) {
  var sourced = 0, passed = 0, ruleOnly = 0;
  for (final c in cases) {
    if (_ruleOnly(c)) {
      ruleOnly++;
      continue;
    }
    sourced++;
    if (run(c) == null) passed++;
  }
  return (sourced: sourced, passed: passed, ruleOnly: ruleOnly);
}

void main() {
  final key = loadYaml(
    File('test/calendar/fixtures/answer_key.yaml').readAsStringSync(),
  ) as YamlMap;
  final cases = (key['cases'] as YamlList).cast<YamlMap>();

  group('AC#3 cấu trúc bộ ca', () {
    test('AC#3 mọi nhóm §5.1.1 có >= 1 ca', () {
      final byGroup = {
        for (final g in _groups) g: cases.where((c) => c['group'] == g).length,
      };
      for (final e in byGroup.entries) {
        expect(e.value, greaterThanOrEqualTo(1), reason: 'nhóm ${e.key}');
      }
      expect(cases.map((c) => c['group']).toSet().difference(_groups), isEmpty);
    });

    test(
      'AC#3 nhóm 1968 phủ cả hai miền và chưa rõ miền; tháng 5/1975 miền Nam',
      () {
        final regions = cases
            .where((c) => c['group'] == 'era_1968' && c['kind'] == 'death')
            .map((c) => c['region'])
            .toSet();
        expect(regions, containsAll(['north', 'south', 'unknown']));
        expect(
          cases.where(
            (c) => c['group'] == 'may_1975' && c['region'] == 'south',
          ),
          isNotEmpty,
        );
      },
    );

    test('AC#3 id duy nhất; mỗi ca có nguồn không rỗng, không để TODO', () {
      expect(cases.map((c) => c['id']).toSet().length, cases.length);
      for (final c in cases) {
        final s = (c['source'] as String? ?? '').trim();
        expect(s, isNotEmpty, reason: '${c['id']} thiếu nguồn');
        expect(s.contains('TODO'), isFalse, reason: '${c['id']}');
      }
    });
  });

  group('AC#3 độ đúng: ca có nguồn phải khớp 100%', () {
    for (final c in cases.where((c) => !_ruleOnly(c))) {
      test('AC#3 ${c['group']} ${c['id']}', () {
        expect(_run(c), isNull);
      });
    }
    test('AC#3 có >= 15 ca có nguồn', () {
      expect(
        cases.where((c) => !_ruleOnly(c)).length,
        greaterThanOrEqualTo(15),
      );
    });
  });

  group('AC#4 rule_only', () {
    test('AC#4 ca rule_only vẫn kiểm quy tắc Bảng 2.3 (phải đạt)', () {
      final ro = cases.where(_ruleOnly).toList();
      expect(ro, isNotEmpty);
      for (final c in ro) {
        expect(_run(c), isNull, reason: '${c['id']}');
      }
    });

    test('AC#4 ca rule_only bị bỏ khỏi thống kê độ đúng', () {
      final all = _accuracy(cases, _run);
      expect(all.ruleOnly, cases.where(_ruleOnly).length);
      expect(all.sourced + all.ruleOnly, cases.length);
      expect(
        all.passed,
        all.sourced,
        reason: 'độ đúng = 100% trên ca có nguồn',
      );

      // Ca rule_only cố ý sai không được làm đổi thống kê.
      final bad = loadYaml(
        '{id: X, kind: lunar_of, tz: utc7, solar: "2025-01-29", rule_only: true, '
        'expect_lunar: {year: 1, month: 1, day: 1, leap: false}, source: ""}',
      ) as YamlMap;
      final withBad = _accuracy([...cases, bad], _run);
      expect(withBad.sourced, all.sourced);
      expect(withBad.passed, all.passed);
      expect(withBad.ruleOnly, all.ruleOnly + 1);
      // Ngược lại, ca có nguồn sai phải bị tính.
      final bad2 = loadYaml(
        '{id: Y, kind: lunar_of, tz: utc7, solar: "2025-01-29", '
        'expect_lunar: {year: 1, month: 1, day: 1, leap: false}, source: "s"}',
      ) as YamlMap;
      expect(_accuracy([...cases, bad2], _run).passed, all.passed);
      expect(_accuracy([...cases, bad2], _run).sourced, all.sourced + 1);
    });
  });
}
