// Story 6.1 AC#3: cổng phát hành (BR-08): thẻ phải có >= 1 nguồn bậc A/B và
// reviewed_by khác author. Căn cứ: ThuyetMinhChiTiet_2 §4.3 (isPublishable) và BR-08.
//
// API cần cài (RED): packages/nepnha_core/lib/src/qa/publish_gate.dart
//   enum PublishRejection { noQualifiedSource, noReviewer, selfReviewed }
//   final class RejectedCard { final Card card; final List<PublishRejection> reasons; }
//   final class PublishReport { final List<Card> published; final List<RejectedCard> rejected; }
//   abstract final class PublishGate {
//     static bool isPublishable(Card card);
//     static List<PublishRejection> rejections(Card card); // rỗng <=> isPublishable
//     static PublishReport partition(Iterable<Card> cards); // giữ thứ tự đầu vào
//   }
// Card/Source/Citation là model của story 1.2 (không sửa; Card không có phương thức
// isPublishable nên cổng đặt ở PublishGate).
import 'package:nepnha_core/nepnha_core.dart';
import 'package:test/test.dart';

Source _src(String id, SourceTier tier) =>
    Source(id: id, tier: tier, title: 'Nguồn thử $id', publisher: 'NXB thử');

Card _card({
  String id = 'c1',
  String author = 'nguoi-soan',
  String? reviewedBy = 'nguoi-duyet',
  required List<SourceTier> tiers,
}) => Card(
  id: id,
  topic: 'thu-nghiem',
  title: 'Thẻ thử',
  answer: 'Nội dung thử, không phải nội dung phong tục.',
  author: author,
  reviewedBy: reviewedBy,
  citations: [
    for (var i = 0; i < tiers.length; i++)
      Citation(source: _src('s$i', tiers[i]), locator: 'tr. $i'),
  ],
  sampleQuestions: const ['câu 1', 'câu 2', 'câu 3'],
  revisions: const [],
);

void main() {
  group('PublishGate.isPublishable', () {
    test(
      'AC#3 thẻ có nguồn bậc A và người duyệt khác người soạn: phát hành',
      () {
        expect(PublishGate.isPublishable(_card(tiers: [SourceTier.a])), isTrue);
      },
    );

    test('AC#3 thẻ có nguồn bậc B: phát hành', () {
      expect(PublishGate.isPublishable(_card(tiers: [SourceTier.b])), isTrue);
    });

    test('AC#3 TC13 thẻ chỉ có nguồn bậc C: bị loại (noQualifiedSource)', () {
      final card = _card(tiers: [SourceTier.c]);
      expect(PublishGate.isPublishable(card), isFalse);
      expect(PublishGate.rejections(card), [
        PublishRejection.noQualifiedSource,
      ]);
    });

    test('AC#3 thẻ chỉ có nguồn bậc D: bị loại', () {
      expect(PublishGate.isPublishable(_card(tiers: [SourceTier.d])), isFalse);
    });

    test('AC#3 thẻ không có nguồn nào: bị loại', () {
      final card = _card(tiers: const []);
      expect(PublishGate.isPublishable(card), isFalse);
      expect(
        PublishGate.rejections(card),
        contains(PublishRejection.noQualifiedSource),
      );
    });

    test('AC#3 ca biên: hai nguồn, một bậc C và một bậc B: vẫn phát hành', () {
      final card = _card(tiers: [SourceTier.c, SourceTier.b]);
      expect(PublishGate.isPublishable(card), isTrue);
      expect(PublishGate.rejections(card), isEmpty);
    });

    test('AC#3 ca biên: bậc B đứng sau nhiều nguồn C, D vẫn phát hành', () {
      expect(
        PublishGate.isPublishable(
          _card(
            tiers: [SourceTier.d, SourceTier.c, SourceTier.c, SourceTier.b],
          ),
        ),
        isTrue,
      );
    });

    test(
      'AC#3 thẻ tự duyệt (reviewed_by == author): bị loại (selfReviewed)',
      () {
        final card = _card(
          author: 'tv1',
          reviewedBy: 'tv1',
          tiers: [SourceTier.a],
        );
        expect(PublishGate.isPublishable(card), isFalse);
        expect(PublishGate.rejections(card), [PublishRejection.selfReviewed]);
      },
    );

    test(
      'tự duyệt ghi rõ "(tự duyệt)" thì được phát hành (decision-log 05/12)',
      () {
        final card = _card(
          author: 'tv1',
          reviewedBy: 'tv1 ${PublishGate.selfReviewMark}',
          tiers: [SourceTier.b],
        );
        expect(PublishGate.rejections(card), isEmpty);
      },
    );

    test(
      'AC#3 chưa có người duyệt (reviewed_by null): bị loại (noReviewer)',
      () {
        final card = _card(reviewedBy: null, tiers: [SourceTier.a]);
        expect(PublishGate.isPublishable(card), isFalse);
        expect(PublishGate.rejections(card), [PublishRejection.noReviewer]);
      },
    );

    test('AC#3 reviewed_by là chuỗi rỗng coi như chưa có người duyệt', () {
      final card = _card(reviewedBy: '', tiers: [SourceTier.a]);
      expect(PublishGate.isPublishable(card), isFalse);
      expect(PublishGate.rejections(card), [PublishRejection.noReviewer]);
    });

    test('AC#3 vừa thiếu nguồn A/B vừa tự duyệt: liệt kê cả hai lý do', () {
      final card = _card(author: 'x', reviewedBy: 'x', tiers: [SourceTier.c]);
      expect(
        PublishGate.rejections(card),
        unorderedEquals([
          PublishRejection.noQualifiedSource,
          PublishRejection.selfReviewed,
        ]),
      );
    });
  });

  // Story 6.1b: thẻ còn khung 'TODO(' (chỗ người soạn điền) bị loại ở mọi trường nội dung.
  // API thêm: PublishRejection.unresolvedTodo (giá trị enum mới, thêm vào cuối enum).
  group('PublishGate TODO(người soạn) - story 6.1b', () {
    const todo = 'TODO(người soạn): điền nội dung.';
    final base = _card(tiers: [SourceTier.a]);

    Card variant({
      String? title,
      String? answer,
      List<String>? questions,
      String? regional,
      String? locator,
    }) => Card(
      id: base.id,
      topic: base.topic,
      title: title ?? base.title,
      answer: answer ?? base.answer,
      author: base.author,
      reviewedBy: base.reviewedBy,
      citations: [
        Citation(
          source: base.citations.single.source,
          locator: locator ?? base.citations.single.locator,
        ),
      ],
      sampleQuestions: questions ?? base.sampleQuestions,
      regionalNotes: regional,
      revisions: base.revisions,
    );

    test('AC#3 TC-6.1b-09 thẻ sạch TODO vẫn phát hành (đối chứng)', () {
      expect(
        PublishGate.isPublishable(variant(regional: 'ghi chú vùng')),
        isTrue,
      );
    });

    final cases = <String, Card>{
      'title': variant(title: todo),
      'answer': variant(answer: todo),
      'sample_questions': variant(questions: ['câu 1', todo, 'câu 3']),
      'regional_notes': variant(regional: todo),
      'locator của citation': variant(locator: todo),
      'TODO( giữa câu': variant(answer: 'Phần đầu. TODO(người soạn) phần sau.'),
    };
    cases.forEach((field, card) {
      test('AC#3 TC-6.1b-10 TODO ở $field: bị loại (unresolvedTodo)', () {
        expect(PublishGate.isPublishable(card), isFalse);
        expect(PublishGate.rejections(card), [PublishRejection.unresolvedTodo]);
      });
    });

    test('AC#3 TC-6.1b-11 TODO cộng thiếu nguồn A/B: liệt kê cả hai lý do', () {
      final card = Card(
        id: 'x',
        topic: 't',
        title: 'Thẻ',
        answer: todo,
        author: 'a',
        reviewedBy: 'b',
        citations: [
          Citation(source: _src('s', SourceTier.c), locator: 'tr. 1'),
        ],
        sampleQuestions: const ['câu 1'],
        revisions: const [],
      );
      expect(
        PublishGate.rejections(card),
        unorderedEquals([
          PublishRejection.noQualifiedSource,
          PublishRejection.unresolvedTodo,
        ]),
      );
    });

    test('AC#3 TC-6.1b-12 partition đưa thẻ TODO vào rejected kèm lý do', () {
      final report = PublishGate.partition([base, variant(answer: todo)]);
      expect(report.published, hasLength(1));
      expect(report.rejected.single.reasons, [PublishRejection.unresolvedTodo]);
    });
  });

  group('PublishGate.partition', () {
    test('AC#3 tách thẻ phát hành và thẻ bị loại, giữ thứ tự, kèm lý do', () {
      final ok = _card(id: 'ok', tiers: [SourceTier.a]);
      final onlyC = _card(id: 'only-c', tiers: [SourceTier.c]);
      final self = _card(
        id: 'self',
        author: 'a',
        reviewedBy: 'a',
        tiers: [SourceTier.b],
      );
      final mixed = _card(id: 'mixed', tiers: [SourceTier.c, SourceTier.b]);

      final report = PublishGate.partition([ok, onlyC, self, mixed]);

      expect(report.published.map((c) => c.id), ['ok', 'mixed']);
      expect(report.rejected.map((r) => r.card.id), ['only-c', 'self']);
      expect(report.rejected[0].reasons, [PublishRejection.noQualifiedSource]);
      expect(report.rejected[1].reasons, [PublishRejection.selfReviewed]);
    });

    test('AC#3 danh sách rỗng: không phát hành, không loại', () {
      final report = PublishGate.partition(const <Card>[]);
      expect(report.published, isEmpty);
      expect(report.rejected, isEmpty);
    });
  });

  // Phản biện gói T1: TODO ở người soạn, người duyệt, nguồn; tự duyệt khác hoa thường, khoảng trắng.
  group('PublishGate TODO ở người và nguồn, tự duyệt', () {
    Card card({
      String author = 'Người soạn',
      String? reviewedBy = 'Người duyệt',
      String title = 'Sách thử',
    }) => Card(
      id: 'c',
      topic: 'thu-nghiem',
      title: 'Thẻ thử',
      answer: 'Nội dung thử.',
      author: author,
      reviewedBy: reviewedBy,
      citations: [
        Citation(
          source: Source(
            id: 's',
            tier: SourceTier.a,
            title: title,
            publisher: 'NXB thử',
          ),
          locator: 'tr. 1',
        ),
      ],
      sampleQuestions: const ['câu 1', 'câu 2', 'câu 3'],
      revisions: const [],
    );

    test('đối chứng: thẻ sạch phát hành', () {
      expect(PublishGate.isPublishable(card()), isTrue);
    });

    for (final (what, c) in [
      ('author', card(author: 'TODO(người soạn)')),
      ('reviewed_by', card(reviewedBy: 'TODO(người duyệt)')),
      ('tên nguồn', card(title: 'TODO(người soạn): tên sách')),
    ]) {
      test('TODO ở $what: bị loại (unresolvedTodo)', () {
        expect(PublishGate.rejections(c), [PublishRejection.unresolvedTodo]);
      });
    }

    test('người duyệt trùng người soạn khi khác hoa thường, khoảng trắng', () {
      expect(
        PublishGate.rejections(
          card(author: 'Trần Hữu Tài', reviewedBy: '  trần  hữu TÀI '),
        ),
        [PublishRejection.selfReviewed],
      );
    });
  });

  // PKG-K QA độc lập (6.1 AC#3, BR-08): người duyệt chỉ khoảng trắng, tự duyệt khác dấu, TODO ở nhà xuất bản.
  // Tên người là nhân vật hư cấu của sample_family.
  group('PKG-K cổng phát hành ca biên', () {
    Card card({
      String author = 'Đỗ Thị Lan',
      String? reviewedBy = 'Võ Văn Tùng',
      String publisher = 'NXB thử',
    }) => Card(
      id: 'c',
      topic: 'thu-nghiem',
      title: 'Thẻ thử',
      answer: 'Nội dung thử.',
      author: author,
      reviewedBy: reviewedBy,
      citations: [
        Citation(
          source: Source(
            id: 's',
            tier: SourceTier.b,
            title: 'Sách thử',
            publisher: publisher,
          ),
          locator: 'tr. 1',
        ),
      ],
      sampleQuestions: const ['câu 1', 'câu 2', 'câu 3'],
      revisions: const [],
    );

    test('AC#3 đối chứng: hai người khác nhau thì phát hành', () {
      expect(PublishGate.rejections(card()), isEmpty);
      expect(
        PublishGate.rejections(card(reviewedBy: 'Đỗ Thị Lành')),
        isEmpty,
        reason: 'tên dài hơn là người khác',
      );
    });

    for (final r in ['', '   ', '\t\n', '\u{A0}']) {
      test(
        'AC#3 người duyệt chỉ khoảng trắng ${r.codeUnits}: chỉ noReviewer',
        () {
          expect(PublishGate.rejections(card(reviewedBy: r)), [
            PublishRejection.noReviewer,
          ]);
        },
      );
    }

    test('AC#3 người soạn và người duyệt cùng rỗng: noReviewer, không selfReviewed', () {
      expect(PublishGate.rejections(card(author: '  ', reviewedBy: '  ')), [
        PublishRejection.noReviewer,
      ]);
    });

    for (final r in [
      'Do Thi Lan',
      'ĐỖ THỊ LAN',
      'đỗ thị lan',
      'Đo\u{302}\u{303} Thi\u{323} Lan', // NFD
    ]) {
      test(
        'AC#3 tự duyệt khác dấu, hoa thường, NFC/NFD: "$r" là selfReviewed',
        () {
          expect(PublishGate.rejections(card(reviewedBy: r)), [
            PublishRejection.selfReviewed,
          ]);
          expect(PublishGate.samePerson(r, 'Đỗ Thị Lan'), isTrue);
        },
      );
    }

    test('AC#3 TODO ở nhà xuất bản của nguồn: unresolvedTodo', () {
      expect(
        PublishGate.rejections(card(publisher: 'TODO(người soạn): tên NXB')),
        [PublishRejection.unresolvedTodo],
      );
    });

    test('AC#3 TODO ở người soạn và người duyệt trùng nhau: đủ hai lý do', () {
      expect(
        PublishGate.rejections(
          card(author: 'TODO(người soạn)', reviewedBy: 'TODO(người soạn)'),
        ),
        [PublishRejection.selfReviewed, PublishRejection.unresolvedTodo],
      );
    });
  });

  // PKG-K QA cuối (6.1 AC#3): cổng bắt TODO đứng thành từ, không chỉ dạng 'TODO('.
  group('PKG-K TODO đứng thành từ', () {
    Card withAnswer(String answer) => Card(
      id: 'c',
      topic: 'thu-nghiem',
      title: 'Thẻ thử',
      answer: answer,
      author: 'Đỗ Thị Lan',
      reviewedBy: 'Võ Văn Tùng',
      citations: [Citation(source: _src('s', SourceTier.a), locator: 'tr. 1')],
      sampleQuestions: const ['câu 1', 'câu 2', 'câu 3'],
      revisions: const [],
    );

    for (final t in ['TODO: viết sau', 'TODO (người soạn)']) {
      test('AC#3 "$t": bị loại (unresolvedTodo)', () {
        expect(PublishGate.rejections(withAnswer(t)), [
          PublishRejection.unresolvedTodo,
        ]);
      });
    }

    for (final t in ['TODOS', 'xTODO']) {
      test('AC#3 đối chứng "$t" không phải TODO đứng riêng: phát hành', () {
        expect(PublishGate.rejections(withAnswer(t)), isEmpty);
      });
    }
  });
}
