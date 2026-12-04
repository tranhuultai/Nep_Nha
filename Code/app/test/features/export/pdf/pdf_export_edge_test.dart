// Story 8.4 · ca biên do QA thêm khi kiểm độc lập (Task 3): dữ liệu người dùng lạ
// (chữ Hán Nôm, CR/LF/tab, từ rất dài, tên nhà rất dài, tên dạng NFD) không làm hỏng
// việc xuất; chạm hai lần trong cùng khung hình không báo "xong" sớm.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/features/export/pdf/book_builder.dart';
import 'package:nepnha/features/export/pdf/pdf_export_screen.dart';
import 'package:nepnha/services/pdf_export_service.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';
import 'package:pdf/pdf.dart' show TtfParser;

import 'export_pdf_harness.dart';

const _nfdOut = String.fromEnvironment('NEPNHA_PDF_NFD_OUT');

Future<int> _pagesOf(FamilySnapshot s) async {
  final r = await renderBookPdf(
    buildBook(s, await scheduleFor(s), today: exportToday),
    loadTestFonts(),
  );
  return switch (r) {
    Ok(:final value) => value.pages,
    Err(:final failure) => fail('renderBookPdf trả Err: $failure'),
  };
}

FamilySnapshot _withKhang(Person Function(Person) edit) {
  final base = sampleFamily();
  return base.copyWith(
    persons: [for (final p in base.persons) p.id == khangId ? edit(p) : p],
  );
}

void main() {
  test('AC3 tên có chữ Hán Nôm và emoji: vẫn xuất được (Ok)', () async {
    final s = _withKhang(
      (p) =>
          p.copyWith(fullName: 'Trần Văn Khang 陳文康', biography: 'Ông 🙏 hiền'),
    );
    expect(await _pagesOf(s), greaterThanOrEqualTo(2));
  });

  test(
    'Tiểu sử có CR/LF và tab (dán từ máy tính): vẫn xuất được (Ok)',
    () async {
      final s = _withKhang(
        (p) => p.copyWith(biography: 'Dòng một\r\nDòng hai\tcó tab\r\nDòng ba'),
      );
      expect(await _pagesOf(s), greaterThanOrEqualTo(2));
    },
  );

  test(
    'Tiểu sử một "từ" 5 000 ký tự không khoảng trắng: vẫn xuất được (Ok)',
    () async {
      final s = _withKhang((p) => p.copyWith(biography: 'ữ' * 5000));
      expect(await _pagesOf(s), greaterThanOrEqualTo(2));
    },
  );

  test('Tên nhà rất dài (3 000 ký tự) trên bìa: vẫn xuất được (Ok)', () async {
    final base = sampleFamily();
    final s = base.copyWith(
      household: Household(
        id: base.household.id,
        name: 'Nhà họ Trần chi trưởng ' * 130,
        regionDefault: base.household.regionDefault,
      ),
    );
    expect(await _pagesOf(s), greaterThanOrEqualTo(2));
  });

  test(
    'AC3 tên dạng NFD: phông có glyph cho các dấu kết hợp tiếng Việt',
    () async {
      const marks = [
        0x0300,
        0x0301,
        0x0302,
        0x0303,
        0x0306,
        0x0309,
        0x031B,
        0x0323,
      ];
      for (final path in [bookFontRegular, bookFontBold]) {
        final map = TtfParser(
          ByteData.sublistView(File(path).readAsBytesSync()),
        ).charToGlyphIndexMap;
        expect(
          [
            for (final m in marks)
              if (!map.containsKey(m)) m.toRadixString(16),
          ],
          isEmpty,
          reason: path,
        );
      }
      // Bản xem bằng mắt (tên NFD, có chữ hoa mang dấu) cho người kiểm AC3.
      if (_nfdOut.isNotEmpty) {
        final s = _withKhang(
          (p) => p.copyWith(fullName: 'Tràn Văn Ỗng Ánh Lộc'),
        );
        final r = await renderBookPdf(
          buildBook(s, await scheduleFor(s), today: exportToday),
          loadTestFonts(),
        );
        if (r case Ok(:final value)) {
          File(_nfdOut)
            ..createSync(recursive: true)
            ..writeAsBytesSync(value.bytes);
        }
      }
    },
  );

  testWidgets(
    'Chạm hai lần trong cùng khung hình → không báo "Đã tạo sổ gia phả" khi chưa chia sẻ xong',
    (tester) async {
      final sharer = FakeSharer()..gate = Completer<void>();
      await pumpPdfExport(tester, sharer: sharer.call);
      final share = find.byKey(const Key('export-pdf-share'));

      await tester.tap(share);
      await tester.tap(share); // chưa pump: nút chưa kịp tắt
      await pumpUntil(
        tester,
        () => sharer.calls.isNotEmpty,
        reason: 'chạm nút nhưng không chia sẻ',
      );
      await tester.pump();

      expect(sharer.calls, hasLength(1));
      expect(
        find.text('Đã tạo sổ gia phả'),
        findsNothing,
        reason:
            'lần chạm thứ hai bị bỏ qua nhưng màn vẫn báo xong trong khi '
            'bảng chia sẻ chưa đóng',
      );

      sharer.gate!.complete();
      await pumpUntil(
        tester,
        () => find.text('Đã tạo sổ gia phả').evaluate().isNotEmpty,
        reason: 'không báo xong sau khi chia sẻ xong',
      );
    },
  );

  for (final stage in ['phông', 'chia sẻ']) {
    testWidgets(
      'Rời màn khi đang chờ $stage: không ngoại lệ lọt ra, không chia sẻ sau khi rời',
      (tester) async {
        final fonts = Completer<BookFonts>();
        final sharer = FakeSharer()..gate = Completer<void>();
        final show = ValueNotifier(true);
        addTearDown(show.dispose);
        await tester.pumpWidget(
          ProviderScope(
            overrides: exportOverrides(
              sharer: sharer.call,
              fonts: stage == 'phông' ? (ref) => fonts.future : null,
            ),
            child: MaterialApp(
              home: ValueListenableBuilder(
                valueListenable: show,
                builder: (_, v, _) =>
                    v ? const PdfExportScreen() : const SizedBox(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('export-pdf-share')));
        if (stage == 'chia sẻ') {
          await pumpUntil(
            tester,
            () => sharer.calls.isNotEmpty,
            reason: 'chạm nút nhưng không chia sẻ',
          );
        } else {
          await tester.pump();
        }
        show.value = false; // người dùng rời màn
        await tester.pump();
        await tester.pump();

        fonts.complete(loadTestFonts());
        sharer.gate!.complete();
        for (var i = 0; i < 30; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump(const Duration(milliseconds: 10));
        }

        expect(tester.takeException(), isNull);
        if (stage == 'phông') expect(sharer.calls, isEmpty);
      },
    );
  }
}
