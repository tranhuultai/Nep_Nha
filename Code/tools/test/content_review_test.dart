// Test tái hiện 13 lỗi phản biện của 6.1 (L1..L13). Dữ liệu giả rõ ràng, không phải nội dung phong tục.
import 'dart:convert';
import 'dart:io';

import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_tools/content_builder.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import 'support.dart';

late Directory tmp;

String get content => p.join(tmp.path, 'content');
String get out => p.join(tmp.path, 'out', 'content.db');

String srcBlock(
  String tier,
  String title,
  String publisher, {
  int? year = 2020,
  String locator = 'tr. 1',
}) =>
    '''
  - tier: $tier
    title: $title
    publisher: $publisher
${year == null ? '' : '    year: $year\n'}    locator: $locator
''';

String card(String id, String sources) =>
    '''
id: $id
topic: thu-nghiem
title: Thẻ thử $id
answer: Nội dung thử nghiệm.
author: nguoi-soan
reviewed_by: nguoi-duyet
sources:
$sources
revisions:
  - date: "2026-01-01"
    summary: Tạo thẻ thử
sample_questions:
  - Câu hỏi thử số một?
  - Câu hỏi thử số hai?
  - Câu hỏi thử số ba?
''';

String ritual(
  String id, {
  String title = 'Mẫu thử',
  String body = '"Nội dung thử, gọi {{danh_xung}}."',
  String tier = 'B',
  String locator = 'tr. 7',
  String extra = '',
  String? reviewer = 'nguoi-duyet',
}) =>
    '''
id: $id
title: $title
occasion: thu-nghiem
body: $body
author: nguoi-soan
${reviewer == null ? '' : 'reviewed_by: $reviewer'}
$extra
sources:
  - tier: $tier
    title: Sách thử bậc $tier
    publisher: NXB thử
    year: 2019
    locator: $locator
''';

String catalog(
  List<(String id, String tier, String title, String pub, int? year)> l,
) =>
    'sources:\n${[for (final (id, t, ti, pu, y) in l) '  - id: $id\n    tier: $t\n    title: $ti\n    publisher: $pu\n${y == null ? '' : '    year: $y\n'}'].join()}';

List<int> utf16(String s) => [
  0xFF,
  0xFE,
  for (final u in s.codeUnits) ...[u & 0xFF, u >> 8],
];

List<Map<String, Object?>> q(String sql) {
  final db = sqlite3.open(out, mode: OpenMode.readOnly);
  try {
    return db.select(sql).map((r) => Map<String, Object?>.of(r)).toList();
  } finally {
    db.close();
  }
}

Result<BuildReport> run({StringSink? log}) => build(content, out, log: log);

void main() {
  setUp(() => tmp = Directory.systemTemp.createTempSync('l_'));
  tearDown(() {
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  group('L1 trùng id mẫu không được phá content.db', () {
    test('L1 hai mẫu cùng id: Err nêu cả hai tệp, DB cũ nguyên từng byte, không còn tệp tạm', () {
      writeTree(tmp, {
        'content/cards/a.yaml': card(
          'a',
          srcBlock('A', 'Nguồn thử', 'Cơ quan thử'),
        ),
        'content/rituals/r1.yaml': ritual('r1'),
      });
      expect(run(), isA<Ok>());
      final before = File(out).readAsBytesSync();

      writeTree(tmp, {'content/rituals/r1-DESKTOP-ABC.yaml': ritual('r1')});
      final msg = errText(run());

      expect(msg, contains('r1.yaml'));
      expect(msg, contains('r1-DESKTOP-ABC.yaml'));
      expect(File(out).readAsBytesSync(), before);
      expect(
        Directory(p.dirname(out)).listSync().map((f) => p.basename(f.path)),
        ['content.db'],
      );
    });

    test('L1 chưa có DB mà dựng lỗi thì không được tạo DB hỏng và thư mục xóa được (không khóa tệp)', () {
      writeTree(tmp, {
        'content/rituals/r1.yaml': ritual('r1'),
        'content/rituals/r1-copy.yaml': ritual('r1'),
      });
      expect(run(), isA<Err>());
      expect(File(out).existsSync(), isFalse);
      final d = Directory(p.dirname(out));
      if (d.existsSync()) d.deleteSync(recursive: true);
    });
  });

  group('L2 bậc tự khai phải khớp danh mục', () {
    test(
      'L2 danh mục C, thẻ khai A cho cùng nguồn: Err nêu tệp thẻ và tier',
      () {
        writeTree(tmp, {
          'content/sources.yaml': catalog([
            ('bai-bao', 'C', 'Bài báo thử', 'Báo thử', 2020),
          ]),
          'content/cards/a.yaml': card(
            'a',
            srcBlock('A', 'Bài báo thử', 'Báo thử'),
          ),
        });
        final msg = errText(run());
        expect(msg, contains('a.yaml'));
        expect(msg, contains('tier'));
        expect(File(out).existsSync(), isFalse);
      },
    );

    test('L2 danh mục A, thẻ khai D: Err (không loại oan trong im lặng)', () {
      writeTree(tmp, {
        'content/sources.yaml': catalog([
          ('bai-bao', 'A', 'Bài báo thử', 'Báo thử', 2020),
        ]),
        'content/cards/a.yaml': card(
          'a',
          srcBlock('D', 'Bài báo thử', 'Báo thử'),
        ),
      });
      expect(errText(run()), contains('a.yaml'));
    });

    test(
      'L2 không danh mục, hai thẻ khai cùng nguồn khác bậc (C và B): Err',
      () {
        writeTree(tmp, {
          'content/cards/a.yaml': card(
            'a',
            srcBlock('C', 'Bài báo thử', 'Báo thử'),
          ),
          'content/cards/b.yaml': card(
            'b',
            srcBlock('B', 'Bài báo thử', 'Báo thử'),
          ),
        });
        expect(run(), isA<Err>());
      },
    );

    test('L2 lệch chữ hoa ("Bài Báo thử") vẫn không né được danh mục', () {
      writeTree(tmp, {
        'content/sources.yaml': catalog([
          ('bai-bao', 'C', 'Bài báo thử', 'Báo thử', 2020),
        ]),
        'content/cards/a.yaml': card(
          'a',
          srcBlock('A', 'Bài Báo thử', 'Báo thử'),
        ),
      });
      expect(errText(run()), contains('a.yaml'));
    });

    test('L2 mẫu văn khấn khai B còn danh mục ghi D: Err nêu tệp mẫu', () {
      writeTree(tmp, {
        'content/sources.yaml': catalog([
          ('sach-b', 'D', 'Sách thử bậc B', 'NXB thử', 2019),
        ]),
        'content/rituals/r1.yaml': ritual('r1'),
      });
      expect(errText(run()), contains('r1.yaml'));
    });
  });

  group('L3 trùng id nguồn', () {
    test('L3 danh mục hai nguồn khác nhau cùng id sach-1: Err nêu id', () {
      writeTree(tmp, {
        'content/sources.yaml': catalog([
          ('sach-1', 'A', 'Nguồn thử MỘT', 'NXB một', 2001),
          ('sach-1', 'A', 'Nguồn thử HAI', 'NXB hai', 2002),
        ]),
        'content/cards/a.yaml': card(
          'a',
          srcBlock(
            'A',
            'Nguồn thử HAI',
            'NXB hai',
            year: 2002,
            locator: 'tr. 99',
          ),
        ),
      });
      final msg = errText(run());
      expect(msg, contains('sach-1'));
      expect(msg, contains('sources.yaml'));
    });

    test('L3 nguồn ngoài danh mục "Lễ tục" và "Lề túc" cùng NXB, năm: Err', () {
      writeTree(tmp, {
        'content/cards/a.yaml': card('a', srcBlock('A', 'Lễ tục', 'NXB thử')),
        'content/cards/b.yaml': card('b', srcBlock('A', 'Lề túc', 'NXB thử')),
      });
      expect(run(), isA<Err>());
    });

    test('L3 hai tên sách chữ Hán cùng viện, không năm (slug trùng): Err', () {
      writeTree(tmp, {
        'content/cards/a.yaml': card(
          'a',
          srcBlock('A', '禮俗', 'Viện thử', year: null),
        ),
        'content/cards/b.yaml': card(
          'b',
          srcBlock('A', '祭禮', 'Viện thử', year: null),
        ),
      });
      expect(run(), isA<Err>());
    });
  });

  group('L4 mẫu còn TODO không được nạp', () {
    for (final (name, r) in [
      ('locator TODO(người soạn)', ritual('r1', locator: 'TODO(người soạn)')),
      ('body "TODO: chép sau"', ritual('r1', body: '"TODO: chép sau"')),
    ]) {
      test(
        'L4 $name: Ok nhưng không có dòng ritual_template, ritual_citation',
        () {
          writeTree(tmp, {'content/rituals/r1.yaml': r});
          expect(run(), isA<Ok>());
          expect(q('SELECT id FROM ritual_template'), isEmpty);
          expect(q('SELECT * FROM ritual_citation'), isEmpty);
          expect(
            q(
              "SELECT * FROM source WHERE title LIKE '%TODO%' OR title LIKE '%Sách thử%'",
            ),
            isEmpty,
          );
        },
      );
    }
  });

  group('L5 cùng nguồn khai hai lần / lệch năm', () {
    test('L5 danh mục hai lần in cùng tên, NXB (1995 và 2015): Err', () {
      writeTree(tmp, {
        'content/sources.yaml': catalog([
          ('sach-1995', 'A', 'Sách thử', 'NXB thử', 1995),
          ('sach-2015', 'A', 'Sách thử', 'NXB thử', 2015),
        ]),
      });
      expect(errText(run()), contains('sources.yaml'));
    });

    test(
      'L5 thẻ ghi năm 1995, danh mục chỉ có bản 2015: Err nêu tệp thẻ và year',
      () {
        writeTree(tmp, {
          'content/sources.yaml': catalog([
            ('sach-2015', 'A', 'Sách thử', 'NXB thử', 2015),
          ]),
          'content/cards/a.yaml': card(
            'a',
            srcBlock('A', 'Sách thử', 'NXB thử', year: 1995, locator: 'tr. 12'),
          ),
        });
        final msg = errText(run());
        expect(msg, contains('a.yaml'));
        expect(msg, contains('year'));
      },
    );

    test('L5 cùng nguồn ở sources.yaml (A) và sources/them.yaml (C): Err nêu cả hai tệp', () {
      writeTree(tmp, {
        'content/sources.yaml': catalog([
          ('n-a', 'A', 'Sách thử', 'NXB thử', 2015),
        ]),
        'content/sources/them.yaml': catalog([
          ('n-c', 'C', 'Sách thử', 'NXB thử', 2015),
        ]),
      });
      final msg = errText(run());
      expect(msg, contains('sources.yaml'));
      expect(msg, contains('them.yaml'));
    });
  });

  group('L6 trùng id thẻ nêu tệp, gom đủ', () {
    test('L6 "a - Copy.yaml" trùng thẻ a: Err nêu cả hai tệp', () {
      writeTree(tmp, {
        'content/cards/x/a.yaml': card(
          'a',
          srcBlock('A', 'Nguồn thử', 'Cơ quan thử'),
        ),
        'content/cards/y/a - Copy.yaml': card(
          'a',
          srcBlock('A', 'Nguồn thử', 'Cơ quan thử'),
        ),
      });
      final msg = errText(run());
      expect(msg, contains('a.yaml'));
      expect(msg, contains('a - Copy.yaml'));
    });

    test('L6 hai cặp trùng (a, b): báo cả hai cặp trong một lần', () {
      final s = srcBlock('A', 'Nguồn thử', 'Cơ quan thử');
      writeTree(tmp, {
        'content/cards/a1.yaml': card('a', s),
        'content/cards/a2.yaml': card('a', s),
        'content/cards/b1.yaml': card('b', s),
        'content/cards/b2.yaml': card('b', s),
      });
      final msg = errText(run());
      expect(msg, contains('a2.yaml'));
      expect(msg, contains('b2.yaml'));
    });

    test('L6 trùng id không bị giấu khi có thẻ khác lỗi schema', () {
      final s = srcBlock('A', 'Nguồn thử', 'Cơ quan thử');
      writeTree(tmp, {
        'content/cards/a1.yaml': card('a', s),
        'content/cards/a2.yaml': card('a', s),
        'content/cards/z.yaml': card(
          'z',
          srcBlock('Z', 'Nguồn thử', 'Cơ quan thử'),
        ),
      });
      final msg = errText(run());
      expect(msg, contains('a2.yaml'));
      expect(msg, contains('z.yaml'));
    });
  });

  group('L7 tệp không phải UTF-8', () {
    final bad = card('b', srcBlock('Z', 'Nguồn thử', 'Cơ quan thử'));
    test('L7 thẻ UTF-16 cạnh thẻ sai tier: Err nêu cả hai tệp', () {
      writeTree(tmp, {'content/cards/b.yaml': bad});
      File(p.join(content, 'cards', 'a.yaml')).writeAsBytesSync(
        utf16(card('a', srcBlock('A', 'Nguồn thử', 'Cơ quan thử'))),
      );
      final msg = errText(run());
      expect(msg, contains('a.yaml'));
      expect(msg, contains('b.yaml'));
    });

    test(
      'L7 refusal_terms.yaml UTF-16 cạnh thẻ sai tier: Err nêu cả hai tệp',
      () {
        writeTree(tmp, {'content/cards/b.yaml': bad});
        File(p.join(content, 'refusal_terms.yaml'))
            .writeAsBytesSync(utf16('a:\n  - b\n'));
        final msg = errText(run());
        expect(msg, contains('refusal_terms.yaml'));
        expect(msg, contains('b.yaml'));
      },
    );

    test('L7 sources.yaml UTF-16 cạnh thẻ sai tier: Err nêu cả hai tệp', () {
      writeTree(tmp, {'content/cards/b.yaml': bad});
      File(p.join(content, 'sources.yaml'))
          .writeAsBytesSync(utf16(catalog([('x', 'A', 'T', 'P', 2000)])));
      final msg = errText(run());
      expect(msg, contains('sources.yaml'));
      expect(msg, contains('b.yaml'));
    });
  });

  group('L8 tệp bị bỏ qua im lặng', () {
    final s = srcBlock(
      'E',
      'Nguồn thử',
      'Cơ quan thử',
    ); // sai schema: nếu được nạp thì phải lỗi
    for (final path in [
      'cards/ban-tho.yml',
      'cards/BAN-THO.YAML',
      'cards/ban-tho.yaml.txt',
      'rituals/gio/r.yaml',
    ]) {
      test('L8 $path: Err nêu tệp', () {
        writeTree(tmp, {
          'content/$path': path.startsWith('rituals')
              ? ritual('r1')
              : card('a', s),
        });
        expect(errText(run()), contains(p.basename(path)));
      });
    }
    for (final path in ['sources.yml', 'refusal_terms.yml']) {
      test('L8 $path ở gốc content: Err nêu tệp', () {
        writeTree(tmp, {'content/$path': 'a: [b]\n'});
        expect(errText(run()), contains(path));
      });
    }
  });

  group('L9 mẫu bị loại và số liệu phải lộ ra', () {
    test(
      'L9 mẫu còn TODO ở title: log nêu id r1, báo cáo đếm 1 mẫu bị bỏ qua',
      () {
        writeTree(tmp, {
          'content/rituals/r1.yaml': ritual('r1', title: 'TODO(người soạn)'),
        });
        final log = StringBuffer();
        final r = run(log: log);
        expect(r, isA<Ok<BuildReport>>());
        expect(log.toString(), contains('r1'));
        expect((r as Ok<BuildReport>).value.ritualsSkipped, 1);
        expect(r.value.ritualsLoaded, 0);
      },
    );

    test('L9 thiếu refusal_terms.yaml: log nêu refusal_terms, báo cáo có 0 cụm từ chối', () {
      writeTree(tmp, {'content/rituals/r1.yaml': ritual('r1')});
      final log = StringBuffer();
      final r = run(log: log) as Ok<BuildReport>;
      expect(log.toString(), contains('refusal_terms'));
      expect(r.value.refusalTerms, 0);
      expect(r.value.ritualsLoaded, 1);
    });

    test('L9 CLI in số mẫu văn khấn trên dòng kết quả', () {
      final res = Process.runSync(
        Platform.resolvedExecutable,
        ['run', 'tools/build_content_db.dart', out],
        workingDirectory: '..',
        stdoutEncoding: utf8,
        stderrEncoding: utf8,
      );
      expect(res.exitCode, 0, reason: '${res.stderr}');
      expect('${res.stdout}', matches(RegExp(r'\d+ mẫu')));
    });
  });

  group('L10 body mẫu không được rỗng', () {
    for (final (name, body) in [
      ('chuỗi rỗng', '""'),
      ('chỉ dấu cách', '"   "'),
      ('block rỗng', '|\n'),
    ]) {
      test('L10 body $name: Err nêu body và tệp', () {
        writeTree(tmp, {'content/rituals/r1.yaml': ritual('r1', body: body)});
        final msg = errText(run());
        expect(msg, contains('r1.yaml'));
        expect(msg, contains('body'));
      });
    }
  });

  group('L11 mẫu phải qua cổng nguồn và người duyệt', () {
    test('L11 mẫu chỉ có nguồn bậc D: Ok nhưng không nạp, log nêu id', () {
      writeTree(tmp, {'content/rituals/d.yaml': ritual('d', tier: 'D')});
      final log = StringBuffer();
      final r = run(log: log) as Ok<BuildReport>;
      expect(q('SELECT id FROM ritual_template'), isEmpty);
      expect(r.value.ritualsSkipped, 1);
      expect(log.toString(), contains('d'));
    });

    for (final (name, reviewer) in [
      ('thiếu reviewed_by', null),
      ('reviewed_by rỗng', "''"),
      ('reviewed_by chỉ có khoảng trắng', "'   '"),
    ]) {
      test('L11 $name: không nạp, báo chưa có người duyệt', () {
        writeTree(tmp, {
          'content/rituals/kd.yaml': ritual('kd', reviewer: reviewer),
        });
        final log = StringBuffer();
        final r = run(log: log) as Ok<BuildReport>;
        expect(q('SELECT id FROM ritual_template'), isEmpty);
        expect(r.value.ritualsSkipped, 1);
        expect(log.toString(), contains('kd: chưa có người duyệt'));
      });
    }

    test('L11 reviewed_by trùng author: không nạp', () {
      writeTree(tmp, {
        'content/rituals/tu.yaml': ritual('tu', reviewer: 'nguoi-soan'),
      });
      final r = run() as Ok<BuildReport>;
      expect(q('SELECT id FROM ritual_template'), isEmpty);
      expect(r.value.ritualsSkipped, 1);
    });

    test(
      'L11 mẫu bậc B, reviewed_by khác author: được nạp (không chặn oan)',
      () {
        writeTree(tmp, {'content/rituals/ok.yaml': ritual('ok')});
        run();
        expect(q('SELECT id FROM ritual_template').map((r) => r['id']), ['ok']);
      },
    );
  });

  group('L12 CLI không nhận tham số không phải .db', () {
    test('L12 tham số là tệp .yaml: mã 64, tệp YAML còn nguyên', () {
      final y = File(p.join(tmp.path, 'ban-tho.yaml'))
        ..writeAsStringSync('id: a\n');
      final res = Process.runSync(Platform.resolvedExecutable, [
        'run',
        'tools/build_content_db.dart',
        y.path,
      ], workingDirectory: '..');
      expect(res.exitCode, 64, reason: '${res.stdout}${res.stderr}');
      expect(y.readAsStringSync(), 'id: a\n');
    });

    test('L12 --help: mã 64 và không tạo tệp tên "--help"', () {
      final cwd = Directory(p.join(tmp.path, 'cwd'))..createSync();
      final script = p.absolute('build_content_db.dart');
      final res = Process.runSync(Platform.resolvedExecutable, [
        'run',
        script,
        '--help',
      ], workingDirectory: cwd.path);
      expect(res.exitCode, 64, reason: '${res.stdout}${res.stderr}');
      expect(File(p.join(cwd.path, '--help')).existsSync(), isFalse);
    });
  });

  group('L13 chỗ trống {{...}} của body', () {
    for (final body in [
      '{{ tin_chu }}',
      '{{danh_xưng}}',
      '{{ngay_am_lich}}',
      '{{ho_ten}}',
      '{danh_xung}',
    ]) {
      test('L13 body "$body": Err nêu body', () {
        writeTree(tmp, {
          'content/rituals/r1.yaml': ritual('r1', body: '"Con là $body."'),
        });
        final msg = errText(run());
        expect(msg, contains('r1.yaml'));
        expect(msg, contains('body'));
      });
    }

    test('L13 đủ sáu chỗ trống hợp lệ: Ok và nạp mẫu', () {
      writeTree(tmp, {
        'content/rituals/r1.yaml': ritual(
          'r1',
          body: '"{{ngay_am}} {{can_chi}} {{tin_chu}} {{noi_o}} {{danh_xung}} {{ho_ten_nguoi_duoc_cung}}"',
        ),
      });
      expect(run(), isA<Ok>());
      expect(q('SELECT id FROM ritual_template').map((r) => r['id']), ['r1']);
    });
  });
}
