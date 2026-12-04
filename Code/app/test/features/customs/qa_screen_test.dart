// Story 6.4 · AC#4: hỏi đáp hiện đúng ba nhánh của QaService (Answer, Suggestions,
// lỗi không nguồn) + thông báo từ chối. TC13, TC14. RED: chưa có ui/qa_screen.dart.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/failure_messages.dart';
import 'package:nepnha/features/customs/ui/customs_screen.dart';
import 'package:nepnha/features/customs/ui/qa_screen.dart';
import 'package:nepnha_core/nepnha_core.dart';

import 'content_db_fixture.dart';
import 'customs_harness.dart';

Future<void> _ask(WidgetTester t, String q) async {
  await t.enterText(find.byKey(const Key('qa-input')), q);
  await t.tap(find.byKey(const Key('qa-submit')));
  await t.pumpAndSettle();
}

Future<void> _pumpQa(
  WidgetTester t, {
  List<FxCard>? cards,
  List<String>? refusal,
}) => pumpCustoms(
  t,
  const QaScreen(),
  repo: fixtureRepo(
    cards: cards ?? fixtureCards,
    refusalTerms: refusal ?? fixtureRefusalTerms,
  ),
);

void _expectOnly(String key) {
  for (final k in [
    'qa-answer',
    'qa-refused',
    'qa-no-source',
    'qa-suggestion-0',
  ]) {
    expect(
      find.byKey(Key(k)),
      k == key ? findsOneWidget : findsNothing,
      reason: k,
    );
  }
}

void main() {
  testWidgets('AC#4 vào được màn hỏi đáp từ ô vào ở màn Phong tục', (t) async {
    await pumpCustoms(t, const CustomsScreen(), repo: fixtureRepo());
    await t.ensureVisible(find.byKey(const Key('customs-qa-entry')));
    await t.tap(find.byKey(const Key('customs-qa-entry')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('qa-input')), findsOneWidget);
    expect(find.byKey(const Key('qa-submit')), findsOneWidget);
    expect(find.byKey(const Key('qa-answer')), findsNothing);
  });

  testWidgets('AC#4 nhánh Answer: hiện thẻ kèm nguồn, bấm mở được thẻ', (
    t,
  ) async {
    await _pumpQa(t);
    await _ask(t, 'Bàn thờ thử đặt ở đâu?');
    _expectOnly('qa-answer');
    final txt = textOf(t, 'qa-answer');
    expect(txt, contains('Trả lời thử số 1'));
    expect(txt, contains('Nguồn thử A'));
    await t.tap(find.byKey(const Key('qa-answer')));
    await t.pumpAndSettle();
    expect(
      t.widget<Text>(find.byKey(const Key('card-title'))).data,
      'Thẻ thử bàn thờ một',
    );
  });

  testWidgets('AC#4 hỏi không dấu, thiếu dấu hỏi: vẫn ra đúng thẻ', (t) async {
    await _pumpQa(t);
    await _ask(t, 'ban tho thu dat o dau');
    _expectOnly('qa-answer');
    expect(textOf(t, 'qa-answer'), contains('Trả lời thử số 1'));
  });

  testWidgets(
    'AC#4 nhánh Suggestions: tối đa 3 câu gợi ý, bấm gợi ý thì hỏi câu đó',
    (t) async {
      await _pumpQa(t);
      await _ask(t, 'bàn thờ nhìn ra sao');
      _expectOnly('qa-suggestion-0');
      expect(find.byKey(const Key('qa-suggestion-3')), findsNothing);
      final text = textOf(t, 'qa-suggestion-0');
      expect(text, isNotEmpty);
      await t.tap(find.byKey(const Key('qa-suggestion-0')));
      await t.pumpAndSettle();
      _expectOnly('qa-answer');
      expect(find.byKey(const Key('qa-suggestion-0')), findsNothing);
    },
  );

  testWidgets(
    'AC#4 TC13 câu về thẻ chưa phát hành: qa-no-source với thông báo của NoSourcedAnswer',
    (t) async {
      await _pumpQa(t);
      // Không chung từ phổ biến (thử, là, gì) với câu mẫu nào: Dice < 0,34 -> không gợi ý.
      await _ask(t, 'Nghi lễ chưa phát hành');
      _expectOnly('qa-no-source');
      expect(
        find.descendant(
          of: find.byKey(const Key('qa-no-source')),
          matching: find.text(failureMessage(const NoSourcedAnswer())),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'AC#4 TC14 "Cách cúng sao giải hạn?" bị từ chối với thông báo của RefusedTopic',
    (t) async {
      await _pumpQa(t);
      await _ask(t, 'Cách cúng sao giải hạn?');
      _expectOnly('qa-refused');
      expect(
        find.descendant(
          of: find.byKey(const Key('qa-refused')),
          matching: find.text(failureMessage(const RefusedTopic())),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('AC#4 từ chối cả khi gõ không dấu; có nút mở thẻ ranh giới', (
    t,
  ) async {
    await _pumpQa(t);
    await _ask(t, 'cach cung sao giai han');
    _expectOnly('qa-refused');
    await t.tap(find.byKey(const Key('qa-refused-open-card')));
    await t.pumpAndSettle();
    expect(
      t.widget<Text>(find.byKey(const Key('card-title'))).data,
      'Thẻ thử ranh giới nội dung',
    );
  });

  testWidgets(
    'AC#4 thẻ ranh giới không có trong DB: vẫn từ chối nhưng không có nút mở thẻ',
    (t) async {
      await _pumpQa(
        t,
        cards: [
          for (final c in fixtureCards)
            if (c.id != fixtureBoundaryId) c,
        ],
      );
      await _ask(t, 'Xem ngày tốt để cúng');
      _expectOnly('qa-refused');
      expect(find.byKey(const Key('qa-refused-open-card')), findsNothing);
    },
  );

  testWidgets(
    'AC#4 danh sách từ khóa từ chối lấy từ DB: bảng refusal_term rỗng thì không từ chối',
    (t) async {
      await _pumpQa(t, refusal: const []);
      await _ask(t, 'Cách cúng sao giải hạn?');
      expect(find.byKey(const Key('qa-refused')), findsNothing);
      expect(find.byKey(const Key('qa-no-source')), findsOneWidget);
    },
  );

  testWidgets(
    'AC#4 ô hỏi trống hoặc toàn khoảng trắng: báo chưa có câu trả lời có nguồn, không lỗi',
    (t) async {
      await _pumpQa(t);
      await _ask(t, '');
      _expectOnly('qa-no-source');
      await _ask(t, '     ');
      _expectOnly('qa-no-source');
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'AC#4 ký tự đặc biệt và câu rất dài: không ném lỗi, ra qa-no-source',
    (t) async {
      await _pumpQa(t);
      for (final q in [
        '"*-:NEAR(',
        '???',
        "'; DROP TABLE card;--",
        '😀😀',
        'zzz ' * 1000,
      ]) {
        await _ask(t, q);
        expect(t.takeException(), isNull, reason: q);
        _expectOnly('qa-no-source');
      }
    },
  );

  testWidgets('AC#4 hỏi câu mới thì kết quả cũ biến mất', (t) async {
    await _pumpQa(t);
    await _ask(t, 'Bàn thờ thử đặt ở đâu?');
    _expectOnly('qa-answer');
    await _ask(t, 'Cách cúng sao giải hạn?');
    _expectOnly('qa-refused');
    await _ask(t, 'xyz qwv khác hoàn toàn');
    _expectOnly('qa-no-source');
  });

  testWidgets(
    'AC#4 DB rỗng: hỏi gì cũng ra thông báo không có nguồn, không sập',
    (t) async {
      await _pumpQa(t, cards: const [], refusal: const []);
      await _ask(t, 'Bàn thờ thử đặt ở đâu?');
      _expectOnly('qa-no-source');
    },
  );

  testWidgets(
    'AC#4 lỗi mở dữ liệu: màn hỏi đáp không lộ chuỗi kỹ thuật và không ném lỗi',
    (t) async {
      await pumpCustoms(t, const QaScreen(), error: true);
      // L1 (G1): phải hỏi thì nhánh lỗi mới chạy; trước đây test không hỏi nên không thể FAIL.
      await _ask(t, 'Bàn thờ thử đặt ở đâu?');
      _expectOnly('qa-error'); // không nhánh nào trong bốn nhánh thường hiện
      expect(find.byKey(const Key('qa-error')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('qa-error')),
          matching: find.text(failureMessage(Unknown(StateError('x')))),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('hong-ky-thuat'), findsNothing);
      expect(find.textContaining('StateError'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'AC#4 không override provider: pumpAndSettle dừng được, không ném lỗi',
    (t) async {
      await t.pumpWidget(
        const ProviderScope(child: MaterialApp(home: QaScreen())),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    },
  );
}
