// Story 6.1 AC#1 (phần thiếu): buildContentDb kiểm MỌI YAML thẻ/nguồn/mẫu văn khấn theo
// content/schema/*.schema.json; gom tất cả lỗi; có lỗi thì Err và KHÔNG ghi DB.
//
// API (RED):
//   buildContentDb({..., String? schemaDir})  // mặc định p.join(contentDir, 'schema')
//   Err(Unknown(cause)): cause là một chuỗi chứa MỌI lỗi, mỗi lỗi nêu đường dẫn tệp (hoặc tên tệp),
//   đường dẫn trường dạng sources[0].tier, và lý do. Thiếu thư mục/tệp schema, schema hỏng, schema
//   có từ khóa ràng buộc ngoài tập hỗ trợ (ví dụ oneOf) => Err, không ném exception.
//   build_content_db.dart: có lỗi nội dung => in stderr, thoát mã khác 0.
import 'dart:convert';
import 'dart:io';

import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_tools/content_builder.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import 'support.dart';

late Directory _tmp;
late String _content;
late String _out;

void main() {
  setUp(() {
    _tmp = Directory.systemTemp.createTempSync('nepnha_6_1_schema_');
    _content = p.join(_tmp.path, 'nội dung');
    _out = p.join(_tmp.path, 'đầu ra', 'content.db');
  });
  tearDown(() => _tmp.deleteSync(recursive: true));

  Result<BuildReport> run(
    Map<String, String> files, {
    String? schemaDir = kSchemaDir,
  }) {
    writeTree(Directory(_content)..createSync(recursive: true), files);
    return build(_content, _out, schemaDir: schemaDir);
  }

  int count(String table) {
    final db = sqlite3.open(_out, mode: OpenMode.readOnly);
    try {
      return db.select('SELECT count(*) AS n FROM $table').single['n'] as int;
    } finally {
      db.close();
    }
  }

  group('AC#1 thẻ', () {
    test('AC#1 một thẻ hợp lệ: Ok và có trong DB', () {
      final r = run({'cards/a.yaml': cardYaml('the-1')});
      expect(r, isA<Ok<BuildReport>>());
      expect(count('card'), 1);
    });

    test('AC#1 thẻ thiếu trường (answer): Err nêu tên tệp và trường', () {
      final text = errText(
        run({
          'cards/thieu.yaml': cardYaml('the-2')
              .replaceFirst('answer: Nội dung thử nghiệm.\n', ''),
        }),
      );
      expect(text, contains('thieu.yaml'));
      expect(text, contains('answer'));
    });

    test('AC#1 thẻ reviewed_by trùng author: hợp schema (Ok), bị cổng loại, không vào DB', () {
      final r = run({
        'cards/ok.yaml': cardYaml('the-ok'),
        'cards/tu-duyet.yaml': cardYaml(
          'the-tu-duyet',
          author: 'an',
          reviewedBy: 'an',
        ),
      });
      expect(r, isA<Ok<BuildReport>>());
      final report = (r as Ok<BuildReport>).value.publish;
      expect(report.rejected.map((x) => x.card.id), ['the-tu-duyet']);
      expect(report.rejected.single.reasons, [PublishRejection.selfReviewed]);
      expect(count('card'), 1);
    });

    test('AC#1 thẻ không có reviewed_by vẫn hợp schema (cổng báo lý do, không phải lỗi dựng)', () {
      final r = run({'cards/a.yaml': cardYaml('the-3', reviewedBy: null)});
      expect(r, isA<Ok<BuildReport>>());
      expect((r as Ok<BuildReport>).value.publish.rejected, hasLength(1));
    });

    test('AC#1 khóa lạ ở gốc thẻ: Err nêu khóa', () {
      final text = errText(
        run({'cards/a.yaml': cardYaml('the-4', extra: 'khoa_la: x\n')}),
      );
      expect(text, contains('khoa_la'));
      expect(text, contains('a.yaml'));
    });

    test('AC#1 khóa lạ trong sources[0]: Err nêu đường dẫn sources[0]', () {
      final text = errText(
        run({
          'cards/a.yaml': cardYaml('the-5').replaceFirst(
            '    locator: Điều 1\n',
            '    locator: Điều 1\n    ghi_chu: x\n',
          ),
        }),
      );
      expect(text, contains('sources[0]'));
      expect(text, contains('ghi_chu'));
    });

    test('AC#1 sai enum tier (E): Err nêu sources[0].tier', () {
      final text = errText(run({'cards/a.yaml': cardYaml('the-6', tier: 'E')}));
      expect(text, contains('sources[0].tier'));
      expect(text, contains('a.yaml'));
    });

    test('AC#1 tier viết thường (a) cũng sai enum', () {
      expect(
        errText(run({'cards/a.yaml': cardYaml('the-7', tier: 'a')})),
        contains('sources[0].tier'),
      );
    });

    test('AC#1 chỉ 2 câu hỏi mẫu (< 3): Err nêu sample_questions', () {
      final y = cardYaml('the-8').replaceFirst('  - Câu hỏi thử số ba?\n', '');
      expect(errText(run({'cards/a.yaml': y})), contains('sample_questions'));
    });

    test('AC#1 câu hỏi mẫu rỗng: Err nêu sample_questions[2]', () {
      final y = cardYaml('the-9').replaceFirst('Câu hỏi thử số ba?', '""');
      expect(
        errText(run({'cards/a.yaml': y})),
        contains('sample_questions[2]'),
      );
    });

    test(
      'AC#1 ngày revision sai dạng (01/01/2026): Err nêu revisions[0].date',
      () {
        final y = cardYaml('the-10')
            .replaceFirst('"2026-01-01"', '"01/01/2026"');
        expect(
          errText(run({'cards/a.yaml': y})),
          contains('revisions[0].date'),
        );
      },
    );

    test('AC#1 ngày revision không ngoặc: yaml trả chuỗi nên hợp schema (kiểm đúng kiểu yaml trả)', () {
      final y = cardYaml('the-11').replaceFirst('"2026-01-01"', '2026-01-01');
      expect(run({'cards/a.yaml': y}), isA<Ok<BuildReport>>());
    });

    test('AC#1 year có ngoặc là chuỗi, schema đòi integer: Err nêu sources[0].year', () {
      final y = cardYaml('the-12').replaceFirst('year: 2020', 'year: "2020"');
      expect(errText(run({'cards/a.yaml': y})), contains('sources[0].year'));
    });

    test('AC#1 reviewed_by để trống (null): Err nêu reviewed_by, không ném exception', () {
      final y = cardYaml('the-13', reviewedBy: null, extra: 'reviewed_by:\n');
      expect(errText(run({'cards/a.yaml': y})), contains('reviewed_by'));
    });

    test('AC#1 trường chuỗi rỗng (title: ""): Err nêu title (minLength)', () {
      expect(
        errText(run({'cards/a.yaml': cardYaml('the-14', title: '""')})),
        contains('title'),
      );
    });

    test('AC#1 tệp thẻ rỗng: Err nêu tên tệp, không ném exception', () {
      expect(errText(run({'cards/rong.yaml': ''})), contains('rong.yaml'));
    });

    test('AC#1 gốc thẻ là danh sách thay vì mapping: Err', () {
      expect(
        errText(run({'cards/ds.yaml': '- a\n- b\n'})),
        contains('ds.yaml'),
      );
    });

    test('AC#1 thẻ trong thư mục con (cards/ranh-gioi/) cũng bị kiểm', () {
      final text = errText(
        run({'cards/ranh-gioi/loi.yaml': cardYaml('the-15', tier: 'Z')}),
      );
      expect(text, contains('loi.yaml'));
    });

    test('AC#1 chuỗi rất dài (answer 20000 ký tự, tiêu đề 5000): Ok và lưu nguyên vẹn', () {
      final longAnswer = 'Ư' * 20000;
      final y = cardYaml(
        'the-16',
        title: 'T' * 5000,
      ).replaceFirst('Nội dung thử nghiệm.', longAnswer);
      expect(run({'cards/a.yaml': y}), isA<Ok<BuildReport>>());
      final db = sqlite3.open(_out, mode: OpenMode.readOnly);
      addTearDown(db.close);
      final row = db.select('SELECT title, answer FROM card').single;
      expect((row['answer'] as String).length, 20000);
      expect((row['title'] as String).length, 5000);
    });

    test('AC#1 thư mục cards/ rỗng hoặc không có: Ok, 0 thẻ', () {
      final r = run({'sources.yaml': validSourcesYaml});
      expect(r, isA<Ok<BuildReport>>());
      expect(count('card'), 0);
    });
  });

  group('AC#1 nguồn và mẫu văn khấn', () {
    test(
      'AC#1 sources.yaml tier sai: Err nêu sources.yaml và sources[0].tier',
      () {
        final text = errText(
          run({
            'sources.yaml': validSourcesYaml.replaceFirst('tier: B', 'tier: Z'),
          }),
        );
        expect(text, contains('sources.yaml'));
        expect(text, contains('sources[0].tier'));
      },
    );

    test('AC#1 sources/bo-sung.yaml thiếu publisher ở mục thứ hai: Err nêu sources[1].publisher', () {
      final y = '''
sources:
  - id: a
    tier: A
    title: Nguồn một
    publisher: Cơ quan một
  - id: b
    tier: A
    title: Nguồn hai
''';
      final text = errText(run({'sources/bo-sung.yaml': y}));
      expect(text, contains('bo-sung.yaml'));
      expect(text, contains('sources[1].publisher'));
    });

    test('AC#1 nguồn thiếu id (schema nguồn bắt buộc id): Err', () {
      final y = 'sources:\n  - tier: A\n    title: T\n    publisher: P\n';
      expect(errText(run({'sources.yaml': y})), contains('id'));
    });

    test('AC#1 mẫu văn khấn thiếu locator trong sources[0]: Err nêu sources[0].locator', () {
      final y = ritualYaml('r1').replaceFirst('    locator: tr. 7\n', '');
      final text = errText(run({'rituals/r1.yaml': y}));
      expect(text, contains('r1.yaml'));
      expect(text, contains('sources[0].locator'));
    });

    test('AC#1 mẫu văn khấn body không phải chuỗi (số): Err nêu body', () {
      final y = ritualYaml('r2')
          .replaceFirst(RegExp(r'body: ".*"'), 'body: 123');
      expect(errText(run({'rituals/r2.yaml': y})), contains('body'));
    });

    test('AC#1 mẫu còn TODO và thẻ còn TODO vẫn hợp schema: Ok, chỉ không được nạp', () {
      final r = run({
        'rituals/todo.yaml': ritualYaml(
          'r3',
          body: 'TODO(người soạn): chép từ nguồn.',
        ),
        'cards/todo.yaml': cardYaml('the-todo')
            .replaceFirst('Nội dung thử nghiệm.', '"TODO(người soạn): điền."'),
      });
      expect(r, isA<Ok<BuildReport>>());
      expect(count('ritual_template'), 0);
      expect(count('card'), 0);
    });
  });

  group('AC#1 gom mọi lỗi, không ghi DB khi có lỗi', () {
    test(
      'AC#1 nhiều lỗi ở nhiều tệp: một Err chứa đủ từng tệp và từng trường',
      () {
        final text = errText(
          run({
            'cards/a.yaml': cardYaml('a')
                .replaceFirst('answer: Nội dung thử nghiệm.\n', ''),
            'cards/ranh-gioi/b.yaml': cardYaml('b', tier: 'E'),
            'cards/c.yaml': cardYaml('c', extra: 'khoa_la: 1\n'),
            'sources.yaml': validSourcesYaml.replaceFirst('tier: B', 'tier: Q'),
            'rituals/r.yaml': ritualYaml('r')
                .replaceFirst('    locator: tr. 7\n', ''),
          }),
        );
        for (final needle in [
          'a.yaml', 'answer', //
          'b.yaml', 'sources[0].tier', //
          'c.yaml', 'khoa_la', //
          'sources.yaml', //
          'r.yaml', 'sources[0].locator', //
        ]) {
          expect(
            text,
            contains(needle),
            reason: 'thiếu "$needle" trong:\n$text',
          );
        }
      },
    );

    test('AC#1 nhiều lỗi ngay trong MỘT thẻ: báo đủ cả hai', () {
      final y = cardYaml(
        'x',
        tier: 'E',
      ).replaceFirst('  - Câu hỏi thử số ba?\n', '');
      final text = errText(run({'cards/x.yaml': y}));
      expect(text, contains('sources[0].tier'));
      expect(text, contains('sample_questions'));
    });

    test('AC#1 có lỗi: content.db cũ còn nguyên từng byte', () {
      expect(run({'cards/ok.yaml': cardYaml('ok')}), isA<Ok<BuildReport>>());
      final before = File(_out).readAsBytesSync();
      File(p.join(_content, 'cards', 'hong.yaml'))
          .writeAsStringSync(cardYaml('hong', tier: 'E'));
      expect(build(_content, _out), isA<Err<BuildReport>>());
      expect(File(_out).readAsBytesSync(), before);
    });

    test('AC#1 có lỗi và chưa có DB: không tạo tệp DB', () {
      expect(
        run({'cards/x.yaml': cardYaml('x', tier: 'E')}),
        isA<Err<BuildReport>>(),
      );
      expect(File(_out).existsSync(), isFalse);
    });

    test('AC#1 YAML hỏng cạnh thẻ lỗi schema: vẫn Err, báo thẻ lỗi', () {
      final text = errText(
        run({
          'cards/hong.yaml': 'id: [chua dong',
          'cards/b.yaml': cardYaml('b', tier: 'E'),
        }),
      );
      expect(text, contains('hong.yaml'));
      expect(text, contains('b.yaml'));
    });
  });

  group('AC#1 schemaDir', () {
    test('AC#1 mặc định schemaDir = contentDir/schema: có schema thì Ok', () {
      final schema = Directory(p.join(_content, 'schema'))
        ..createSync(recursive: true);
      for (final n in ['card', 'source', 'ritual']) {
        File(p.join(kSchemaDir, '$n.schema.json'))
            .copySync(p.join(schema.path, '$n.schema.json'));
      }
      writeTree(Directory(_content), {'cards/a.yaml': cardYaml('a')});
      expect(build(_content, _out, schemaDir: null), isA<Ok<BuildReport>>());
    });

    test('AC#1 mặc định schemaDir mà contentDir/schema không có: Err, không tạo DB', () {
      writeTree(Directory(_content)..createSync(recursive: true), {
        'cards/a.yaml': cardYaml('a'),
      });
      expect(build(_content, _out, schemaDir: null), isA<Err<BuildReport>>());
      expect(File(_out).existsSync(), isFalse);
    });

    test('AC#1 schemaDir trỏ thư mục không tồn tại: Err', () {
      expect(
        run({
          'cards/a.yaml': cardYaml('a'),
        }, schemaDir: p.join(_tmp.path, 'khong-co')),
        isA<Err<BuildReport>>(),
      );
    });

    test('AC#1 schema dùng từ khóa ràng buộc lạ (oneOf): Err nêu rõ từ khóa, không bỏ qua lặng lẽ', () {
      final dir = Directory(p.join(_tmp.path, 'schema-la'))..createSync();
      for (final n in ['source', 'ritual']) {
        File(p.join(kSchemaDir, '$n.schema.json'))
            .copySync(p.join(dir.path, '$n.schema.json'));
      }
      final card = jsonDecode(
        File(p.join(kSchemaDir, 'card.schema.json')).readAsStringSync(),
      ) as Map<String, dynamic>;
      (card['properties'] as Map<String, dynamic>)['topic'] = {
        'oneOf': <Object>[],
      };
      File(p.join(dir.path, 'card.schema.json'))
          .writeAsStringSync(jsonEncode(card));
      final text = errText(
        run({'cards/a.yaml': cardYaml('a')}, schemaDir: dir.path),
      );
      expect(text, contains('oneOf'));
    });

    test('AC#1 schema hỏng JSON: Err, không ném exception', () {
      final dir = Directory(p.join(_tmp.path, 'schema-hong'))..createSync();
      for (final n in ['card', 'source', 'ritual']) {
        File(p.join(dir.path, '$n.schema.json'))
            .writeAsStringSync('{ không phải json');
      }
      expect(
        run({'cards/a.yaml': cardYaml('a')}, schemaDir: dir.path),
        isA<Err<BuildReport>>(),
      );
    });

    test('AC#1 từ khóa chú thích (title, description, \$id) bị bỏ qua: schema thật dùng chúng mà thẻ hợp lệ vẫn Ok', () {
      final card = jsonDecode(
        File(p.join(kSchemaDir, 'card.schema.json')).readAsStringSync(),
      ) as Map;
      expect(card.keys, containsAll([r'$id', 'title']));
      expect(run({'cards/a.yaml': cardYaml('a')}), isA<Ok<BuildReport>>());
    });
  });

  group('AC#1 build_content_db.dart (CLI)', () {
    final script = p.absolute('build_content_db.dart');

    ProcessResult cli(Map<String, String> files) {
      final root = Directory(p.join(_tmp.path, 'Code'))..createSync();
      writeTree(root, {
        for (final e in files.entries) p.join('content', e.key): e.value,
      });
      final schema = Directory(p.join(root.path, 'content', 'schema'))
        ..createSync(recursive: true);
      for (final n in ['card', 'source', 'ritual']) {
        File(p.join(kSchemaDir, '$n.schema.json'))
            .copySync(p.join(schema.path, '$n.schema.json'));
      }
      return Process.runSync(
        Platform.resolvedExecutable,
        ['run', script, _out],
        workingDirectory: root.path,
        stdoutEncoding: utf8,
        stderrEncoding: utf8,
      );
    }

    test('AC#1 nội dung có lỗi schema: thoát mã khác 0, stderr nêu tệp và trường, không tạo DB', () {
      final r = cli({'cards/loi.yaml': cardYaml('loi', tier: 'E')});
      expect(r.exitCode, isNot(0), reason: '${r.stdout}\n${r.stderr}');
      expect(r.stderr as String, contains('loi.yaml'));
      expect(r.stderr as String, contains('sources[0].tier'));
      expect(File(_out).existsSync(), isFalse);
    });

    test('AC#1 nội dung hợp lệ: thoát mã 0 và có DB', () {
      final r = cli({'cards/ok.yaml': cardYaml('ok')});
      expect(r.exitCode, 0, reason: '${r.stdout}\n${r.stderr}');
      expect(File(_out).existsSync(), isTrue);
    });
  });
}
