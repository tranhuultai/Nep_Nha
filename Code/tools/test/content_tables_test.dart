// Story 6.1 (phần thiếu): bảng refusal_term, ritual_citation, dòng tiêu đề trong card_fts,
// và "nội dung thật" (../content) phải dựng được.
//
// API (RED):
//   refusal_term(category TEXT NOT NULL, term TEXT NOT NULL, PRIMARY KEY(category, term))
//     nạp từ contentDir/refusal_terms.yaml (map loại -> danh sách chuỗi).
//     Thiếu tệp: bảng có nhưng rỗng. Sai dạng (gốc không phải map, giá trị không phải danh sách,
//     phần tử không phải chuỗi): Err. Cụm từ trùng trong cùng loại: Ok, một dòng.
//   ritual_citation(ritual_id, source_id REFERENCES source(id), locator, PK ba cột)
//     mỗi nguồn của mỗi mẫu văn khấn ĐÃ NẠP một dòng; nguồn trùng (title, publisher) với danh mục
//     dùng id danh mục (như thẻ); nguồn được ghi vào bảng source. Mẫu không nạp (TODO) không có dòng.
//   card_fts: thêm một dòng cho tiêu đề mỗi thẻ (q_accented = title, q_plain = plain(title)).
import 'dart:io';

import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_tools/content_builder.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

import 'support.dart';

late Directory _tmp;
late String _content;
late String _out;

void main() {
  setUp(() {
    _tmp = Directory.systemTemp.createTempSync('nepnha_6_1_tables_');
    _content = p.join(_tmp.path, 'nội dung');
    _out = p.join(_tmp.path, 'content.db');
  });
  tearDown(() => _tmp.deleteSync(recursive: true));

  Result<BuildReport> run(Map<String, String> files) {
    final d = Directory(_content)..createSync(recursive: true);
    writeTree(d, files);
    return build(d.path, _out);
  }

  ResultSet q(String sql, [List<Object?> args = const []]) {
    final db = sqlite3.open(_out, mode: OpenMode.readOnly);
    try {
      return db.select(sql, args);
    } finally {
      db.close();
    }
  }

  Set<String> pairs(ResultSet r) => {
    for (final x in r) '${x['category']}|${x['term']}',
  };

  group('refusal_term', () {
    test('AC#2 nạp mọi cụm từ theo loại, giữ nguyên dấu tiếng Việt', () {
      final r = run({
        'refusal_terms.yaml':
            'boi-toan:\n  - xem số\n  - gọi hồn\ntu-vi:\n  - tử vi\n',
      });
      expect(r, isA<Ok<BuildReport>>());
      expect(pairs(q('SELECT * FROM refusal_term')), {
        'boi-toan|xem số',
        'boi-toan|gọi hồn',
        'tu-vi|tử vi',
      });
    });

    test('AC#2 cột refusal_term đúng tên và khóa chính (category, term)', () {
      run({'refusal_terms.yaml': 'a:\n  - x\n'});
      final cols = q("SELECT name, pk FROM pragma_table_info('refusal_term')");
      expect(
        {for (final c in cols) c['name']: c['pk']},
        {'category': 1, 'term': 2},
      );
    });

    test('AC#2 thiếu refusal_terms.yaml: Ok, bảng có và rỗng', () {
      expect(run({'sources.yaml': validSourcesYaml}), isA<Ok<BuildReport>>());
      expect(q('SELECT count(*) AS n FROM refusal_term').single['n'], 0);
    });

    test('AC#2 loại có danh sách rỗng: Ok, không có dòng', () {
      expect(
        run({'refusal_terms.yaml': 'trong: []\n'}),
        isA<Ok<BuildReport>>(),
      );
      expect(q('SELECT count(*) AS n FROM refusal_term').single['n'], 0);
    });

    test('AC#2 cụm từ trùng trong cùng loại: Ok, một dòng', () {
      expect(
        run({'refusal_terms.yaml': 'a:\n  - xem số\n  - xem số\n'}),
        isA<Ok<BuildReport>>(),
      );
      expect(q('SELECT count(*) AS n FROM refusal_term').single['n'], 1);
    });

    test('AC#2 cùng cụm từ ở hai loại: hai dòng', () {
      run({'refusal_terms.yaml': 'a:\n  - tử vi\nb:\n  - tử vi\n'});
      expect(q('SELECT count(*) AS n FROM refusal_term').single['n'], 2);
    });

    for (final c in [
      ('gốc là danh sách', '- xem số\n- gọi hồn\n'),
      ('giá trị loại là chuỗi', 'boi-toan: xem số\n'),
      ('phần tử không phải chuỗi', 'boi-toan:\n  - 123\n'),
      ('phần tử là mapping', 'boi-toan:\n  - a: b\n'),
      ('YAML hỏng', 'boi-toan: [chua dong\n'),
    ]) {
      test(
        'AC#2 sai dạng (${c.$1}): Err nêu refusal_terms.yaml, không tạo DB',
        () {
          final text = errText(run({'refusal_terms.yaml': c.$2}));
          expect(text, contains('refusal_terms.yaml'));
          expect(File(_out).existsSync(), isFalse);
        },
      );
    }
  });

  group('ritual_citation', () {
    test('AC#2 mẫu đã nạp có dòng nguồn: sách, bậc, nhà xuất bản, trang (7.3 hiện nguồn)', () {
      expect(
        run({'rituals/r1.yaml': ritualYaml('r1')}),
        isA<Ok<BuildReport>>(),
      );
      final row = q(
        '''
        SELECT s.title, s.tier, s.publisher, s.year, rc.locator FROM ritual_citation rc
        JOIN source s ON s.id = rc.source_id WHERE rc.ritual_id = 'r1' ''',
      ).single;
      expect(row['title'], 'Sách thử bậc B');
      expect(row['tier'], 'B');
      expect(row['publisher'], 'NXB thử');
      expect(row['year'], 2019);
      expect(row['locator'], 'tr. 7');
    });

    test('AC#2 cột ritual_citation và khóa chính ba cột', () {
      run({'rituals/r1.yaml': ritualYaml('r1')});
      final cols = q(
        "SELECT name, pk FROM pragma_table_info('ritual_citation')",
      );
      expect(
        {for (final c in cols) c['name']: c['pk']},
        {'ritual_id': 1, 'source_id': 2, 'locator': 3},
      );
    });

    test('AC#2 toàn vẹn khóa ngoại: ritual_id có trong ritual_template, source_id có trong source', () {
      run({'rituals/r1.yaml': ritualYaml('r1'), 'cards/a.yaml': cardYaml('a')});
      expect(q('PRAGMA foreign_key_check'), isEmpty);
      expect(
        q(
          'SELECT count(*) AS n FROM ritual_citation WHERE ritual_id NOT IN (SELECT id FROM ritual_template)',
        ).single['n'],
        0,
      );
    });

    test('AC#2 mẫu còn TODO (không nạp): không có dòng ritual_citation', () {
      run({
        'rituals/ok.yaml': ritualYaml('ok'),
        'rituals/todo.yaml': ritualYaml(
          'todo',
          body: 'TODO(người soạn): điền.',
        ),
      });
      expect(
        q('SELECT DISTINCT ritual_id FROM ritual_citation')
            .map((r) => r['ritual_id']),
        ['ok'],
      );
    });

    test('AC#2 mẫu có hai nguồn, và một nguồn hai trang: đủ dòng, không trùng', () {
      final y =
          ritualYaml('r2') +
          '  - tier: B\n    title: Sách thử bậc B\n    publisher: NXB thử\n    year: 2019\n    locator: tr. 9\n'
              '  - tier: A\n    title: Nguồn thử bậc A\n    publisher: Cơ quan thử\n    locator: Điều 3\n';
      run({'rituals/r2.yaml': y});
      final rows = q(
        'SELECT locator FROM ritual_citation WHERE ritual_id = ?',
        ['r2'],
      );
      expect(
        rows.map((r) => r['locator']).toList()..sort(),
        ['tr. 7', 'tr. 9', 'Điều 3']..sort(),
      );
    });

    test('AC#2 nguồn trùng (title, publisher) với danh mục dùng id danh mục, bảng source không nhân đôi', () {
      run({
        'sources.yaml': validSourcesYaml,
        'rituals/r1.yaml': ritualYaml('r1'),
      });
      expect(
        q('SELECT source_id FROM ritual_citation').single['source_id'],
        'thu-b',
      );
      expect(
        q("SELECT count(*) AS n FROM source WHERE title = 'Sách thử bậc B'")
            .single['n'],
        1,
      );
    });

    test('AC#2 không có thư mục rituals/: Ok, ritual_citation rỗng', () {
      expect(run({'cards/a.yaml': cardYaml('a')}), isA<Ok<BuildReport>>());
      expect(q('SELECT count(*) AS n FROM ritual_citation').single['n'], 0);
    });
  });

  group('card_fts có dòng tiêu đề (ADR-010)', () {
    test(
      'AC#5 mỗi thẻ có đúng (số câu hỏi mẫu + 1) dòng: câu hỏi và tiêu đề',
      () {
        run({'cards/a.yaml': cardYaml('a', title: 'Bàn thờ gia tiên')});
        expect(
          q("SELECT count(*) AS n FROM card_fts WHERE card_id = 'a'")
              .single['n'],
          4,
        );
        expect(
          q('SELECT count(*) AS n FROM sample_question').single['n'],
          3,
          reason: 'tiêu đề không thành câu hỏi mẫu',
        );
      },
    );

    test('AC#5 có dòng q_accented = tiêu đề, q_plain = TextNormalizer.plain(tiêu đề)', () {
      run({'cards/a.yaml': cardYaml('a', title: 'Đặt bàn thờ gia tiên')});
      final rows = q(
        "SELECT q_accented, q_plain FROM card_fts WHERE q_accented = 'Đặt bàn thờ gia tiên'",
      );
      expect(rows, hasLength(1));
      expect(
        rows.single['q_plain'],
        TextNormalizer.plain('Đặt bàn thờ gia tiên'),
      );
      expect(rows.single['q_plain'], 'dat ban tho gia tien');
    });

    test('AC#5 tìm cụm chỉ có trong tiêu đề (không có trong câu hỏi mẫu) ra đúng thẻ', () {
      run({'cards/a.yaml': cardYaml('a', title: 'Thượng lương')});
      final hit = q(
        "SELECT card_id FROM card_fts WHERE q_plain MATCH 'thuong luong'",
      );
      expect(hit.map((r) => r['card_id']), ['a']);
    });

    test('AC#5 thẻ bị loại không để lại dòng tiêu đề', () {
      run({
        'cards/ok.yaml': cardYaml('ok'),
        'cards/tu-duyet.yaml': cardYaml(
          'tu-duyet',
          author: 'an',
          reviewedBy: 'an',
          title: 'Tiêu đề bị loại',
        ),
      });
      expect(
        q("SELECT count(*) AS n FROM card_fts WHERE card_id = 'tu-duyet'")
            .single['n'],
        0,
      );
    });

    test('AC#5 tiêu đề có ký tự lạ (emoji, ngoặc kép, dấu %) vẫn được ghi', () {
      run({'cards/a.yaml': cardYaml('a', title: '\'Lễ "100%" 🙏 cúng\'')});
      expect(
        q("SELECT count(*) AS n FROM card_fts WHERE card_id = 'a'").single['n'],
        4,
      );
    });
  });

  group('nội dung thật (../content)', () {
    test(
      'AC#1 buildContentDb trên ../content thật theo schema thật phải Ok',
      () {
        final r = build('../content', _out);
        expect(
          r,
          isA<Ok<BuildReport>>(),
          reason: r is Err<BuildReport> ? errText(r) : '',
        );
      },
    );

    test(
      'AC#2 refusal_term thật khớp từng cụm trong content/refusal_terms.yaml',
      () {
        expect(build('../content', _out), isA<Ok<BuildReport>>());
        final y = loadYaml(
          File('../content/refusal_terms.yaml').readAsStringSync(),
        ) as YamlMap;
        final expected = {
          for (final e in y.entries)
            for (final t in e.value as YamlList) '${e.key}|$t',
        };
        expect(expected, isNotEmpty);
        expect(pairs(q('SELECT * FROM refusal_term')), expected);
      },
    );
  });
}
