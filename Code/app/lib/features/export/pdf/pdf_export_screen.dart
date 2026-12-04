import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/failure_messages.dart';
import 'package:nepnha_core/nepnha_core.dart';

import 'pdf_export_controller.dart';
import 'strings_vi.dart';

/// Màn Xuất sổ gia phả PDF (story 8.4). Chỉ tạo sổ khi người dùng chạm nút.
class PdfExportScreen extends ConsumerWidget {
  const PdfExportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final busy = ref.watch(pdfExportControllerProvider);

    Future<void> share() async {
      // Chạm lần hai trong cùng khung hình: nút chưa kịp tắt, lần đầu vẫn đang chạy.
      if (ref.read(pdfExportControllerProvider)) return;
      final result = await ref
          .read(pdfExportControllerProvider.notifier)
          .exportAndShare();
      if (!context.mounted) return;
      final message = switch (result) {
        Ok() => PdfExportStrings.done,
        Err(:final failure) => failureMessage(failure),
      };
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }

    return Scaffold(
      key: const Key('stub-export'),
      appBar: AppBar(title: const Text(PdfExportStrings.screenTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            PdfExportStrings.intro,
            key: Key('export-pdf-intro'),
            style: TextStyle(fontSize: 18),
          ),
          const SizedBox(height: 12),
          const Text(
            PdfExportStrings.privacy,
            key: Key('export-pdf-privacy'),
            style: TextStyle(fontSize: 18),
          ),
          const SizedBox(height: 24),
          FilledButton(
            key: const Key('export-pdf-share'),
            style: FilledButton.styleFrom(minimumSize: const Size(48, 56)),
            onPressed: busy ? null : share,
            child: Text(
              busy ? PdfExportStrings.busy : PdfExportStrings.share,
              style: const TextStyle(fontSize: 18),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}
