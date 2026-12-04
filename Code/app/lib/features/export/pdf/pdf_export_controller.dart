import 'package:flutter/services.dart' show rootBundle;
import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../services/pdf_export_service.dart';
import '../../family_rules/controller/family_rules_controller.dart';
import 'book_builder.dart';

part 'pdf_export_controller.g.dart';

Duration? _noRetry(int _, Object _) => null;

/// Phông Noto Sans của sổ; test override. Không thử lại: lỗi asset không tự hết,
/// và khi đang thử lại thì `.future` chờ, nút xuất treo.
@Riverpod(keepAlive: true, retry: _noRetry)
Future<BookFonts> bookFonts(Ref ref) => loadBookFonts(rootBundle.load);

/// Bảng chia sẻ của hệ thống; test override.
@riverpod
PdfSharer pdfSharer(Ref ref) => sharePdfWithSystem;

/// Trạng thái màn Xuất sổ: true = đang tạo sổ.
@riverpod
class PdfExportController extends _$PdfExportController {
  @override
  bool build() => false;

  /// Dựng sổ, in PDF và mở bảng chia sẻ. Đang tạo dở thì bỏ qua (`Ok`).
  Future<Result<void>> exportAndShare() async {
    if (state) return const Ok(null);
    state = true;
    // Riverpod 3 tạm dừng provider không có listener: giữ listener trong lúc
    // chờ .future, kẻo treo.
    final subs = [
      ref.listen(familyScheduleProvider, (_, _) {}),
      ref.listen(bookFontsProvider, (_, _) {}),
    ];
    try {
      final snapshot = ref.read(familyReaderProvider).snapshot();
      final schedule = await ref.read(familyScheduleProvider.future);
      final fonts = await ref.read(bookFontsProvider.future);
      final now = ref
          .read(familyClockProvider)
          .nowUtc()
          .add(const Duration(hours: 7));
      final today = SolarDate(now.year, now.month, now.day);
      final book = buildBook(snapshot, schedule, today: today);
      switch (await renderBookPdf(book, fonts)) {
        case Err(:final failure):
          return Err(failure);
        case Ok(:final value):
          final ymd =
              '${now.year}-${now.month.toString().padLeft(2, '0')}-'
              '${now.day.toString().padLeft(2, '0')}';
          await ref.read(pdfSharerProvider)(value.bytes, 'so-gia-pha-$ymd.pdf');
          return const Ok(null);
      }
    } catch (e) {
      return Err(Unknown(e));
    } finally {
      for (final s in subs) {
        s.close();
      }
      if (ref.mounted) state = false;
    }
  }
}
