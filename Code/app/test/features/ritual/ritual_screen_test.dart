// ignore_for_file: depend_on_referenced_packages
// Story 7.3: màn Văn khấn. AC1 chọn mẫu, người khấn, người được cúng; ô tự điền tô màu. AC2 mọi ô sửa tay được;
// ô trống ghi "cần người am hiểu xác nhận". AC3 nguồn của mẫu. AC4 TC18, TC19; sao chép, chia sẻ.
// Mẫu dưới đây là MẪU GIẢ để thử, không phải lời khấn thật.
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/app/theme.dart';
import 'package:nepnha/features/customs/data/content_repository.dart';
import 'package:nepnha/features/ritual/controller/ritual_controller.dart';
import 'package:nepnha/features/ritual/ui/ritual_screen.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/fakes.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import '../customs/content_db_fixture.dart';

const _body =
    'Mẫu thử. Hôm nay {{ngay_am}} năm {{can_chi}}, tín chủ {{tin_chu}}, ngụ tại {{noi_o}}, '
    'kính mời {{danh_xung}} {{ho_ten_nguoi_duoc_cung}}.';
const _ritual = FxRitual(id: 'gio-thu', title: 'Mẫu thử giỗ', body: _body);

Future<List<String>> _pump(
  WidgetTester tester, {
  List<FxRitual> rituals = const [_ritual],
  bool error = false,
  Size size = const Size(480, 3000),
  double textScale = 1,
  FamilySnapshot? family,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final shared = <String>[];
  final repo = ContentRepository(buildContentDb(rituals: rituals));
  addTearDown(repo.close);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        familyReaderProvider.overrideWithValue(
          FakeFamilyReader(family ?? sampleFamily()),
        ),
        contentReaderProvider.overrideWith(
          (ref) async => error ? throw StateError('hong-ky-thuat') : repo,
        ),
        ritualTodayProvider.overrideWithValue(const SolarDate(2026, 2, 17)),
        shareTextProvider.overrideWithValue((t) async => shared.add(t)),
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
        home: const RitualScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return shared;
}

Future<void> _choose(WidgetTester tester, String picker, String id) async {
  await tester.ensureVisible(find.byKey(Key(picker)));
  await tester.tap(find.byKey(Key(picker)));
  await tester.pumpAndSettle();
  await tester.tap(_personText(id));
  await tester.pumpAndSettle();
}

// Bấm vào chữ tên trong menu: tâm của DropdownMenuItem rơi vào khoảng trống bên
// phải chữ (Align không nhận hit) nên tap() cảnh báo trượt dù InkWell vẫn nhận.
Finder _personText(String id) => find.descendant(
  of: find.byKey(Key('ritual-person-$id')).last,
  matching: find.byType(Text),
);

Future<void> _select(
  WidgetTester tester,
  String worshipper,
  String deceased,
) async {
  await tester.tap(find.byKey(const Key('ritual-template-gio-thu')));
  await tester.pumpAndSettle();
  await _choose(tester, 'ritual-worshipper', worshipper);
  await _choose(tester, 'ritual-deceased', deceased);
}

String _ritualText(WidgetTester tester) => tester
    .widget<Text>(find.byKey(const Key('ritual-text')))
    .textSpan!
    .toPlainText();

/// Màu nền của đoạn chữ [value] trong văn khấn.
Color? _bgOf(WidgetTester tester, String value) {
  Color? found;
  tester
      .widget<Text>(find.byKey(const Key('ritual-text')))
      .textSpan!
      .visitChildren((s) {
        if (s is TextSpan && s.text == value) found = s.style?.backgroundColor;
        return true;
      });
  return found;
}

String _helper(WidgetTester tester, String key) =>
    tester
        .widget<TextField>(find.byKey(Key('ritual-field-$key')))
        .decoration!
        .helperText ??
    '';

/// Câu ghi chú AC2 (nguyên văn story 7.3).
const _unconfirmed = 'cần người am hiểu xác nhận';

const _fieldKeys = [
  'ngay_am',
  'can_chi',
  'tin_chu',
  'noi_o',
  'danh_xung',
  'ho_ten_nguoi_duoc_cung',
];

/// Khóa các ô đang trống trên màn.
List<String> _emptyFields(WidgetTester tester) => [
  for (final k in _fieldKeys)
    if (tester
        .widget<TextField>(find.byKey(Key('ritual-field-$k')))
        .controller!
        .text
        .trim()
        .isEmpty)
      k,
];

void main() {
  group('AC#4 TC18, TC19', () {
    testWidgets(
      'TC18 cháu nội khấn ông nội: "Hiển tổ khảo", ngày âm, can chi tự điền và tô màu',
      (tester) async {
        await _pump(tester);
        await _select(tester, anId, khangId);
        final text = _ritualText(tester);
        expect(text, contains('Hiển tổ khảo Trần Văn Khang'));
        expect(text, contains('ngày 1 tháng 1'));
        expect(text, contains('Bính Ngọ'));
        expect(text, contains('Trần Văn An'));
        final scheme = Theme.of(
          tester.element(find.byKey(const Key('ritual-text'))),
        ).colorScheme;
        expect(_bgOf(tester, 'Hiển tổ khảo'), scheme.primaryContainer);
        expect(_bgOf(tester, 'Bính Ngọ'), scheme.primaryContainer);
        expect(text, isNot(contains('{{')));
      },
    );

    testWidgets(
      'TC19 cháu ngoại khấn ông ngoại: ô danh xưng trống, ghi "cần người am hiểu xác nhận", không điền đoán',
      (tester) async {
        await _pump(tester);
        await _select(tester, dungId, khangId);
        final text = _ritualText(tester);
        expect(text, isNot(contains('Hiển')));
        expect(text, contains('……'));
        expect(_helper(tester, 'danh_xung'), 'cần người am hiểu xác nhận');
        expect(
          tester
              .widget<TextField>(
                find.byKey(const Key('ritual-field-danh_xung')),
              )
              .controller!
              .text,
          isEmpty,
        );
      },
    );
  });

  group('AC#2 sửa tay', () {
    testWidgets(
      'sửa ô danh xưng thì văn khấn cập nhật, đổi màu (không còn là ô tự điền)',
      (tester) async {
        await _pump(tester);
        await _select(tester, dungId, khangId);
        await tester.enterText(
          find.byKey(const Key('ritual-field-danh_xung')),
          'Danh xưng thử',
        );
        await tester.pumpAndSettle();
        expect(_ritualText(tester), contains('Danh xưng thử Trần Văn Khang'));
        final scheme = Theme.of(
          tester.element(find.byKey(const Key('ritual-text'))),
        ).colorScheme;
        expect(_bgOf(tester, 'Danh xưng thử'), scheme.tertiaryContainer);
      },
    );

    testWidgets(
      'AC#2 ô nơi ở chưa có dữ liệu: ghi "cần người am hiểu xác nhận"; điền xong thì hiện trong văn khấn',
      (tester) async {
        await _pump(tester);
        await _select(tester, anId, khangId);
        expect(_helper(tester, 'noi_o'), contains(_unconfirmed));
        await tester.enterText(
          find.byKey(const Key('ritual-field-noi_o')),
          'Thôn thử',
        );
        await tester.pumpAndSettle();
        expect(_ritualText(tester), contains('ngụ tại Thôn thử'));
      },
    );

    testWidgets(
      'AC#2 người được cúng chưa rõ tên (bà cô): MỌI ô trống ghi "cần người am hiểu xác nhận"',
      (tester) async {
        await _pump(tester);
        await _select(tester, anId, baCoId);
        final empty = _emptyFields(tester);
        // Gia phả mẫu: bà cô chưa rõ tên, nơi ở chưa có: ít nhất hai ô này trống.
        expect(empty, containsAll(['ho_ten_nguoi_duoc_cung', 'noi_o']));
        for (final k in empty) {
          expect(_helper(tester, k), contains(_unconfirmed), reason: k);
        }
      },
    );

    testWidgets(
      'AC#2 người khấn chưa rõ tên: ô tín chủ trống ghi "cần người am hiểu xác nhận"',
      (tester) async {
        final base = sampleFamily();
        await _pump(
          tester,
          family: base.copyWith(
            persons: [
              for (final p in base.persons)
                p.id == anId
                    ? p.copyWith(fullName: '', isUnknownName: true)
                    : p,
            ],
          ),
        );
        await _select(tester, anId, khangId);
        expect(_emptyFields(tester), contains('tin_chu'));
        expect(_helper(tester, 'tin_chu'), contains(_unconfirmed));
      },
    );

    testWidgets(
      'AC#2 xóa trắng một ô tự điền (ngày âm): ô trống đó cũng ghi "cần người am hiểu xác nhận"',
      (tester) async {
        await _pump(tester);
        await _select(tester, anId, khangId);
        await tester.enterText(
          find.byKey(const Key('ritual-field-ngay_am')),
          '',
        );
        await tester.pumpAndSettle();
        expect(_helper(tester, 'ngay_am'), contains(_unconfirmed));
      },
    );

    testWidgets('mọi chỗ trống của mẫu đều có ô sửa', (tester) async {
      await _pump(tester);
      await _select(tester, anId, khangId);
      for (final k in [
        'ngay_am',
        'can_chi',
        'tin_chu',
        'noi_o',
        'danh_xung',
        'ho_ten_nguoi_duoc_cung',
      ]) {
        expect(find.byKey(Key('ritual-field-$k')), findsOneWidget, reason: k);
      }
    });

    testWidgets('đổi người được cúng thì các ô dựng lại theo người mới', (
      tester,
    ) async {
      await _pump(tester);
      await _select(tester, anId, khangId);
      await tester.enterText(
        find.byKey(const Key('ritual-field-noi_o')),
        'Thôn thử',
      );
      await tester.pumpAndSettle();
      await _choose(tester, 'ritual-deceased', locId);
      expect(_ritualText(tester), isNot(contains('Thôn thử')));
      expect(_ritualText(tester), contains('Trần Văn Lộc'));
    });
  });

  group('AC#1 chọn người', () {
    testWidgets(
      'người khấn chỉ gồm người còn sống, người được cúng chỉ gồm người đã khuất',
      (tester) async {
        await _pump(tester);
        await tester.tap(find.byKey(const Key('ritual-worshipper')));
        await tester.pumpAndSettle();
        expect(find.byKey(Key('ritual-person-$anId')), findsWidgets);
        expect(find.byKey(Key('ritual-person-$khangId')), findsNothing);
        await tester.tap(_personText(anId));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('ritual-deceased')));
        await tester.pumpAndSettle();
        expect(find.byKey(Key('ritual-person-$khangId')), findsWidgets);
        expect(
          find.byKey(Key('ritual-person-$anId')),
          findsOneWidget,
          reason: 'chỉ còn mục đã chọn ở ô người khấn',
        );
      },
    );

    testWidgets('chưa chọn đủ: nhắc chọn, chưa có văn khấn', (tester) async {
      await _pump(tester);
      expect(find.byKey(const Key('ritual-pick-all')), findsOneWidget);
      expect(find.byKey(const Key('ritual-text')), findsNothing);
    });
  });

  group('AC#3 nguồn', () {
    testWidgets('hiện bậc, tên sách, nơi xuất bản, trang', (tester) async {
      await _pump(tester);
      await _select(tester, anId, khangId);
      final src = tester
          .widget<Text>(find.byKey(const Key('ritual-source')))
          .data!;
      expect(src, contains('Nguồn bậc B'));
      expect(src, contains('Nguồn thử B'));
      expect(src, contains('Nhà xuất bản thử'));
      expect(src, contains('Trang 3'));
      expect(src, isNot(contains('null')));
    });
  });

  group('AC#4 sao chép, chia sẻ', () {
    testWidgets(
      'sao chép đưa đúng toàn văn (ô trống là dấu chấm) vào clipboard',
      (tester) async {
        String? copied;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              copied = (call.arguments as Map)['text'] as String;
            }
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          ),
        );
        await _pump(tester);
        await _select(tester, dungId, khangId);
        await tester.ensureVisible(find.byKey(const Key('ritual-copy')));
        await tester.tap(find.byKey(const Key('ritual-copy')));
        await tester.pumpAndSettle();
        expect(copied, _ritualText(tester));
        expect(copied, contains('……'));
        expect(find.text('Đã chép văn khấn'), findsOneWidget);
      },
    );

    testWidgets('chia sẻ gửi đúng toàn văn', (tester) async {
      final shared = await _pump(tester);
      await _select(tester, anId, khangId);
      await tester.ensureVisible(find.byKey(const Key('ritual-share')));
      await tester.tap(find.byKey(const Key('ritual-share')));
      await tester.pumpAndSettle();
      expect(shared, [_ritualText(tester)]);
    });
  });

  group('biên', () {
    testWidgets('chưa có mẫu thật: "chưa có mẫu", không bịa mẫu', (
      tester,
    ) async {
      await _pump(tester, rituals: const []);
      expect(find.byKey(const Key('ritual-none')), findsOneWidget);
      expect(find.byKey(const Key('ritual-text')), findsNothing);
      expect(find.byKey(const Key('stub-ritual')), findsOneWidget);
    });

    testWidgets('lỗi mở dữ liệu: câu tiếng Việt, không lộ chuỗi kỹ thuật', (
      tester,
    ) async {
      await _pump(tester, error: true);
      expect(find.byKey(const Key('ritual-error')), findsOneWidget);
      expect(find.textContaining('hong-ky-thuat'), findsNothing);
      expect(find.textContaining('StateError'), findsNothing);
    });

    testWidgets('360 dp, chữ 2x: không tràn', (tester) async {
      await _pump(tester, size: const Size(360, 4000), textScale: 2);
      await _select(tester, anId, khangId);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('ritual-text')), findsOneWidget);
    });
  });
}
