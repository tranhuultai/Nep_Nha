import 'dart:typed_data';

import 'package:nepnha_core/nepnha_core.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

/// Mục trong một phần của sổ; heading '' = không in tiêu đề mục.
typedef BookEntry = ({String heading, List<String> lines});
typedef BookSection = ({String title, List<BookEntry> entries});

/// Sổ gia phả đã định dạng sẵn thành chuỗi (story 8.4).
typedef PdfBook = ({
  String title,
  List<String> cover,
  List<BookSection> sections,
});
typedef BookFonts = ({pw.Font regular, pw.Font bold});
typedef PdfSharer = Future<void> Function(Uint8List bytes, String fileName);

const bookFontRegular = 'assets/fonts/NotoSans-Regular.ttf';
const bookFontBold = 'assets/fonts/NotoSans-Bold.ttf';

Future<BookFonts> loadBookFonts(
  Future<ByteData> Function(String asset) load,
) async => (
  regular: pw.Font.ttf(await load(bookFontRegular)),
  bold: pw.Font.ttf(await load(bookFontBold)),
);

/// In [book] ra PDF A4 với phông Noto Sans nhúng. Không ném: lỗi → `Err(Unknown)`.
Future<Result<({Uint8List bytes, int pages})>> renderBookPdf(
  PdfBook book,
  BookFonts fonts,
) async {
  try {
    final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: fonts.regular, bold: fonts.bold),
    );
    final body = pw.TextStyle(fontSize: 12);
    final bold = pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold);
    final sectionStyle = pw.TextStyle(
      fontSize: 18,
      fontWeight: pw.FontWeight.bold,
    );
    // pw.Paragraph (không phải pw.Text) để chữ dài tràn sang trang sau.
    pw.Widget para(String text, pw.TextStyle style, {double after = 4}) =>
        pw.Paragraph(
          text: text,
          style: style,
          textAlign: pw.TextAlign.left,
          margin: pw.EdgeInsets.only(bottom: after),
        );

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (_) => pw.Center(
          child: pw.Column(
            mainAxisSize: pw.MainAxisSize.min,
            children: [
              pw.Text(
                book.title,
                style: pw.TextStyle(
                  fontSize: 28,
                  fontWeight: pw.FontWeight.bold,
                ),
                textAlign: pw.TextAlign.center,
              ),
              pw.SizedBox(height: 24),
              for (final line in book.cover)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 8),
                  child: pw.Text(
                    line,
                    style: const pw.TextStyle(fontSize: 14),
                    textAlign: pw.TextAlign.center,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        footer: (context) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text(
            'Trang ${context.pageNumber}/${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 10),
          ),
        ),
        build: (_) => [
          for (final s in book.sections) ...[
            para(s.title, sectionStyle, after: 8),
            for (final e in s.entries) ...[
              if (e.heading.isNotEmpty) para(e.heading, bold, after: 2),
              for (final l in e.lines) para(l, body),
            ],
          ],
        ],
      ),
    );
    final bytes = await doc.save();
    return Ok((bytes: bytes, pages: doc.document.pdfPageList.pages.length));
  } catch (e) {
    return Err(Unknown(e));
  }
}

/// Mở bảng chia sẻ của hệ thống (Zalo, Gmail…). Được phép ném; controller bắt.
Future<void> sharePdfWithSystem(Uint8List bytes, String fileName) async {
  await SharePlus.instance.share(
    ShareParams(
      files: [
        XFile.fromData(bytes, mimeType: 'application/pdf', name: fileName),
      ],
      fileNameOverrides: [fileName],
    ),
  );
}
