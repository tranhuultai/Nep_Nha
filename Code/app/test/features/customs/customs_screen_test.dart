// Story 6.4 · AC#2 (tìm có dấu/không dấu TC12, lọc 6 chủ đề) + trạng thái rỗng/lỗi/đang tải.
// RED: chưa có ui/customs_screen.dart và provider contentReaderProvider.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/features/customs/ui/customs_screen.dart';

import 'content_db_fixture.dart';
import 'customs_harness.dart';

const _topics = {
  'tho-cung-to-tien': 'Thờ cúng tổ tiên',
  'van-khan': 'Văn khấn',
  'xung-ho': 'Cách xưng hô',
  'le-vat': 'Lễ vật',
  'ban-tho': 'Bàn thờ',
  'le-tet': 'Lễ tết',
};

Future<void> _search(WidgetTester t, String q) async {
  await t.enterText(find.byKey(const Key('customs-search')), q);
  await t.pumpAndSettle();
}

Future<void> _topic(WidgetTester t, String slug) async {
  final f = find.byKey(Key('customs-topic-$slug'));
  await t.ensureVisible(f);
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  testWidgets(
    'AC#2 màn gốc có đúng một Key stub-customs, ô tìm, chip Tất cả + 6 chủ đề',
    (t) async {
      await pumpCustoms(t, const CustomsScreen(), repo: fixtureRepo());
      expect(find.byKey(const Key('stub-customs')), findsOneWidget);
      expect(find.byKey(const Key('customs-search')), findsOneWidget);
      expect(find.byKey(const Key('customs-qa-entry')), findsOneWidget);
      expect(find.byKey(const Key('customs-topic-all')), findsOneWidget);
      for (final e in _topics.entries) {
        final chip = find.byKey(Key('customs-topic-${e.key}'));
        expect(chip, findsOneWidget, reason: e.key);
        expect(
          find.descendant(of: chip, matching: find.text(e.value)),
          findsOneWidget,
        );
      }
      expect(find.text('Phong tục Việt Nam'), findsOneWidget);
      expect(find.byKey(const Key('customs-error')), findsNothing);
      expect(find.byKey(const Key('customs-empty')), findsNothing);
    },
  );

  testWidgets(
    'AC#2 mở đầu hiện mọi thẻ theo tiêu đề, mỗi thẻ có chủ đề, bậc nguồn, tiêu đề, trích, nguồn',
    (t) async {
      await pumpCustoms(t, const CustomsScreen(), repo: fixtureRepo());
      expect(shownCardIds(t), fixtureIdsByTitle);
      final txt = textOf(t, 'customs-card-card-ban-tho-1');
      expect(txt, contains('Bàn thờ')); // nhãn chủ đề
      expect(txt, contains('Nguồn bậc A'));
      expect(txt, contains('Thẻ thử bàn thờ một'));
      expect(txt, contains('Trả lời thử số 1'));
      expect(txt, contains('Nguồn thử A'));
      // Thẻ nguồn bậc B, năm NULL: không in chữ "null".
      final b = textOf(t, 'customs-card-card-van-khan-1');
      expect(b, contains('Nguồn bậc B'));
      expect(b.toLowerCase(), isNot(contains('null')));
    },
  );

  testWidgets('AC#2 TC12 gõ "ban tho" và "bàn thờ" ra cùng danh sách', (
    t,
  ) async {
    await pumpCustoms(t, const CustomsScreen(), repo: fixtureRepo());
    await _search(t, 'bàn thờ');
    final accented = shownCardIds(t);
    expect(accented, unorderedEquals(['card-ban-tho-1', 'card-ban-tho-2']));
    await _search(t, 'ban tho');
    expect(shownCardIds(t), accented);
    await _search(t, 'BAN THỜ ');
    expect(shownCardIds(t), accented);
  });

  testWidgets(
    'AC#2 lọc từng chủ đề chỉ hiện thẻ của chủ đề đó; Tất cả hiện lại đủ',
    (t) async {
      await pumpCustoms(t, const CustomsScreen(), repo: fixtureRepo());
      await _topic(t, 'ban-tho');
      expect(shownCardIds(t), ['card-ban-tho-2', 'card-ban-tho-1']);
      await _topic(t, 'van-khan');
      expect(shownCardIds(t), ['card-van-khan-1']);
      for (final slug in _topics.keys) {
        await _topic(t, slug);
        expect(shownCardIds(t), isNotEmpty, reason: slug);
      }
      await _topic(t, 'all');
      expect(shownCardIds(t), fixtureIdsByTitle);
    },
  );

  testWidgets('AC#2 tìm kết hợp chủ đề; đổi chủ đề giữ chữ đã gõ', (t) async {
    await pumpCustoms(t, const CustomsScreen(), repo: fixtureRepo());
    await _search(t, 'ban tho');
    await _topic(t, 'van-khan');
    expect(shownCardIds(t), isEmpty);
    expect(find.byKey(const Key('customs-empty')), findsOneWidget);
    await _topic(t, 'ban-tho');
    expect(shownCardIds(t), hasLength(2));
    expect(find.byKey(const Key('customs-empty')), findsNothing);
  });

  testWidgets('AC#2 xóa chữ tìm thì danh sách đầy đủ trở lại', (t) async {
    await pumpCustoms(t, const CustomsScreen(), repo: fixtureRepo());
    await _search(t, 'ban tho');
    await _search(t, '');
    expect(shownCardIds(t), fixtureIdsByTitle);
  });

  testWidgets(
    'AC#2 không có kết quả: hiện customs-empty, không phải customs-error',
    (t) async {
      await pumpCustoms(t, const CustomsScreen(), repo: fixtureRepo());
      await _search(t, 'zzzqqq');
      expect(find.byKey(const Key('customs-empty')), findsOneWidget);
      expect(find.byKey(const Key('customs-error')), findsNothing);
      expect(shownCardIds(t), isEmpty);
    },
  );

  testWidgets(
    'AC#2 ký tự đặc biệt và chuỗi dài trong ô tìm: không ném lỗi, không hiện lỗi',
    (t) async {
      await pumpCustoms(t, const CustomsScreen(), repo: fixtureRepo());
      for (final q in [
        '"*-:NEAR(',
        '***',
        '"',
        "ban' OR 1=1 --",
        '😀',
        'ban tho ' * 400,
      ]) {
        await _search(t, q);
        expect(t.takeException(), isNull, reason: q);
        expect(find.byKey(const Key('customs-error')), findsNothing, reason: q);
      }
      await _search(t, '');
      expect(shownCardIds(t), fixtureIdsByTitle);
    },
  );

  testWidgets(
    'AC#2 DB rỗng (content.db thật hiện 0 thẻ): trạng thái rỗng tử tế, vẫn có ô tìm và chip',
    (t) async {
      await pumpCustoms(
        t,
        const CustomsScreen(),
        repo: fixtureRepo(cards: const [], refusalTerms: const []),
      );
      expect(find.byKey(const Key('customs-empty')), findsOneWidget);
      expect(find.byKey(const Key('customs-error')), findsNothing);
      expect(find.byKey(const Key('customs-search')), findsOneWidget);
      expect(find.byKey(const Key('customs-topic-all')), findsOneWidget);
      expect(find.byKey(const Key('stub-customs')), findsOneWidget);
    },
  );

  testWidgets(
    'AC#2 lỗi mở dữ liệu: customs-error với câu tiếng Việt, không lộ chuỗi kỹ thuật',
    (t) async {
      await pumpCustoms(t, const CustomsScreen(), error: true);
      expect(find.byKey(const Key('customs-error')), findsOneWidget);
      expect(find.textContaining('hong-ky-thuat'), findsNothing);
      expect(find.textContaining('StateError'), findsNothing);
      expect(find.textContaining('Exception'), findsNothing);
      expect(find.byKey(const Key('stub-customs')), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'AC#2 đang tải: customs-loading là chữ tĩnh, không vòng quay vô hạn',
    (t) async {
      await pumpCustoms(t, const CustomsScreen(), pending: true);
      await t.pump(const Duration(seconds: 1));
      expect(find.byKey(const Key('customs-loading')), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(find.byKey(const Key('stub-customs')), findsOneWidget);
    },
  );

  testWidgets(
    'AC#2 không override provider (không asset/path_provider): pumpAndSettle dừng, không ném lỗi',
    (t) async {
      await t.pumpWidget(
        const ProviderScope(child: MaterialApp(home: CustomsScreen())),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.byKey(const Key('stub-customs')), findsOneWidget);
    },
  );

  testWidgets(
    'AC#2 chữ cỡ 2x, màn hẹp 360 dp, tiêu đề thẻ rất dài: không tràn khung',
    (t) async {
      t.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(t.platformDispatcher.clearAllTestValues);
      final longTitle = 'Thẻ thử rất dài ' * 20;
      await pumpCustoms(
        t,
        const CustomsScreen(),
        size: const Size(360, 800),
        repo: fixtureRepo(
          cards: [
            FxCard(
              id: 'card-dai',
              topic: 'ban-tho',
              title: longTitle,
              answer: 'Trả lời thử dài ' * 80,
            ),
            fixtureCards[0],
          ],
        ),
      );
      expect(t.takeException(), isNull);
      expect(find.byKey(const Key('customs-card-card-dai')), findsOneWidget);
    },
  );

  testWidgets(
    'AC#2 chip và ô tìm đủ lớn để chạm (>= 48 dp) và có nhãn cho trình đọc màn hình',
    (t) async {
      final h = t.ensureSemantics();
      await pumpCustoms(t, const CustomsScreen(), repo: fixtureRepo());
      for (final k in [
        'customs-topic-all',
        'customs-topic-ban-tho',
        'customs-qa-entry',
        'customs-search',
      ]) {
        final size = t.getSize(find.byKey(Key(k)));
        expect(size.height, greaterThanOrEqualTo(48), reason: k);
      }
      expect(find.bySemanticsLabel(RegExp('Tìm phong tục')), findsWidgets);
      h.dispose();
    },
  );

  testWidgets('AC#2 bấm một thẻ mở chi tiết, quay lại vẫn giữ chữ tìm', (
    t,
  ) async {
    await pumpCustoms(t, const CustomsScreen(), repo: fixtureRepo());
    await _search(t, 'ban tho');
    await t.tap(find.byKey(const Key('customs-card-card-ban-tho-1')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('card-title')), findsOneWidget);
    expect(find.text('Thẻ thử bàn thờ một'), findsWidgets);
    await t.tap(find.byTooltip('Quay lại')); // locale vi: pageBack tìm 'Back'
    await t.pumpAndSettle();
    expect(
      t
          .widget<EditableText>(
            find.descendant(
              of: find.byKey(const Key('customs-search')),
              matching: find.byType(EditableText),
            ),
          )
          .controller
          .text,
      'ban tho',
    );
    expect(shownCardIds(t), hasLength(2));
    expect(find.byKey(const Key('stub-customs')), findsOneWidget);
  });
}
