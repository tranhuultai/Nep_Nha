// Dựng app/assets/content.db từ content/ (story 6.1). Chạy từ thư mục Code:
//   dart run tools/build_content_db.dart [đường_ra.db]
import 'dart:io';

import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_tools/content_builder.dart';
import 'package:path/path.dart' as p;

void main(List<String> args) {
  // Tham số là ĐƯỜNG RA: chỉ nhận một tệp .db để không ghi đè nhầm tệp YAML hay tạo tệp "--help".
  if (args.length > 1 || (args.isNotEmpty && !args.first.endsWith('.db'))) {
    stderr.writeln(
      'Cách dùng: dart run tools/build_content_db.dart [đường_ra.db]',
    );
    exit(64);
  }
  final out = args.isNotEmpty
      ? args.first
      : p.join('app', 'assets', 'content.db');
  final r = buildContentDb(contentDir: 'content', outPath: out, log: stdout);
  switch (r) {
    case Ok(:final value):
      stdout.writeln(
        'Đã dựng $out: ${value.publish.published.length} thẻ phát hành, '
        '${value.publish.rejected.length} thẻ bị loại; '
        '${value.ritualsLoaded} mẫu văn khấn đã nạp, '
        '${value.ritualsSkipped} mẫu bị bỏ qua; '
        '${value.refusalTerms} cụm từ chối.',
      );
    case Err(:final failure):
      stderr.writeln('Dựng thất bại: ${(failure as Unknown).cause}');
      exit(1);
  }
}
