import 'package:go_router/go_router.dart';

import '../../app/paths.dart';
import 'pdf/pdf_export_screen.dart';

// Story 8.4: /export là màn Xuất sổ gia phả PDF. Story 8.3 thêm mục `.nepnha`
// vào cùng màn hoặc tách route con.
final List<RouteBase> exportRoutes = [
  GoRoute(path: AppPaths.export, builder: (_, _) => const PdfExportScreen()),
];
