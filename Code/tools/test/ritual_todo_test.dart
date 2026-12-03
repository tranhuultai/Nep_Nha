// Story 6.1b: (1) cổng phát hành loại thẻ còn TODO(người soạn); (2) build_content_db kiểm
// schema content/rituals/*.yaml theo content/schema/ritual.schema.json và chỉ nạp mẫu đủ điều kiện.
// Chạy từ Code/tools: `dart test`. Fixture: tools/test/fixtures/{todo-card,ritual/<ca>}/.
//
// API (RED), không đổi chữ ký buildContentDb của story 6.1 (tools/lib/content_builder.dart):
//   - contentDir/rituals/*.yaml (không đệ quy, sắp theo tên file) được đọc.
//   - File sai schema (thiếu khóa bắt buộc id/title/occasion/body/author/sources, thừa khóa lạ,
//     tier ngoài A/B/C/D, sai kiểu...) => buildContentDb trả Err(Unknown(<thông điệp có tên file>)).
//     Khóa vắng mặt (kể cả author) là lỗi schema => Err, không phải "bỏ qua".
//   - File hợp schema nhưng body/title/occasion chứa 'TODO(' hoặc sources rỗng => KHÔNG nạp vào
//     bảng ritual_template, buildContentDb vẫn trả Ok.
//   - Thẻ bị cổng loại vì TODO: log ghi dòng '<id>: ... còn TODO(người soạn)'.
// Cột ritual_template theo ThuyetMinhChiTiet_2 §4.3 và tools/lib/content_builder.dart (6.1):
//   id, title, occasion, body, author, reviewed_by.
import 'dart:io';

import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_tools/content_builder.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

final _fx = p.join(Directory.current.path, 'test', 'fixtures');

late Directory _tmp;

Result<BuildReport> _build(String contentDir, {StringSink? log}) =>
    buildContentDb(
      contentDir: contentDir,
      outPath: p.join(_tmp.path, 'content.db'),
      log: log,
      schemaDir: '../content/schema',
    );

List<String> _ritualIds() {
  final db = sqlite3.open(
    p.join(_tmp.path, 'content.db'),
    mode: OpenMode.readOnly,
  );
  try {
    return db
        .select('SELECT id FROM ritual_template ORDER BY id')
        .map((r) => r['id'] as String)
        .toList();
  } finally {
    db.close();
  }
}

String _cause(Result<BuildReport> r) => switch (r) {
  Err(:final failure) => '${(failure as Unknown).cause}',
  Ok() => fail('đáng lẽ phải Err'),
};

void main() {
  setUp(() => _tmp = Directory.systemTemp.createTempSync('nepnha_6_1b_'));
  tearDown(() => _tmp.deleteSync(recursive: true));

  group('6.1b (1) thẻ còn TODO bị cổng loại', () {
    test('AC#3 TC-6.1b-01 thẻ đủ nguồn A, đã duyệt nhưng answer còn TODO: bị loại, '
        'log nêu "còn TODO(người soạn)"', () {
      final log = StringBuffer();
      final r = _build(p.join(_fx, 'todo-card'), log: log);
      expect(r, isA<Ok<BuildReport>>());
      final report = (r as Ok<BuildReport>).value.publish;
      expect(report.published, isEmpty);
      expect(report.rejected.map((x) => x.card.id), ['todo-answer']);
      expect(log.toString(), contains('todo-answer'));
      expect(log.toString(), contains('còn TODO(người soạn)'));
    });
  });

  group('6.1b (2) mẫu văn khấn trong content.db', () {
    test('AC#1 AC#2 TC-6.1b-02 mẫu hợp schema, không TODO, có nguồn: nạp vào '
        'ritual_template', () {
      expect(_build(p.join(_fx, 'ritual', 'ok')), isA<Ok<BuildReport>>());
      expect(_ritualIds(), ['ritual-ok']);
      final db = sqlite3.open(
        p.join(_tmp.path, 'content.db'),
        mode: OpenMode.readOnly,
      );
      addTearDown(db.close);
      final row = db.select('SELECT * FROM ritual_template').single;
      expect(row['title'], 'Mẫu thử đủ điều kiện');
      expect(row['occasion'], 'thu-nghiem');
      expect(row['body'], contains('{{danh_xung}}'));
      expect(row['author'], 'nguoi-soan');
      expect(row['reviewed_by'], 'nguoi-duyet');
    });

    test(
      'AC#2 TC-6.1b-03 mẫu còn TODO(người soạn) ở body: Ok nhưng không nạp',
      () {
        expect(
          _build(p.join(_fx, 'ritual', 'todo-body')),
          isA<Ok<BuildReport>>(),
        );
        expect(_ritualIds(), isEmpty);
      },
    );

    test(
      'AC#2 TC-6.1b-04 mẫu sources rỗng (hợp schema): Ok nhưng không nạp',
      () {
        expect(
          _build(p.join(_fx, 'ritual', 'empty-sources')),
          isA<Ok<BuildReport>>(),
        );
        expect(_ritualIds(), isEmpty);
      },
    );

    test('AC#2 TC-6.1b-05 hai mẫu, một đạt một còn TODO: chỉ nạp mẫu đạt, '
        'không lỗi dựng', () {
      expect(_build(p.join(_fx, 'ritual', 'mixed')), isA<Ok<BuildReport>>());
      expect(_ritualIds(), ['ritual-mixed-ok']);
    });

    test(
      'AC#2 TC-6.1b-06 không có thư mục rituals/: Ok, ritual_template rỗng',
      () {
        expect(_build(p.join(_fx, 'todo-card')), isA<Ok<BuildReport>>());
        expect(_ritualIds(), isEmpty);
      },
    );
  });

  group('6.1b (2) AC#1 YAML mẫu văn khấn sai schema: dựng thất bại', () {
    for (final c in [
      ('extra-field', 'extra-field.yaml', 'thừa khóa ngoài schema'),
      ('missing-occasion', 'missing-occasion.yaml', 'thiếu occasion'),
      ('bad-tier', 'bad-tier.yaml', 'tier ngoài A/B/C/D'),
      ('missing-author', 'missing-author.yaml', 'thiếu author'),
    ]) {
      test('AC#1 TC-6.1b-07 ${c.$3}: Err, thông điệp nêu tên file ${c.$2}', () {
        final r = _build(p.join(_fx, 'ritual', c.$1));
        expect(r, isA<Err<BuildReport>>());
        expect(_cause(r), contains(c.$2));
      });
    }

    test(
      'AC#1 TC-6.1b-08 YAML hỏng trong rituals/: Err, không ném exception',
      () {
        final dir = Directory(p.join(_tmp.path, 'nội dung', 'rituals'))
          ..createSync(recursive: true);
        File(p.join(dir.path, 'hong.yaml')).writeAsStringSync('id: [chua dong');
        expect(
          buildContentDb(
            contentDir: p.join(_tmp.path, 'nội dung'),
            outPath: p.join(_tmp.path, 'out', 'content.db'),
            schemaDir: '../content/schema',
          ),
          isA<Err<BuildReport>>(),
        );
      },
    );
  });
}
