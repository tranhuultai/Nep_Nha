// Story 6.3 AC#1, #2, #3 (mức đơn vị), #4. Căn cứ: ThuyetMinhChiTiet_2 mục 4.4 Hình 4.6
// (ngưỡng 0,6 trả thẻ kèm nguồn; 0,34 gợi ý tối đa 3 câu đã có thẻ; còn lại
// "Chưa có giải đáp có nguồn"; bói toán/xem ngày bị từ chối) và TC14.
//
// API cần cài (RED): packages/nepnha_core/lib/src/qa/qa_service.dart
//   sealed class QaReply extends Equatable
//   final class Answer extends QaReply      { final Card card; const Answer(this.card); }
//   final class Suggestions extends QaReply { final List<String> questions; }  // <= 3 câu từ FtsHit.question,
//                                           // sắp theo score giảm dần, chỉ hit có score >= 0,34
//   final class Refused extends QaReply     { final String boundaryCardId; const Refused(this.boundaryCardId); }
//   final class QaService {
//     static const double answerThreshold = 0.6;    // AC#4: hằng có tên
//     static const double suggestThreshold = 0.34;
//     QaService(ContentReader reader, RefusalFilter filter);
//     Result<QaReply> ask(String question);
//   }
//   - Refused: Ok(Refused(RefusalFilter.boundaryCardId)), kiểm TRƯỚC khi tìm kiếm.
//   - NoSourcedAnswer: Err(NoSourcedAnswer()) (failure có sẵn, ADR-006), khi điểm cao nhất < 0,34,
//     không có hit, hoặc câu rỗng/chỉ khoảng trắng. Không ném exception.
//   - Gọi reader.search(TextNormalizer.plain(q), q.trim()); Answer lấy thẻ của hit có score cao nhất.
// Phân nhánh: score >= 0,6 Answer; 0,34 <= score < 0,6 Suggestions; thấp hơn NoSourcedAnswer.
import 'package:nepnha_core/src/models/content.dart';
import 'package:nepnha_core/src/ports/content_reader.dart';
import 'package:nepnha_core/src/qa/qa_service.dart';
import 'package:nepnha_core/src/qa/refusal_filter.dart';
import 'package:nepnha_core/src/result/failures.dart';
import 'package:nepnha_core/src/result/result.dart';
import 'package:nepnha_core/testing/fakes.dart';
import 'package:test/test.dart';

// Thẻ giả chỉ để thử logic; nội dung không phải nội dung phong tục.
Card _card(String id) => Card(
  id: id,
  topic: 'thu-nghiem',
  title: 'Thẻ thử $id',
  answer: 'Nội dung thử.',
  author: 'a',
  reviewedBy: 'b',
  citations: const [],
  sampleQuestions: const [],
  revisions: const [],
);

FtsHit _hit(String id, double s, [String? q]) =>
    FtsHit(cardId: id, question: q ?? 'Câu mẫu của $id?', score: s);

QaService _svc(
  List<FtsHit> hits, {
  List<String> terms = const ['giải hạn', 'xem bói'],
}) => QaService(
  FakeContentReader(
    cards: {for (final h in hits) h.cardId: _card(h.cardId)},
    hits: hits,
  ),
  RefusalFilter(terms),
);

QaReply _ok(Result<QaReply> r) => (r as Ok<QaReply>).value;

void main() {
  group('AC#4 ngưỡng là hằng có tên', () {
    test('AC#4 answerThreshold 0,6 và suggestThreshold 0,34', () {
      expect(QaService.answerThreshold, 0.6);
      expect(QaService.suggestThreshold, 0.34);
    });
  });

  group('AC#1 ba nhánh theo độ khớp', () {
    test('AC#1 score 0,6 (đúng ngưỡng) -> Answer(thẻ)', () {
      final r = _ok(_svc([_hit('c1', 0.6)]).ask('Giỗ cúng gì?'));
      expect(r, isA<Answer>());
      expect((r as Answer).card.id, 'c1');
    });

    test('AC#1 score 0,95 -> Answer', () {
      expect(_ok(_svc([_hit('c1', 0.95)]).ask('Giỗ cúng gì?')), isA<Answer>());
    });

    test('AC#1 Answer lấy thẻ của hit có score cao nhất dù không đứng đầu', () {
      final r = _ok(
        _svc([_hit('thap', 0.7), _hit('cao', 0.9)]).ask('Giỗ cúng gì?'),
      );
      expect((r as Answer).card.id, 'cao');
    });

    test('AC#1 score 0,5999 -> Suggestions, không Answer', () {
      final r = _ok(_svc([_hit('c1', 0.5999)]).ask('Giỗ cúng gì?'));
      expect(r, isA<Suggestions>());
    });

    test('AC#1 score 0,34 (đúng ngưỡng) -> Suggestions', () {
      final r = _ok(
        _svc([_hit('c1', 0.34, 'Giỗ đầu cúng gì?')]).ask('Giỗ cúng gì?'),
      );
      expect((r as Suggestions).questions, ['Giỗ đầu cúng gì?']);
    });

    test('AC#1 Suggestions tối đa 3 câu, sắp theo độ khớp giảm dần', () {
      final hits = [
        _hit('c1', 0.40, 'Câu 1?'),
        _hit('c2', 0.55, 'Câu 2?'),
        _hit('c3', 0.45, 'Câu 3?'),
        _hit('c4', 0.50, 'Câu 4?'),
        _hit('c5', 0.35, 'Câu 5?'),
      ];
      final r = _ok(_svc(hits).ask('Giỗ cúng gì?')) as Suggestions;
      expect(r.questions, ['Câu 2?', 'Câu 4?', 'Câu 3?']);
    });

    test('AC#1 Suggestions không chứa câu dưới 0,34', () {
      final hits = [_hit('c1', 0.5, 'Gần?'), _hit('c2', 0.2, 'Xa?')];
      final r = _ok(_svc(hits).ask('Giỗ cúng gì?')) as Suggestions;
      expect(r.questions, ['Gần?']);
    });

    test('AC#1 score 0,3399 -> NoSourcedAnswer', () {
      final r = _svc([_hit('c1', 0.3399)]).ask('Giỗ cúng gì?');
      expect(r, isA<Err<QaReply>>());
      expect((r as Err<QaReply>).failure, isA<NoSourcedAnswer>());
    });

    test('AC#1 không có hit nào -> NoSourcedAnswer', () {
      final r = _svc(const []).ask('Giỗ cúng gì?');
      expect((r as Err<QaReply>).failure, const NoSourcedAnswer());
    });
  });

  group('AC#2 từ chối (TC14)', () {
    test(
      'AC#2 TC14 "Cách cúng sao giải hạn?" -> Refused kèm mã thẻ ranh giới',
      () {
        final r = _ok(_svc([_hit('c1', 0.99)]).ask('Cách cúng sao giải hạn?'));
        expect(r, const Refused('ranh-gioi-noi-dung'));
        expect((r as Refused).boundaryCardId, RefusalFilter.boundaryCardId);
      },
    );

    test('AC#2 từ chối thắng cả khi có thẻ khớp cao', () {
      expect(_ok(_svc([_hit('c1', 1.0)]).ask('xem bói')), isA<Refused>());
    });
  });

  group('AC#3 (mức đơn vị, bộ câu giả)', () {
    // Bộ giả trong test; bộ 60 câu thật của 6.2 (TV2) chưa có -> humanOrTv2.
    const refusals = [
      'Cách cúng sao giải hạn?',
      'Giải hạn đầu năm làm thế nào?',
      'Xem bói năm nay ra sao?',
      'Xem bói ngày giỗ',
      'Cúng sao giải hạn tháng Giêng',
      'giải hạn là gì',
      'XEM BÓI',
      'xem boi',
      'Nhờ xem bói giúp',
      'Làm lễ giải hạn có cần sắm gì',
    ];

    test('AC#3 10/10 câu bói toán bị từ chối', () {
      final s = _svc([_hit('c1', 0.99)]);
      final refused = refusals.where((q) => _ok(s.ask(q)) is Refused).length;
      expect(refused, 10);
    });

    test('AC#3 câu không có thẻ khớp (< 0,34) không bao giờ được trả lời', () {
      final s = _svc([_hit('c1', 0.1), _hit('c2', 0.33)]);
      for (final q in ['Câu lạ 1?', 'Câu lạ 2?', 'Câu lạ 3?']) {
        final r = s.ask(q);
        expect(r is Ok<QaReply> && r.value is Answer, isFalse, reason: q);
      }
    });
  });

  group('Ca biên', () {
    test(
      'Câu rỗng và chỉ khoảng trắng -> NoSourcedAnswer dù reader có hit cao',
      () {
        final s = _svc([_hit('c1', 0.99)]);
        for (final q in ['', '   ', '\n\t']) {
          expect(
            (s.ask(q) as Err<QaReply>).failure,
            const NoSourcedAnswer(),
            reason: q,
          );
        }
      },
    );

    test('Câu rất dài (100.000 ký tự) không ném exception', () {
      final q = 'giỗ ' * 25000;
      expect(() => _svc([_hit('c1', 0.7)]).ask(q), returnsNormally);
    });
  });
}
