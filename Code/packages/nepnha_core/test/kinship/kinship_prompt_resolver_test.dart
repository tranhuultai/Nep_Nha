// Story 5.1 AC#2 (PKG-K, K10) RED: nối KinshipService vào PromptService.
// AC#2: "promptsFor(tellerId, subjectId) xét 6 mục của người được kể và đưa câu về mục còn thiếu lên đầu;
// câu được xưng hô đúng (dùng KinshipService nếu có, nếu không thì dùng họ tên)."
//
// API cần cài (export qua package:nepnha_core/nepnha_core.dart):
//   lib/src/kinship/kinship_prompt_resolver.dart
//     final class KinshipPromptResolver implements PromptAddressResolver {
//       KinshipPromptResolver(KinshipService kinship, Region region);
//       /// fromId gọi toId là gì = KinshipService.address(fromId, toId, region).fromCallsTo; null khi Err.
//       @override String? termFor({required String fromId, required String toId});
//     }
// Đáp án xưng hô: test không tự đặt; lấy từ fixtures/kinship_pairs.yaml (Bảng 5.2) hoặc từ chính KinshipService.
import 'dart:io';

import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

import '../prompts/prompt_fixtures.dart';

const _fixturePath = 'test/kinship/fixtures/kinship_pairs.yaml';

FamilySnapshot _fromFixture(YamlMap family) => sampleFamily().copyWith(
  persons: [
    for (final p in (family['persons'] as YamlList).cast<YamlMap>())
      Person(
        id: p['id'] as String,
        fullName: p['id'] as String,
        gender: p['g'] == 'm' ? Gender.male : Gender.female,
        fatherId: p['f'] as String?,
        motherId: p['m'] as String?,
        birthOrder: p['o'] as int?,
      ),
  ],
  marriages: [
    for (final (i, m) in (family['marriages'] as YamlList).indexed)
      Marriage(
        id: 'm$i',
        personAId: (m as YamlList)[0] as String,
        personBId: m[1] as String,
        orderIndex: 1,
      ),
  ],
  deathDates: const [],
  dateSources: const [],
  recordings: const [],
);

/// Cách gọi mà KinshipService trả, null khi Err.
String? _fromService(KinshipService k, String a, String b, Region r) =>
    switch (k.address(a, b, r)) {
      Ok(:final value) => value.fromCallsTo,
      Err() => null,
    };

String _cap(String s) => s[0].toUpperCase() + s.substring(1);

void main() {
  final kinship = KinshipService(sampleFamily());

  group('AC#2 K10 KinshipPromptResolver', () {
    test('AC#2 K10 là một PromptAddressResolver', () {
      expect(
        KinshipPromptResolver(kinship, Region.north),
        isA<PromptAddressResolver>(),
      );
    });

    test('AC#2 K10 TC-fixture: termFor khớp đáp án Bảng 5.2 trong kinship_pairs.yaml, cả hai miền', () {
      final doc = loadYaml(File(_fixturePath).readAsStringSync()) as YamlMap;
      final families = doc['families'] as YamlMap;
      var checked = 0;
      for (final p in (doc['pairs'] as YamlList).cast<YamlMap>()) {
        final k = KinshipService(
          _fromFixture(families[p['family']] as YamlMap),
        );
        for (final (key, region) in [
          ('north', Region.north),
          ('south', Region.south),
        ]) {
          final want = (p[key] as YamlMap)['from_calls_to'] as String?;
          if (want == null) continue;
          checked++;
          expect(
            KinshipPromptResolver(
              k,
              region,
            ).termFor(fromId: p['from'] as String, toId: p['to'] as String),
            want,
            reason: '${p['id']} $key',
          );
        }
      }
      expect(checked, greaterThan(0));
    });

    test(
      'AC#2 K10 có quan hệ: termFor bằng fromCallsTo của KinshipService',
      () {
        for (final region in Region.values) {
          final r = KinshipPromptResolver(kinship, region);
          for (final to in [khangId, hoaId, minhId, tungId, binhId]) {
            final want = _fromService(kinship, anId, to, region);
            expect(want, isNotNull, reason: 'fixture: An -> $to có quan hệ');
            expect(
              r.termFor(fromId: anId, toId: to),
              want,
              reason: '$to $region',
            );
          }
        }
      },
    );

    test('AC#2 K10 dùng đúng miền được truyền vào (Bắc khác Nam)', () {
      final north = KinshipPromptResolver(
        kinship,
        Region.north,
      ).termFor(fromId: anId, toId: tungId);
      final south = KinshipPromptResolver(
        kinship,
        Region.south,
      ).termFor(fromId: anId, toId: tungId);
      expect(north, _fromService(kinship, anId, tungId, Region.north));
      expect(south, _fromService(kinship, anId, tungId, Region.south));
      expect(north, isNot(south));
    });

    test('AC#2 K10 Err (không có người) -> null, không ném exception', () {
      final r = KinshipPromptResolver(kinship, Region.south);
      expect(r.termFor(fromId: anId, toId: 'khong-co'), isNull);
      expect(r.termFor(fromId: 'khong-co', toId: anId), isNull);
    });

    test('AC#2 K10 Err (ngoài phạm vi, trùng người) -> null', () {
      expect(
        kinship.address(anId, thuId, Region.north),
        isA<Err<KinshipAddress>>(),
      );
      final r = KinshipPromptResolver(kinship, Region.north);
      expect(r.termFor(fromId: anId, toId: thuId), isNull);
      expect(r.termFor(fromId: anId, toId: anId), isNull);
    });
  });

  group('AC#2 K10 tích hợp PromptService', () {
    const tpl = '{{doi_tuong}} mất ở đâu; {{nguoi_ke}} nhớ không?';
    final bank = [
      const PromptQuestion(
        id: 'q-tpl',
        theme: PromptTheme.ritual,
        missingItem: MissingItem.deathLunarDate,
        text: tpl,
      ),
    ];

    List<PromptSuggestion> ok(Result<List<PromptSuggestion>> r) {
      expect(r, isA<Ok<List<PromptSuggestion>>>());
      return (r as Ok<List<PromptSuggestion>>).value;
    }

    test('AC#2 K10 ô {{doi_tuong}}, {{nguoi_ke}} thay bằng cách gọi của người hỏi (isSelf)', () {
      final ong = _fromService(kinship, anId, khangId, Region.north);
      final ba = _fromService(kinship, anId, hoaId, Region.north);
      expect(ong, isNotNull);
      expect(ba, isNotNull);
      final list = ok(
        serviceFor(
          sampleFamily(),
          bank: bank,
          resolver: KinshipPromptResolver(kinship, Region.north),
        ).promptsFor(hoaId, khangId),
      );
      expect(list.single.text, '${_cap(ong!)} mất ở đâu; $ba nhớ không?');
      expect(list.single.text, isNot(contains('Trần Văn Khang')));
    });

    test('AC#2 K10 resolver trả null (ngoài phạm vi) thì dùng họ tên', () {
      final ba = _fromService(kinship, anId, hoaId, Region.north);
      final list = ok(
        serviceFor(
          sampleFamily(),
          bank: bank,
          resolver: KinshipPromptResolver(kinship, Region.north),
        ).promptsFor(hoaId, thuId),
      );
      expect(list.single.text, 'Phạm Thị Thu mất ở đâu; $ba nhớ không?');
    });

    test('AC#2 K10 có resolver thật, câu mục còn thiếu vẫn lên đầu', () {
      final list = ok(
        serviceFor(
          snapshotMissingOnlyAdvice(),
          resolver: KinshipPromptResolver(
            KinshipService(snapshotMissingOnlyAdvice()),
            Region.south,
          ),
        ).promptsFor(hoaId, khangId),
      );
      expect(list.first.missingItem, MissingItem.advice);
      expect(list.where((s) => s.fillsMissing).map((s) => s.id), [
        'q-advice-1',
        'q-advice-2',
      ]);
    });
  });
}
