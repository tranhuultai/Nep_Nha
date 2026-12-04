// Story 6.4 · AC#3: thẻ hiện bậc nguồn, tài liệu, nơi ban hành/NXB, năm, trang/điều;
// khác biệt vùng miền; lịch sử chỉnh sửa. RED: chưa có ui/card_detail_screen.dart.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/features/customs/ui/customs_screen.dart';

import 'content_db_fixture.dart';
import 'customs_harness.dart';

Future<void> _open(
  WidgetTester t,
  String id, {
  List<FxCard>? cards,
  Size? size,
}) async {
  await pumpCustoms(
    t,
    const CustomsScreen(),
    repo: fixtureRepo(cards: cards ?? fixtureCards),
    size: size ?? const Size(480, 2400),
  );
  await t.ensureVisible(find.byKey(Key('customs-card-$id')));
  await t.tap(find.byKey(Key('customs-card-$id')));
  await t.pumpAndSettle();
}

void main() {
  testWidgets(
    'AC#3 chi tiết thẻ nguồn bậc A: bậc, tài liệu, nơi ban hành, năm, điều',
    (t) async {
      await _open(t, 'card-ban-tho-1');
      expect(
        t.widget<Text>(find.byKey(const Key('card-title'))).data,
        'Thẻ thử bàn thờ một',
      );
      expect(
        t.widget<Text>(find.byKey(const Key('card-answer'))).data,
        'Trả lời thử số 1',
      );
      final s0 = textOf(t, 'card-source-0');
      expect(s0.toLowerCase(), contains('bậc a'));
      expect(s0, contains('Nguồn thử A'));
      expect(s0, contains('Nơi ban hành thử'));
      expect(s0, contains('2001'));
      expect(s0, contains('Điều 5'));
    },
  );

  testWidgets(
    'AC#3 thẻ có hai nguồn: card-source-0 và card-source-1, bậc B đủ trang',
    (t) async {
      await _open(t, 'card-ban-tho-1');
      expect(find.byKey(const Key('card-source-1')), findsOneWidget);
      expect(find.byKey(const Key('card-source-2')), findsNothing);
      final s1 = textOf(t, 'card-source-1');
      expect(s1.toLowerCase(), contains('bậc b'));
      expect(s1, contains('Nguồn thử B'));
      expect(s1, contains('Nhà xuất bản thử'));
      expect(s1, contains('Trang 7'));
    },
  );

  testWidgets(
    'AC#3 khác biệt vùng miền và lịch sử chỉnh sửa hiện đủ nội dung',
    (t) async {
      await _open(t, 'card-ban-tho-1');
      expect(textOf(t, 'card-regional'), contains('Ghi chú vùng thử'));
      final r0 = textOf(t, 'card-revision-0');
      expect(r0, contains('Sửa thử'));
      expect(r0, contains('2026'));
      expect(r0, contains('Người thử'));
    },
  );

  testWidgets(
    'AC#3 thiếu dữ liệu: năm NULL không in "null"; không vùng miền, không sửa đổi thì không hiện mục rỗng',
    (t) async {
      await _open(t, 'card-van-khan-1');
      final s0 = textOf(t, 'card-source-0');
      expect(s0, contains('Nguồn thử B'));
      expect(s0, contains('Trang 12'));
      expect(s0.toLowerCase(), isNot(contains('null')));
      expect(find.byKey(const Key('card-regional')), findsNothing);
      expect(find.byKey(const Key('card-revision-0')), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'AC#3 nhiều lần sửa: mọi lần đều hiện, lần mới nhất ở trên cùng',
    (t) async {
      final cards = [
        const FxCard(
          id: 'card-sua',
          topic: 'van-khan',
          title: 'Thẻ thử sửa nhiều lần',
          revisions: [
            FxRevision('2025-03-02', 'Sửa thử cũ'),
            FxRevision('2026-02-20', 'Sửa thử mới'),
          ],
        ),
      ];
      await _open(t, 'card-sua', cards: cards);
      expect(textOf(t, 'card-revision-0'), contains('Sửa thử mới'));
      expect(textOf(t, 'card-revision-1'), contains('Sửa thử cũ'));
      expect(find.byKey(const Key('card-revision-2')), findsNothing);
      expect(
        textOf(t, 'card-revision-0').toLowerCase(),
        isNot(contains('null')),
      );
    },
  );

  testWidgets(
    'AC#3 tiêu đề và trả lời rất dài, chữ 2x, màn 360 dp: cuộn được, không tràn khung',
    (t) async {
      t.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(t.platformDispatcher.clearAllTestValues);
      final cards = [
        FxCard(
          id: 'card-dai',
          topic: 'ban-tho',
          title: 'Tiêu đề thử rất dài ' * 15,
          answer: 'Câu trả lời thử rất dài ' * 100,
          regional: 'Vùng thử dài ' * 60,
          citations: [('src-a', 'Điều 5 khoản 3 điểm b thử rất dài ' * 3)],
        ),
      ];
      await _open(t, 'card-dai', cards: cards, size: const Size(360, 800));
      expect(find.byKey(const Key('card-title')), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.scrollUntilVisible(
        find.byKey(const Key('card-source-0')),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('AC#3 nút Quay lại về danh sách, danh sách còn nguyên', (
    t,
  ) async {
    await _open(t, 'card-xung-ho-1');
    expect(find.byKey(const Key('card-title')), findsOneWidget);
    // Harness dùng locale vi: tooltip nút quay lại là 'Quay lại' (pageBack tìm 'Back').
    await t.tap(find.byTooltip('Quay lại'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('card-title')), findsNothing);
    expect(shownCardIds(t), fixtureIdsByTitle);
  });
}
