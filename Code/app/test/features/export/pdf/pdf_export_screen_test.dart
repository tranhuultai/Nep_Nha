// Story 8.4 · màn Xuất sổ gia phả. Viết từ AC + plan 8.4 §Interfaces trước khi có mã (RED).
// AC4 chia sẻ qua seam pdfSharerProvider (share_plus); gửi Zalo trên máy thật là kiểm thủ công.
// Ca biên: chạm hai lần khi đang tạo, chia sẻ lỗi, phông lỗi, 360 dp × 2.0.
import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/failure_messages.dart';
import 'package:nepnha/app/paths.dart';
import 'package:nepnha/app/theme.dart';
import 'package:nepnha/features/export/pdf/pdf_export_controller.dart';
import 'package:nepnha/features/export/pdf/pdf_export_screen.dart';
import 'package:nepnha/features/export/routes.dart';
import 'package:nepnha_core/nepnha_core.dart';

import 'export_pdf_harness.dart';

final _share = find.byKey(const Key('export-pdf-share'));
final _failText = failureMessage(const Unknown(null));
const _doneText = 'Đã tạo sổ gia phả';

FilledButton _button(WidgetTester tester) =>
    tester.widget<FilledButton>(_share);

void main() {
  testWidgets(
    'Màn /export: có stub-export, giới thiệu, riêng tư, nút; mở màn không chia sẻ',
    (tester) async {
      final sharer = FakeSharer();
      await pumpPdfExport(tester, sharer: sharer.call);

      expect(find.byKey(const Key('stub-export')), findsOneWidget);
      expect(find.text('Xuất sổ gia phả'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('export-pdf-intro'))).data,
        'Sổ gia phả – nếp nhà dạng PDF: bìa, cây theo đời, hồ sơ từng người, '
        'lịch giỗ và lễ tết năm tới, nếp nhà, danh mục lời kể, nguồn của các ngày mất.',
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('export-pdf-privacy'))).data,
        'Người còn sống chỉ ghi họ tên và quan hệ.',
      );
      expect(_share, findsOneWidget);
      expect(
        find.descendant(of: _share, matching: find.text('Tạo và chia sẻ PDF')),
        findsOneWidget,
      );
      expect(_button(tester).onPressed, isNotNull);
      expect(sharer.calls, isEmpty, reason: 'mở màn không được tự tạo PDF');
    },
  );

  testWidgets('Route /export (exportRoutes) mở màn Xuất sổ', (tester) async {
    final sharer = FakeSharer();
    await tester.pumpWidget(
      ProviderScope(
        overrides: exportOverrides(sharer: sharer.call),
        child: MaterialApp.router(
          theme: buildNepNhaTheme(),
          routerConfig: GoRouter(
            initialLocation: AppPaths.export,
            routes: exportRoutes,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(PdfExportScreen), findsOneWidget);
    expect(find.byKey(const Key('stub-export')), findsOneWidget);
    expect(sharer.calls, isEmpty);
  });

  testWidgets(
    'AC4 chạm nút → chia sẻ đúng 1 lần, PDF, tên theo ngày giờ VN; SnackBar báo xong',
    (tester) async {
      final sharer = FakeSharer();
      await pumpPdfExport(tester, sharer: sharer.call);

      await tester.tap(_share);
      await pumpUntil(
        tester,
        () => find.text(_doneText).evaluate().isNotEmpty,
        reason:
            'không thấy SnackBar "$_doneText"; sharer gọi ${sharer.calls.length} lần',
      );

      expect(sharer.calls, hasLength(1));
      final call = sharer.calls.single;
      expect(latin1.decode(call.bytes.sublist(0, 5)), '%PDF-');
      // Đồng hồ 2027-01-05T17:30Z = 06/01/2027 giờ Việt Nam.
      expect(call.fileName, 'so-gia-pha-2027-01-06.pdf');
      expect(_button(tester).onPressed, isNotNull);
    },
  );

  testWidgets(
    'Chạm hai lần khi đang tạo → chỉ chia sẻ 1 lần; nút tắt, chữ "Đang tạo sổ…"',
    (tester) async {
      final sharer = FakeSharer()..gate = Completer<void>();
      final container = await pumpPdfExport(tester, sharer: sharer.call);

      await tester.tap(_share);
      await pumpUntil(
        tester,
        () => sharer.calls.isNotEmpty,
        reason: 'chạm nút nhưng không chia sẻ',
      );
      await tester.pump();

      expect(_button(tester).onPressed, isNull);
      expect(
        find.descendant(of: _share, matching: find.text('Đang tạo sổ…')),
        findsOneWidget,
      );
      expect(container.read(pdfExportControllerProvider), isTrue);

      await tester.tap(_share, warnIfMissed: false);
      // Gọi thẳng controller khi đang bận: phải trả Ok ngay, không tạo thêm.
      final second = container
          .read(pdfExportControllerProvider.notifier)
          .exportAndShare();
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 10));
      }
      expect(sharer.calls, hasLength(1));

      sharer.gate!.complete();
      await pumpUntil(
        tester,
        () => _button(tester).onPressed != null,
        reason: 'nút không bật lại sau khi chia sẻ xong',
      );
      expect(await second, isA<Ok<void>>());
      expect(sharer.calls, hasLength(1));
      expect(container.read(pdfExportControllerProvider), isFalse);
    },
  );

  testWidgets(
    'Chia sẻ lỗi → SnackBar failureMessage(Unknown), không lộ chuỗi kỹ thuật, nút bật lại',
    (tester) async {
      final sharer = FakeSharer()..error = Exception('x');
      await pumpPdfExport(tester, sharer: sharer.call);

      await tester.tap(_share);
      await pumpUntil(
        tester,
        () => find.text(_failText).evaluate().isNotEmpty,
        reason: 'không thấy SnackBar "$_failText"',
      );

      expect(sharer.calls, hasLength(1));
      expect(find.textContaining('Exception'), findsNothing);
      expect(find.text(_doneText), findsNothing);
      expect(_button(tester).onPressed, isNotNull);
    },
  );

  testWidgets(
    'Phông lỗi → SnackBar failureMessage(Unknown), không chia sẻ, nút bật lại',
    (tester) async {
      final sharer = FakeSharer();
      await pumpPdfExport(
        tester,
        sharer: sharer.call,
        fonts: (ref) async => throw Exception('font hỏng'),
      );

      await tester.tap(_share);
      await pumpUntil(
        tester,
        () => find.text(_failText).evaluate().isNotEmpty,
        reason: 'không thấy SnackBar "$_failText"',
      );

      expect(sharer.calls, isEmpty);
      expect(find.textContaining('Exception'), findsNothing);
      expect(_button(tester).onPressed, isNotNull);
    },
  );

  testWidgets(
    '360 dp, textScale 2.0: không lỗi bố cục, nút thấy được sau khi cuộn',
    (tester) async {
      final sharer = FakeSharer();
      await pumpPdfExport(
        tester,
        sharer: sharer.call,
        size: const Size(360, 640),
        textScale: 2.0,
      );

      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        _share,
        100,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('stub-export')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();

      expect(_share.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
