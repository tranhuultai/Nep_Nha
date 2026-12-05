// Story 4.3: màn Xưng hô. AC1 chọn hai người và miền (mặc định theo household); AC2 hai chiều, giải thích,
// "chưa hỗ trợ"; AC3 TC11 trên giao diện; AC4 lối vào /kinship?from=&to=.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/app/theme.dart';
import 'package:nepnha/features/kinship/routes.dart';
import 'package:nepnha/features/kinship/ui/kinship_screen.dart';
import 'package:nepnha/features/kinship/ui/strings_vi.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/fakes.dart';
import 'package:nepnha_core/testing/sample_family.dart';

/// Gia đình TC11: mẹ m (thứ 1) có em trai cậu (thứ 2, út), vợ cậu là w; c là con của m.
FamilySnapshot _tc11({Region region = Region.north}) {
  final base = sampleFamily();
  return base.copyWith(
    household: base.household.copyWith(regionDefault: region),
    persons: const [
      Person(
        id: 'gf',
        fullName: 'Ông Thử',
        gender: Gender.male,
        isLiving: false,
      ),
      Person(
        id: 'm',
        fullName: 'Mẹ Thử',
        gender: Gender.female,
        fatherId: 'gf',
        birthOrder: 1,
      ),
      Person(
        id: 'cau',
        fullName: 'Cậu Thử',
        gender: Gender.male,
        fatherId: 'gf',
        birthOrder: 2,
      ),
      Person(id: 'w', fullName: 'Mợ Thử', gender: Gender.female),
      Person(
        id: 'c',
        fullName: 'Cháu Thử',
        gender: Gender.male,
        motherId: 'm',
        isSelf: true,
      ),
      Person(id: 'x', fullName: '', isUnknownName: true),
    ],
    marriages: const [
      Marriage(id: 'mw', personAId: 'cau', personBId: 'w', orderIndex: 0),
    ],
    deathDates: const [],
    dateSources: const [],
    recordings: const [],
  );
}

Future<void> _pump(
  WidgetTester tester,
  FamilySnapshot snap, {
  String? from,
  String? to,
  Size size = const Size(480, 2000),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        familyReaderProvider.overrideWithValue(FakeFamilyReader(snap)),
      ],
      child: MaterialApp(
        theme: buildNepNhaTheme(),
        locale: const Locale('vi'),
        supportedLocales: const [Locale('vi')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: KinshipScreen(from: from, to: to),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

String _text(WidgetTester tester, String key) => tester
    .widgetList<Text>(
      find.descendant(
        of: find.byKey(Key(key)),
        matching: find.byType(Text),
        matchRoot: true,
      ),
    )
    .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '')
    .join(' | ');

Future<void> _choose(WidgetTester tester, String picker, String id) async {
  await tester.tap(find.byKey(Key(picker)));
  await tester.pumpAndSettle();
  await tester.tap(_personText(id));
  await tester.pumpAndSettle();
}

// Bấm vào chữ tên trong menu: tâm của DropdownMenuItem rơi vào khoảng trống bên
// phải chữ (Align không nhận hit) nên tap() cảnh báo trượt dù InkWell vẫn nhận.
Finder _personText(String id) => find.descendant(
  of: find.byKey(Key('kinship-person-$id')).last,
  matching: find.byType(Text),
);

/// Dựng màn qua GoRouter thật với [kinshipRoutes], vào '/' rồi go([location]).
Future<void> _pumpRoute(
  WidgetTester tester,
  FamilySnapshot snap,
  String location,
) async {
  tester.view.physicalSize = const Size(480, 2000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const Scaffold(body: Text('home', key: Key('home'))),
      ),
      ...kinshipRoutes,
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        familyReaderProvider.overrideWithValue(FakeFamilyReader(snap)),
      ],
      child: MaterialApp.router(
        theme: buildNepNhaTheme(),
        locale: const Locale('vi'),
        supportedLocales: const [Locale('vi')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  router.go(location);
  await tester.pumpAndSettle();
}

String? _picked(WidgetTester tester, String picker) =>
    tester.widget<DropdownButton<String>>(find.byKey(Key(picker))).value;

void main() {
  group('AC#3 TC11 trên giao diện', () {
    testWidgets(
      'miền Nam, cháu xem vợ của cậu: "mợ", giải thích "vợ của em trai mẹ", chiều ngược "cháu"',
      (tester) async {
        await _pump(tester, _tc11());
        await _choose(tester, 'kinship-from', 'c');
        await _choose(tester, 'kinship-to', 'w');
        await tester.tap(find.byKey(const Key('kinship-region-south')));
        await tester.pumpAndSettle();

        final expected = KinshipService(_tc11())
            .address('c', 'w', Region.south);
        final a = (expected as Ok<KinshipAddress>).value;
        expect(a.fromCallsTo, contains('mợ'));
        expect(_text(tester, 'kinship-from-calls-to'), contains(a.fromCallsTo));
        expect(_text(tester, 'kinship-to-calls-from'), contains('cháu'));
        expect(
          _text(tester, 'kinship-explanation'),
          contains('vợ của em trai mẹ'),
        );
        expect(find.byKey(const Key('kinship-note')), findsOneWidget);
      },
    );
  });

  group('AC#1 chọn người và miền', () {
    testWidgets('miền mặc định theo household (Nam)', (tester) async {
      await _pump(tester, _tc11(region: Region.south));
      final south = tester.widget<ChoiceChip>(
        find.byKey(const Key('kinship-region-south')),
      );
      final north = tester.widget<ChoiceChip>(
        find.byKey(const Key('kinship-region-north')),
      );
      expect(south.selected, isTrue);
      expect(north.selected, isFalse);
    });

    testWidgets('chưa chọn đủ: nhắc chọn hai người, không có kết quả', (
      tester,
    ) async {
      await _pump(tester, _tc11());
      expect(find.byKey(const Key('kinship-pick-both')), findsOneWidget);
      expect(find.byKey(const Key('kinship-from-calls-to')), findsNothing);
    });

    testWidgets('đổi miền thì kết quả tính lại theo miền mới', (tester) async {
      await _pump(tester, _tc11(), from: 'c', to: 'w');
      final north = (KinshipService(
        _tc11(),
      ).address('c', 'w', Region.north) as Ok<KinshipAddress>).value;
      final south = (KinshipService(
        _tc11(),
      ).address('c', 'w', Region.south) as Ok<KinshipAddress>).value;
      expect(
        _text(tester, 'kinship-from-calls-to'),
        contains(north.fromCallsTo),
      );
      await tester.tap(find.byKey(const Key('kinship-region-south')));
      await tester.pumpAndSettle();
      expect(
        _text(tester, 'kinship-from-calls-to'),
        contains(south.fromCallsTo),
      );
    });

    testWidgets('lời nhắc nguồn theo miền: Bắc đã đối chiếu, Nam chưa', (
      tester,
    ) async {
      await _pump(tester, _tc11(), from: 'c', to: 'w');
      expect(_text(tester, 'kinship-note'), KinshipStrings.noteNorth);
      await tester.tap(find.byKey(const Key('kinship-region-south')));
      await tester.pumpAndSettle();
      expect(_text(tester, 'kinship-note'), KinshipStrings.noteSouth);
    });

    testWidgets(
      'miền Bắc, cặp ngoài phần đã đối chiếu (vợ chồng): lời nhắc không nói đã đối chiếu hết',
      (tester) async {
        await _pump(tester, _tc11(), from: 'cau', to: 'w');
        final note = _text(tester, 'kinship-note');
        expect(note, startsWith('Một số cách gọi miền Bắc'));
        expect(note, contains('các cách gọi khác chưa đối chiếu'));
        expect(note, isNot(contains('vợ')));
      },
    );

    testWidgets('nút đổi chiều hoán đổi hai người', (tester) async {
      await _pump(tester, _tc11(), from: 'c', to: 'w');
      final before = _text(tester, 'kinship-from-calls-to');
      await tester.tap(find.byKey(const Key('kinship-swap')));
      await tester.pumpAndSettle();
      expect(_text(tester, 'kinship-to-calls-from'), before);
      expect(
        _text(tester, 'kinship-from-calls-to'),
        startsWith('Mợ Thử gọi Cháu Thử'),
      );
    });

    testWidgets('chọn cùng một người: báo, không tính', (tester) async {
      await _pump(tester, _tc11(), from: 'c', to: 'c');
      expect(find.byKey(const Key('kinship-same-person')), findsOneWidget);
    });

    testWidgets(
      'người chưa rõ tên hiện "(chưa rõ tên)", không hiện chuỗi rỗng',
      (tester) async {
        await _pump(tester, _tc11());
        await tester.tap(find.byKey(const Key('kinship-from')));
        await tester.pumpAndSettle();
        expect(find.text('(chưa rõ tên)'), findsWidgets);
      },
    );
  });

  group('AC#2 ngoài phạm vi', () {
    testWidgets('hai người không có quan hệ trong gia phả: "chưa hỗ trợ"', (
      tester,
    ) async {
      await _pump(tester, _tc11(), from: 'c', to: 'x');
      expect(find.byKey(const Key('kinship-unsupported')), findsOneWidget);
      expect(_text(tester, 'kinship-unsupported'), contains('chưa hỗ trợ'));
      expect(find.byKey(const Key('kinship-from-calls-to')), findsNothing);
    });
  });

  group('AC#4 lối vào /kinship?from=&to=', () {
    testWidgets('id hợp lệ: hiện kết quả ngay', (tester) async {
      await _pump(tester, _tc11(), from: 'c', to: 'w');
      expect(find.byKey(const Key('kinship-from-calls-to')), findsOneWidget);
    });

    testWidgets('id lạ: coi như chưa chọn, không lỗi', (tester) async {
      await _pump(tester, _tc11(), from: 'khong-co', to: 'w');
      expect(find.byKey(const Key('kinship-pick-both')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'AC#4 qua GoRouter: go("/kinship?from=c&to=w") chọn sẵn đúng hai người, đúng chiều',
      (tester) async {
        await _pumpRoute(tester, _tc11(), '/kinship?from=c&to=w');
        expect(find.byKey(const Key('home')), findsNothing);
        expect(_picked(tester, 'kinship-from'), 'c');
        expect(_picked(tester, 'kinship-to'), 'w');
        expect(
          _text(tester, 'kinship-from-calls-to'),
          startsWith('Cháu Thử gọi Mợ Thử'),
        );
      },
    );

    testWidgets(
      'AC#4 qua GoRouter: đảo thứ tự query (to trước from) vẫn đúng người',
      (tester) async {
        await _pumpRoute(tester, _tc11(), '/kinship?to=c&from=w');
        expect(_picked(tester, 'kinship-from'), 'w');
        expect(_picked(tester, 'kinship-to'), 'c');
      },
    );

    testWidgets('AC#4 qua GoRouter: id gia phả thật (UUID) trong query', (
      tester,
    ) async {
      await _pumpRoute(
        tester,
        sampleFamily(),
        '/kinship?from=$anId&to=$khangId',
      );
      expect(_picked(tester, 'kinship-from'), anId);
      expect(_picked(tester, 'kinship-to'), khangId);
      expect(_text(tester, 'kinship-from-calls-to'), contains('ông'));
    });

    testWidgets(
      'AC#4 qua GoRouter: không có query thì chưa chọn ai, không lỗi',
      (tester) async {
        await _pumpRoute(tester, _tc11(), '/kinship');
        expect(_picked(tester, 'kinship-from'), isNull);
        expect(_picked(tester, 'kinship-to'), isNull);
        expect(find.byKey(const Key('kinship-pick-both')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('biên', () {
    testWidgets('gia phả rỗng', (tester) async {
      await _pump(
        tester,
        _tc11().copyWith(persons: const [], marriages: const []),
      );
      expect(find.byKey(const Key('kinship-empty')), findsOneWidget);
      expect(find.byKey(const Key('stub-kinship')), findsOneWidget);
    });

    testWidgets('360 dp, chữ 2x: không tràn', (tester) async {
      await _pump(
        tester,
        _tc11(),
        from: 'c',
        to: 'w',
        size: const Size(360, 1600),
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('kinship-explanation')), findsOneWidget);
    });

    testWidgets('gia phả mẫu thật: cháu nội xem ông nội có kết quả', (
      tester,
    ) async {
      await _pump(tester, sampleFamily(), from: anId, to: khangId);
      expect(find.byKey(const Key('kinship-from-calls-to')), findsOneWidget);
      expect(_text(tester, 'kinship-from-calls-to'), contains('ông'));
    });
  });
}
