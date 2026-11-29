import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/fakes.dart';
import 'package:nepnha_core/testing/sample_family.dart';
import 'package:test/test.dart';

void main() {
  test(
    'AC#3 FakeFamilyReader trả snapshot cố định qua snapshot() và watch()',
    () async {
      final s = sampleFamily();
      final FamilyReader reader = FakeFamilyReader(s);
      expect(reader.snapshot(), same(s));
      expect(await reader.watch().first, same(s));
    },
  );

  test(
    'AC#3 FakeContentReader: search tôn trọng limit, card() trả đúng thẻ',
    () {
      final card = Card(
        id: 'c1',
        topic: 'ban-tho',
        title: 'Mẫu',
        answer: 'Mẫu thử',
        author: 'TV1',
        citations: const [],
        sampleQuestions: const ['a?', 'b?', 'c?'],
        revisions: const [],
      );
      final ContentReader reader = FakeContentReader(
        cards: {'c1': card},
        hits: const [
          FtsHit(cardId: 'c1', question: 'a?', score: 0.9),
          FtsHit(cardId: 'c1', question: 'b?', score: 0.5),
        ],
      );
      expect(reader.search('a', 'a', limit: 1), [
        const FtsHit(cardId: 'c1', question: 'a?', score: 0.9),
      ]);
      expect(reader.search('a', 'a').length, 2);
      expect(reader.card('c1'), card);
    },
  );

  test('AC#3 FixedClock trả đúng thời điểm UTC', () {
    final Clock clock = FixedClock(DateTime.utc(2026, 12, 2, 16, 59));
    expect(clock.nowUtc(), DateTime.utc(2026, 12, 2, 16, 59));
    expect(clock.nowUtc().isUtc, isTrue);
    expect(
      () => FixedClock(DateTime(2026)),
      throwsArgumentError,
      reason: 'chỉ nhận giờ UTC (ADR-007)',
    );
  });
}
