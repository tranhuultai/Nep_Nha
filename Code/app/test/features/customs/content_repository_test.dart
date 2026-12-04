// ignore_for_file: depend_on_referenced_packages
// Story 6.4 · AC#1 (ContentReader trên content.db), AC#2 (TC12 trong repository),
// AC#5 (tra cứu < 0,3 s p95). RED: chưa có data/content_repository.dart.
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/features/customs/data/content_repository.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:sqlite3/sqlite3.dart';

import 'content_db_fixture.dart';

ContentRepository _repo({
  List<FxCard> cards = fixtureCards,
  List<String> refusal = fixtureRefusalTerms,
  List<FxRitual> rituals = const [],
  String version = 'v1',
}) {
  final r = ContentRepository(
    buildContentDb(
      cards: cards,
      refusalTerms: refusal,
      rituals: rituals,
      version: version,
    ),
  );
  addTearDown(r.close);
  return r;
}

List<String> _ids(List<Card> cards) => [for (final c in cards) c.id];

void main() {
  group('AC#1 ContentRepository cài ContentReader', () {
    test('AC#1 là một ContentReader và đọc được content_version', () {
      final r = _repo(version: 'v-test-7');
      expect(r, isA<ContentReader>());
      expect(r.contentVersion, 'v-test-7');
    });

    test('AC#1 card(id) trả đủ trường: nguồn, vị trí, vùng miền, sửa đổi, câu hỏi mẫu', () {
      final c = _repo().card('card-ban-tho-1');
      expect(c.title, 'Thẻ thử bàn thờ một');
      expect(c.topic, 'ban-tho');
      expect(c.answer, 'Trả lời thử số 1');
      expect(c.author, 'Tác giả thử');
      expect(c.reviewedBy, 'Người duyệt thử');
      expect(c.regionalNotes, 'Ghi chú vùng thử');
      expect(c.sampleQuestions, ['Bàn thờ thử đặt ở đâu?']);
      expect(
        c.citations.map((x) => (x.source.id, x.locator)),
        unorderedEquals([('src-a', 'Điều 5'), ('src-b', 'Trang 7')]),
      );
      final a = c.citations.firstWhere((x) => x.source.id == 'src-a').source;
      expect(a.tier, SourceTier.a);
      expect(a.publisher, 'Nơi ban hành thử');
      expect(a.year, 2001);
      expect(c.revisions.single.date, const SolarDate(2026, 1, 15));
      expect(c.revisions.single.summary, 'Sửa thử');
      expect(c.revisions.single.by, 'Người thử');
    });

    test(
      'AC#1 thẻ thiếu dữ liệu: năm nguồn NULL, không vùng miền, không sửa đổi',
      () {
        final c = _repo().card('card-van-khan-1');
        expect(c.citations.single.source.year, isNull);
        expect(c.citations.single.source.tier, SourceTier.b);
        expect(c.regionalNotes, isNull);
        expect(c.revisions, isEmpty);
      },
    );

    test('AC#1 card(id) không có thì ném StateError; findCard trả null', () {
      final r = _repo();
      expect(() => r.card('khong-co'), throwsStateError);
      expect(r.findCard('khong-co'), isNull);
      expect(r.findCard('card-xung-ho-1')?.title, 'Thẻ thử xưng hô');
    });

    test('AC#1 refusalTerms đọc từ bảng refusal_term, rỗng khi bảng rỗng', () {
      expect(_repo().refusalTerms(), unorderedEquals(fixtureRefusalTerms));
      expect(_repo(refusal: const []).refusalTerms(), isEmpty);
    });

    test('AC#1 ritualTemplates kèm citations từ ritual_citation', () {
      final r = _repo(
        rituals: const [
          FxRitual(
            id: 'rit-1',
            title: 'Mẫu thử 1',
            citations: [('src-b', 'Trang 3'), ('src-a', 'Điều 2')],
          ),
          FxRitual(id: 'rit-2', title: 'Mẫu thử 2', citations: []),
        ],
      );
      final list = r.ritualTemplates();
      expect(list.map((t) => t.id), unorderedEquals(['rit-1', 'rit-2']));
      final t1 = list.firstWhere((t) => t.id == 'rit-1');
      expect(t1.body, 'Nội dung mẫu thử {{danh_xung}}');
      expect(
        t1.citations.map((c) => (c.source.id, c.locator)),
        unorderedEquals([('src-b', 'Trang 3'), ('src-a', 'Điều 2')]),
      );
      expect(list.firstWhere((t) => t.id == 'rit-2').citations, isEmpty);
      expect(_repo().ritualTemplates(), isEmpty);
    });

    test('AC#1 DB rỗng (0 thẻ): mọi truy vấn trả rỗng, không ném lỗi', () {
      final r = _repo(cards: const [], refusal: const []);
      expect(r.browse(), isEmpty);
      expect(r.browse(query: 'ban tho'), isEmpty);
      expect(r.search('ban tho', 'bàn thờ'), isEmpty);
      expect(r.refusalTerms(), isEmpty);
    });

    test(
      'AC#1 close() rồi gọi tiếp thì ném lỗi chứ không treo hay trả sai',
      () {
        final r = ContentRepository(buildContentDb());
        r.close();
        expect(() => r.browse(), throwsA(anything));
      },
    );
  });

  group('AC#2 browse: lọc chủ đề, tìm có dấu hoặc không dấu', () {
    test('AC#2 query rỗng: mọi thẻ, xếp theo tiêu đề', () {
      expect(_ids(_repo().browse()), fixtureIdsByTitle);
    });

    test('AC#2 lọc từng chủ đề trong 6 chủ đề', () {
      final r = _repo();
      expect(_ids(r.browse(topic: 'ban-tho')), [
        'card-ban-tho-2',
        'card-ban-tho-1',
      ]);
      expect(_ids(r.browse(topic: 'tho-cung-to-tien')), [
        fixtureBoundaryId,
        'card-tho-1',
      ]);
      expect(_ids(r.browse(topic: 'van-khan')), ['card-van-khan-1']);
      expect(_ids(r.browse(topic: 'xung-ho')), ['card-xung-ho-1']);
      expect(_ids(r.browse(topic: 'le-vat')), ['card-le-vat-1']);
      expect(_ids(r.browse(topic: 'le-tet')), ['card-le-tet-1']);
      expect(r.browse(topic: 'chu-de-la'), isEmpty);
    });

    test(
      'AC#2 TC12 "ban tho" và "bàn thờ" cho cùng kết quả (kể cả hoa, NFD)',
      () {
        final r = _repo();
        final expected = _ids(r.browse(query: 'bàn thờ'));
        expect(expected, unorderedEquals(['card-ban-tho-1', 'card-ban-tho-2']));
        expect(_ids(r.browse(query: 'ban tho')), expected);
        expect(_ids(r.browse(query: 'BÀN THỜ')), expected);
        expect(_ids(r.browse(query: '  Ban   Tho ')), expected);
        // "bàn thờ" viết tổ hợp (NFD): a + U+0300, o + U+031B + U+0300.
        expect(_ids(r.browse(query: 'bàn thờ')), expected);
        expect(_ids(r.browse(query: 'bàn thờ?')), expected);
      },
    );

    test('AC#2 từ cuối khớp tiền tố, mọi từ phải khớp (AND)', () {
      final r = _repo();
      expect(
        _ids(r.browse(query: 'ban th')),
        unorderedEquals(['card-ban-tho-1', 'card-ban-tho-2']),
      );
      expect(r.browse(query: 'ban cung'), isEmpty);
      expect(
        r.browse(query: 'tho ban'),
        isNotEmpty,
      ); // thứ tự từ không quan trọng
    });

    test(
      'AC#2 khớp cả câu hỏi mẫu, mỗi thẻ chỉ một lần dù khớp nhiều dòng',
      () {
        final r = _repo();
        // "đặt ở đâu" chỉ có trong câu hỏi mẫu của card-ban-tho-1.
        expect(_ids(r.browse(query: 'dat o dau')), ['card-ban-tho-1']);
        // "ban tho" khớp dòng tiêu đề và dòng câu hỏi mẫu của card-ban-tho-1.
        final ids = _ids(r.browse(query: 'ban tho'));
        expect(ids.toSet().length, ids.length);
      },
    );

    test('AC#2 tìm kết hợp lọc chủ đề', () {
      final r = _repo();
      expect(_ids(r.browse(query: 'the', topic: 'le-vat')), ['card-le-vat-1']);
      expect(r.browse(query: 'ban tho', topic: 'van-khan'), isEmpty);
    });

    test('AC#2 không có kết quả: danh sách rỗng', () {
      expect(_repo().browse(query: 'zzzqqq'), isEmpty);
    });

    test('AC#2 ký tự lạ trong ô tìm không làm lỗi cú pháp MATCH', () {
      final r = _repo();
      for (final q in [
        '"',
        '"*',
        '*',
        '-',
        ':',
        'NEAR',
        'near(',
        'a OR',
        'AND',
        '(',
        ')',
        '^ban',
        'ban"tho',
        "ban' tho",
        r'\',
        '%',
        '_',
        ';--',
        '😀',
        '\u0000',
        'ban:tho',
        '***',
        '- - -',
      ]) {
        expect(() => r.browse(query: q), returnsNormally, reason: 'query=$q');
      }
      // Chuỗi chỉ gồm ký tự lạ không được làm mất danh sách của lần tìm sau.
      expect(_ids(r.browse(query: 'ban tho')), isNotEmpty);
    });

    test('AC#2 chuỗi rất dài (5000 ký tự) không lỗi', () {
      final r = _repo();
      expect(() => r.browse(query: 'ban tho ' * 700), returnsNormally);
      expect(() => r.browse(query: 'a' * 5000), returnsNormally);
    });
  });

  group('AC#4 search (port ContentReader): điểm Dice trên tập từ', () {
    test(
      'AC#4 câu trùng một câu hỏi mẫu (kể cả dấu ? và hoa thường) điểm 1,0',
      () {
        final hits = _repo().search(
          'ban tho thu dat o dau?',
          'Bàn thờ thử đặt ở đâu?',
        );
        expect(hits.first.cardId, 'card-ban-tho-1');
        expect(hits.first.score, closeTo(1.0, 1e-9));
        expect(hits.first.question, 'Bàn thờ thử đặt ở đâu?'); // chữ có dấu
      },
    );

    test('AC#4 điểm là hệ số Dice 2|Q∩C|/(|Q|+|C|), mỗi thẻ một dòng điểm cao nhất', () {
      // Q={ban,tho,nhin,ra,sao}; tiêu đề {the,thu,ban,tho,mot}: 2*2/10 = 0,4;
      // câu hỏi mẫu {ban,tho,thu,dat,o,dau}: 2*2/11 < 0,4 nên giữ tiêu đề.
      final hits = _repo().search('ban tho nhin ra sao', 'bàn thờ nhìn ra sao');
      // Ứng viên là FTS5 OR các từ: card-tho-1 chung 'tho', tiêu đề {the,thu,tho,cung}: 2/9.
      expect(
        hits.map((h) => h.cardId),
        unorderedEquals(['card-ban-tho-1', 'card-ban-tho-2', 'card-tho-1']),
      );
      for (final h in hits) {
        expect(
          h.score,
          closeTo(h.cardId == 'card-tho-1' ? 2 / 9 : 0.4, 1e-9),
          reason: h.cardId,
        );
      }
      expect(
        hits.firstWhere((h) => h.cardId == 'card-ban-tho-1').question,
        'Thẻ thử bàn thờ một',
      );
      expect(
        hits.firstWhere((h) => h.cardId == 'card-ban-tho-2').question,
        'Thẻ thử bàn thờ hai',
      );
    });

    test('AC#4 mọi điểm trong 0..1 và tôn trọng limit', () {
      final r = _repo();
      final all = r.search('the thu', 'thẻ thử');
      expect(all.length, greaterThan(2));
      for (final h in all) {
        expect(h.score, inInclusiveRange(0.0, 1.0));
      }
      expect(r.search('the thu', 'thẻ thử', limit: 2), hasLength(2));
    });

    test('AC#4 câu không liên quan: không có ứng viên', () {
      expect(_repo().search('zzz qqq', 'zzz qqq'), isEmpty);
    });

    test('AC#4 ký tự lạ và chuỗi rỗng không ném lỗi', () {
      final r = _repo();
      for (final q in [
        '',
        '   ',
        '"',
        '*',
        '-',
        ':',
        'NEAR',
        'ban "tho" -*:',
        '???',
      ]) {
        expect(() => r.search(q, q), returnsNormally, reason: 'q=$q');
      }
      expect(r.search('', ''), isEmpty);
    });

    test('AC#4 QaService + ContentRepository: câu mẫu ra Answer, câu lạ ra NoSourcedAnswer', () {
      final r = _repo();
      final svc = QaService(r, RefusalFilter(r.refusalTerms()));
      final ok = svc.ask('Bàn thờ thử đặt ở đâu?');
      expect((ok as Ok<QaReply>).value, isA<Answer>());
      expect(svc.ask('xyz qwv hoàn toàn khác'), isA<Err<QaReply>>());
      final refused = svc.ask('Cách cúng sao giải hạn?') as Ok<QaReply>;
      expect(refused.value, isA<Refused>());
    });
  });

  group('AC#5 tra cứu < 0,3 s (p95)', () {
    test('AC#5 p95 của browse và search trên 600 thẻ dưới 300 ms', () {
      final cards = [
        for (var i = 0; i < 600; i++)
          FxCard(
            id: 'perf-$i',
            topic: const [
              'ban-tho',
              'van-khan',
              'xung-ho',
              'le-vat',
              'le-tet',
              'tho-cung-to-tien',
            ][i % 6],
            title: 'Thẻ thử số $i bàn thờ mục ${i % 17}',
            questions: [
              'Câu hỏi thử $i về bàn thờ ở đâu?',
              'Câu hỏi thử khác $i thế nào?',
              'Bao giờ thì thử $i?',
            ],
          ),
      ];
      final r = _repo(cards: cards);
      final queries = [
        'ban tho',
        'bàn thờ',
        'cau hoi',
        'the thu so 3',
        'zzz',
        'ban',
      ];

      List<int> measure(void Function(String q) run) {
        final ms = <int>[];
        for (var round = 0; round < 20; round++) {
          for (final q in queries) {
            final sw = Stopwatch()..start();
            run(q);
            ms.add(sw.elapsedMilliseconds);
          }
        }
        ms.sort();
        return ms;
      }

      final b = measure((q) => r.browse(query: q));
      final s = measure((q) => r.search(TextNormalizer.plain(q), q));
      int p95(List<int> v) => v[(v.length * 0.95).ceil() - 1];
      // ignore: avoid_print
      print('AC#5 p95 browse=${p95(b)} ms, search=${p95(s)} ms (600 thẻ)');
      expect(p95(b), lessThan(300));
      expect(p95(s), lessThan(300));
    });
  });

  test(
    'ContentRepository có thể mở trực tiếp từ Database (không phụ thuộc open)',
    () {
      final db = sqlite3.openInMemory();
      populateContentDb(db, cards: const []);
      final r = ContentRepository(db);
      expect(r.browse(), isEmpty);
      r.close();
    },
  );
}
