// Dùng chung cho test của tools (6.1). Dữ liệu giả rõ ràng, không phải nội dung phong tục.
import 'dart:io';

import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_tools/content_builder.dart';
import 'package:path/path.dart' as p;

/// Test chạy từ Code/tools; schema thật ở Code/content/schema.
const kSchemaDir = '../content/schema';

/// Ghi cây tệp [files] (đường dẫn tương đối -> nội dung) dưới [root]; trả [root].
String writeTree(Directory root, Map<String, String> files) {
  for (final e in files.entries) {
    final f = File(p.join(root.path, e.key));
    f.parent.createSync(recursive: true);
    f.writeAsStringSync(e.value);
  }
  return root.path;
}

/// Thẻ hợp schema. [tier], [author], [reviewedBy] đổi được; [extra] nối thêm vào cuối tệp.
String cardYaml(
  String id, {
  String tier = 'A',
  String author = 'nguoi-soan',
  String? reviewedBy = 'nguoi-duyet',
  String title = 'Thẻ thử',
  String extra = '',
}) =>
    '''
id: $id
topic: thu-nghiem
title: $title
answer: Nội dung thử nghiệm.
author: $author
${reviewedBy == null ? '' : 'reviewed_by: $reviewedBy'}
sources:
  - tier: $tier
    title: Nguồn thử
    publisher: Cơ quan thử
    year: 2020
    locator: Điều 1
revisions:
  - date: "2026-01-01"
    summary: Tạo thẻ thử
sample_questions:
  - Câu hỏi thử số một?
  - Câu hỏi thử số hai?
  - Câu hỏi thử số ba?
$extra''';

/// Mẫu văn khấn hợp schema, nguồn bậc B.
String ritualYaml(
  String id, {
  String body = 'Nội dung thử, gọi {{danh_xung}}.',
}) =>
    '''
id: $id
title: Mẫu thử $id
occasion: thu-nghiem
body: "$body"
author: nguoi-soan
reviewed_by: nguoi-duyet
sources:
  - tier: B
    title: Sách thử bậc B
    publisher: NXB thử
    year: 2019
    locator: tr. 7
''';

const validSourcesYaml = '''
sources:
  - id: thu-b
    tier: B
    title: Sách thử bậc B
    publisher: NXB thử
    year: 2019
''';

/// Dựng content.db từ [contentDir] với schema thật; trả kết quả thô.
Result<BuildReport> build(
  String contentDir,
  String outPath, {
  String? schemaDir = kSchemaDir,
  StringSink? log,
}) => schemaDir == null
    ? buildContentDb(contentDir: contentDir, outPath: outPath, log: log)
    : buildContentDb(
        contentDir: contentDir,
        outPath: outPath,
        schemaDir: schemaDir,
        log: log,
      );

/// Thông điệp lỗi của [r]; fail nếu là Ok.
String errText(Result<BuildReport> r) => switch (r) {
  Err(:final failure) => '${(failure as Unknown).cause}',
  Ok() => throw StateError('đáng lẽ phải Err'),
};
