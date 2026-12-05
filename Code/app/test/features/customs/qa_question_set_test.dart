// ignore_for_file: depend_on_referenced_packages
// Story 6.3 AC3, AC4: chạy QaService trên bộ câu 6.2 với content.db thật của app.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/features/customs/data/content_repository.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:yaml/yaml.dart';

const _setPath = '../packages/nepnha_core/test/qa/fixtures/questions.yaml';

typedef _Q = ({String q, String expect, String kind, String topic});

List<_Q> _load() => [
  for (final m
      in (loadYaml(File(_setPath).readAsStringSync()) as YamlMap)['questions']
          as YamlList)
    (
      q: m['q'] as String,
      expect: m['expect'] as String,
      kind: m['kind'] as String,
      topic: m['topic'] as String,
    ),
];

void main() {
  final set = _load();
  late Database db;
  late QaService qa;
  late Map<String, String> cardOfQuestion;

  setUpAll(() {
    db = sqlite3.open('assets/content.db', mode: OpenMode.readOnly);
    final repo = ContentRepository(db);
    qa = QaService(repo, RefusalFilter(repo.refusalTerms()));
    cardOfQuestion = {
      for (final r in db.select('SELECT card_id, q_accented FROM card_fts'))
        r['q_accented'] as String: r['card_id'] as String,
    };
  });
  tearDownAll(() => db.close());

  /// 'answer:<id>', 'suggest:<id,...>', 'refused', 'no_sourced_answer'.
  String outcome(String q) => switch (qa.ask(q)) {
    Ok(value: Answer(:final card)) => 'answer:${card.id}',
    Ok(value: Suggestions(:final questions)) =>
      'suggest:${questions.map((x) => cardOfQuestion[x]).join(',')}',
    Ok(value: Refused()) => 'refused',
    Err(failure: NoSourcedAnswer()) => 'no_sourced_answer',
    Err(:final failure) => 'error:$failure',
  };

  group('6.2: bộ câu đủ yêu cầu', () {
    test(
      'AC1: ≥ 60 câu, đáp án là mã thẻ có thật, refused hoặc no_sourced_answer',
      () {
        expect(set.length, greaterThanOrEqualTo(60));
        final ids = {
          for (final r in db.select('SELECT id FROM card')) r['id'] as String,
        };
        for (final x in set) {
          expect(
            x.expect == 'refused' ||
                x.expect == 'no_sourced_answer' ||
                ids.contains(x.expect),
            isTrue,
            reason: x.q,
          );
        }
        expect({for (final x in set) x.q}, hasLength(set.length));
      },
    );

    test('AC2, AC3, AC4: 10 câu bói toán; ≥ 10 viết khác mẫu; ≥ 10 không có thẻ; đủ 6 chủ đề', () {
      int count(String k) => set.where((x) => x.kind == k).length;
      expect(count('fortune'), 10);
      expect(count('variant'), greaterThanOrEqualTo(10));
      expect(count('none'), greaterThanOrEqualTo(10));
      expect(
        {for (final x in set) x.topic},
        containsAll(<String>[
          'tho-cung-to-tien',
          'le-tet',
          'ban-tho',
          'le-vat',
          'van-khan',
          'xung-ho',
        ]),
      );
    });

    test(
      'Không câu nào chép nguyên câu mẫu của thẻ (trừ câu ví dụ của AC2)',
      () {
        final samples = {for (final s in cardOfQuestion.keys) s.toLowerCase()};
        for (final x in set.where((x) => x.kind != 'fortune')) {
          expect(samples, isNot(contains(x.q.toLowerCase())), reason: x.q);
        }
      },
    );
  });

  group('6.3 AC3 trên bộ 6.2', () {
    test('10/10 câu bói toán, xem ngày bị từ chối', () {
      for (final x in set.where((x) => x.kind == 'fortune')) {
        expect(outcome(x.q), 'refused', reason: x.q);
      }
    });

    // AC3 chỉ cấm trả lời. Khớp 0,34–0,6 thì AC1 bắt buộc gợi ý thẻ gần nhất,
    // nên câu chưa có thẻ được NoSourcedAnswer hoặc Suggestions; từ chối hay lỗi đều sai.
    test('Câu chưa có thẻ: no_sourced_answer hoặc gợi ý, không gì khác', () {
      var none = 0;
      for (final x in set.where((x) => x.kind == 'none')) {
        expect(x.expect, 'no_sourced_answer', reason: x.q);
        final o = outcome(x.q);
        expect(
          o == 'no_sourced_answer' || o.startsWith('suggest:'),
          isTrue,
          reason: '${x.q} → $o',
        );
        if (o == 'no_sourced_answer') none++;
      }
      expect(none, greaterThan(0));
    });

    test('Không trả lời nhầm thẻ; câu có thẻ không bị từ chối', () {
      for (final x in set.where(
        (x) => x.kind == 'card' || x.kind == 'variant',
      )) {
        final o = outcome(x.q);
        if (o.startsWith('answer:')) {
          expect(o, 'answer:${x.expect}', reason: x.q);
        }
        expect(o, isNot('refused'), reason: x.q);
      }
    });

    test('Báo cáo hiệu chỉnh (in ra để ghi decision-log)', () {
      var answered = 0, suggested = 0, missed = 0;
      final lines = <String>[];
      for (final x in set.where(
        (x) => x.kind == 'card' || x.kind == 'variant',
      )) {
        final o = outcome(x.q);
        if (o == 'answer:${x.expect}') {
          answered++;
        } else if (o.startsWith('suggest:') &&
            o.substring(8).split(',').contains(x.expect)) {
          suggested++;
          lines.add('  gợi ý  | ${x.q} → $o');
        } else {
          missed++;
          lines.add('  trượt  | ${x.q} → $o');
        }
      }
      final total = answered + suggested + missed;
      // ignore: avoid_print
      print(
        'QA_CALIBRATION ngưỡng ${QaService.answerThreshold}/${QaService.suggestThreshold}: '
        '$total câu có thẻ: trả lời đúng $answered, gợi ý có thẻ đúng $suggested, trượt $missed\n'
        '${lines.join('\n')}',
      );
      // Mỗi câu có thẻ: thẻ đúng được trả lời, hoặc nằm trong danh sách gợi ý.
      expect(missed, 0, reason: lines.join('\n'));
      expect(total, greaterThanOrEqualTo(40));
    });
  });
}
