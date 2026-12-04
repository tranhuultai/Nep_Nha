import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/paths.dart';
import 'nepnha/nepnha_screen.dart';
import 'pdf/pdf_export_screen.dart';

// Màn chọn kiểu xuất: sổ PDF (8.4) hoặc tệp .nepnha (8.3). Mở màn con bằng
// Navigator để không thêm path (test TV2 khóa cây route).
final List<RouteBase> exportRoutes = [
  GoRoute(path: AppPaths.export, builder: (_, _) => const ExportHubScreen()),
];

class ExportHubScreen extends StatelessWidget {
  const ExportHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    void open(Widget screen) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => screen));
    return Scaffold(
      key: const Key('stub-export'),
      appBar: AppBar(title: const Text('Xuất dữ liệu')),
      body: ListView(
        children: [
          ListTile(
            key: const Key('export-hub-pdf'),
            leading: const Icon(Icons.picture_as_pdf),
            title: const Text('Sổ gia phả PDF'),
            subtitle: const Text('In hoặc gửi cho họ hàng'),
            onTap: () => open(const PdfExportScreen()),
          ),
          ListTile(
            key: const Key('export-hub-nepnha'),
            leading: const Icon(Icons.archive),
            title: const Text('Tệp .nepnha'),
            subtitle: const Text('Sao lưu của tôi, gửi họ hàng, nhập tệp'),
            onTap: () => open(const NepnhaScreen()),
          ),
        ],
      ),
    );
  }
}
