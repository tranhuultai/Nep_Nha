// QA bổ sung story 6.1: ca biên lỗi nội dung trả Err, không ném exception (ADR-006).
import 'dart:io';

import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_tools/content_builder.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory work;
  setUp(() => work = Directory.systemTemp.createTempSync('nepnha_6_1_err_'));
  tearDown(() => work.deleteSync(recursive: true));

  Result<BuildReport> build(String yaml) {
    final cards = Directory(p.join(work.path, 'nội dung', 'cards'))
      ..createSync(recursive: true);
    File(p.join(cards.path, 'x.yaml')).writeAsStringSync(yaml);
    return buildContentDb(
      contentDir: p.join(work.path, 'nội dung'),
      outPath: p.join(work.path, 'out', 'content.db'),
      schemaDir: '../content/schema',
    );
  }

  test('AC#2 YAML hỏng: trả Err, không ném exception', () {
    expect(build('id: [chua dong'), isA<Err<BuildReport>>());
  });

  test('AC#2 thẻ thiếu trường bắt buộc (author): trả Err', () {
    expect(
      build('id: a\ntopic: t\ntitle: T\nanswer: A\n'),
      isA<Err<BuildReport>>(),
    );
  });

  test('AC#3 thẻ không có nguồn nào bị loại, không phải lỗi dựng', () {
    final r = build(
      'id: a\ntopic: t\ntitle: T\nanswer: A\nauthor: X\nreviewed_by: Y\n'
      'sources: []\nrevisions: []\nsample_questions: [Câu 1, Câu 2, Câu 3]\n',
    );
    expect(r, isA<Ok<BuildReport>>());
    expect((r as Ok<BuildReport>).value.publish.published, isEmpty);
    expect(r.value.publish.rejected, hasLength(1));
  });
}
