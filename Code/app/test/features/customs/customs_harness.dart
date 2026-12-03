import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/theme.dart';
import 'package:nepnha/features/customs/data/content_repository.dart';

import 'content_db_fixture.dart';

/// Dựng [home] trong theme thật của app. Chọn đúng một trong: [repo], [error], [pending].
Future<void> pumpCustoms(
  WidgetTester tester,
  Widget home, {
  ContentRepository? repo,
  bool error = false,
  bool pending = false,
  Size size = const Size(480, 2400),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final Override override = pending
      ? contentReaderProvider.overrideWith(
          (ref) => Completer<ContentRepository>().future,
        )
      : error
      ? contentReaderProvider.overrideWith(
          (ref) async => throw StateError('hong-ky-thuat'),
        )
      : contentReaderProvider.overrideWith((ref) async => repo!);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [override],
      child: MaterialApp(
        theme: buildNepNhaTheme(),
        locale: const Locale('vi'),
        supportedLocales: const [Locale('vi')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: home,
      ),
    ),
  );
  if (!pending) await tester.pumpAndSettle();
}

/// Repo trên DB trong bộ nhớ; tự đóng khi test xong.
ContentRepository fixtureRepo({
  List<FxCard> cards = fixtureCards,
  List<String> refusalTerms = fixtureRefusalTerms,
}) {
  final repo = ContentRepository(
    buildContentDb(cards: cards, refusalTerms: refusalTerms),
  );
  addTearDown(repo.close);
  return repo;
}

/// Gộp mọi chữ trong widget có [key] (để kiểm nội dung mà không phụ thuộc bố cục).
String textOf(WidgetTester tester, String key) => tester
    .widgetList<Text>(
      find.descendant(of: find.byKey(Key(key)), matching: find.byType(Text)),
    )
    .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '')
    .join(' | ');

/// Id thẻ đang hiện trong danh sách (Key customs-card-ID).
List<String> shownCardIds(WidgetTester tester) => [
  for (final w in tester.widgetList(
    find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key as ValueKey<String>).value.startsWith('customs-card-'),
    ),
  ))
    (w.key as ValueKey<String>).value.substring('customs-card-'.length),
];
