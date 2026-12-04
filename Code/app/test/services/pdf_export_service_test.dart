// Story 8.4 · in Sổ gia phả ra PDF (renderBookPdf). Viết từ AC + plan 8.4 §Interfaces trước khi có mã (RED).
// AC1 PDF hợp lệ nhiều trang; AC3 Noto Sans nhúng, đủ glyph chữ có dấu (phần "nhìn bằng mắt" do người
// kiểm trên bản xem: chạy với --dart-define=NEPNHA_PDF_OUT=build/so-gia-pha-mau.pdf).
// Edge: 200 người nhiều trang; văn bản rất dài không ném (bẫy pw.Text không tràn trang).
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/features/export/pdf/book_builder.dart';
import 'package:nepnha/services/pdf_export_service.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';
import 'package:pdf/pdf.dart' show TtfParser;

import '../features/export/pdf/export_pdf_harness.dart';

const _outPath = String.fromEnvironment('NEPNHA_PDF_OUT');

({Uint8List bytes, int pages}) _ok(Result<({Uint8List bytes, int pages})> r) =>
    switch (r) {
      Ok(:final value) => value,
      Err(:final failure) => fail('renderBookPdf trả Err: $failure'),
    };

Future<PdfBook> _book(FamilySnapshot s) async =>
    buildBook(s, await scheduleFor(s), today: exportToday);

const _vi =
    'aàáảãạăằắẳẵặâầấẩẫậeèéẻẽẹêềếểễệiìíỉĩịoòóỏõọôồốổỗộơờớởỡợ'
    'uùúủũụưừứửữựyỳýỷỹỵđ';

String _long(int length) {
  const unit = 'Đời ông bà nhọc nhằn, giữ nếp nhà: ữ ặ ỡ ợ ẵ ỷ ỹ ễ. ';
  return (unit * (length ~/ unit.length + 1)).substring(0, length);
}

void main() {
  test(
    'AC1 PDF hợp lệ: %PDF- … %%EOF, ≥ 2 trang, /Count khớp số trang',
    () async {
      final out = _ok(
        await renderBookPdf(await _book(sampleFamily()), loadTestFonts()),
      );
      final text = latin1.decode(out.bytes);

      expect(text.startsWith('%PDF-'), isTrue);
      expect(text.trimRight().endsWith('%%EOF'), isTrue);
      expect(out.pages, greaterThanOrEqualTo(2), reason: 'bìa + thân sổ');
      final counts = RegExp(r'/Count (\d+)')
          .allMatches(text)
          .map((m) => int.parse(m.group(1)!));
      expect(counts, contains(out.pages));

      if (_outPath.isNotEmpty) {
        File(_outPath)
          ..createSync(recursive: true)
          ..writeAsBytesSync(out.bytes);
      }
    },
  );

  test('AC3 phông nhúng: có /FontFile2, không dùng Helvetica', () async {
    final out = _ok(
      await renderBookPdf(await _book(sampleFamily()), loadTestFonts()),
    );
    final text = latin1.decode(out.bytes);

    expect(text, contains('/FontFile2'));
    expect(text, isNot(contains('Helvetica')));
  });

  test(
    'AC3 phông có glyph cho mọi chữ có dấu và mọi ký tự của sổ mẫu',
    () async {
      final book = await _book(sampleFamily());
      final runes = {
        ...'$_vi${_vi.toUpperCase()}–·…'.runes,
        for (final t in allText(book))
          for (final r in t.runes)
            if (r >= 0x20) r,
      };

      for (final path in [bookFontRegular, bookFontBold]) {
        final map = TtfParser(
          ByteData.sublistView(File(path).readAsBytesSync()),
        ).charToGlyphIndexMap;
        final missing = [
          for (final r in runes)
            if (!map.containsKey(r)) String.fromCharCode(r),
        ];
        expect(missing, isEmpty, reason: '$path thiếu glyph: $missing');
      }
    },
  );

  test('Edge 200 người: Ok, nhiều trang (> 10)', () async {
    final out = _ok(
      await renderBookPdf(await _book(bigFamily()), loadTestFonts()),
    );

    expect(out.pages, greaterThan(10));
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('Văn bản dài 20 000 ký tự (tiểu sử, quy tắc riêng) không ném, tràn nhiều trang', () async {
    final base = sampleFamily();
    final s = base.copyWith(
      persons: [
        for (final p in base.persons)
          p.id == khangId ? p.copyWith(biography: _long(20000)) : p,
      ],
      customRules: [
        ...base.customRules,
        CustomRule(
          id: '2f3e4d5c-6b7a-4980-8a1b-2c3d4e5f6a7b',
          householdId: base.household.id,
          title: 'Quy tắc dài (mẫu thử)',
          body: _long(20000),
        ),
      ],
    );

    final out = _ok(await renderBookPdf(await _book(s), loadTestFonts()));

    expect(out.pages, greaterThan(3));
  }, timeout: const Timeout(Duration(minutes: 2)));
}
