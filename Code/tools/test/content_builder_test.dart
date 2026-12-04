// Story 6.1 AC#2, AC#3, AC#4, AC#5: dựng content.db từ fixture YAML (integration).
// Chạy từ thư mục Code/tools: `dart test`. Fixture: tools/test/fixtures/ (sources.yaml,
// sources/*.yaml, cards/**). Căn cứ bảng: ThuyetMinhChiTiet_2 §4.3 (card, sample_question,
// citation, source, revision, ritual_template) và architecture.md mục 5 (card_fts, content_meta).
//
// API cần cài (RED): package nepnha_tools (Code/tools/pubspec.yaml: name nepnha_tools; phụ thuộc
// nepnha_core (path ../packages/nepnha_core), sqlite3, yaml, args; dev: test).
//   File tools/lib/content_builder.dart (import 'package:nepnha_tools/content_builder.dart'):
//     final class BuildReport { final PublishReport publish; }  // PublishReport của nepnha_core
//     Result<BuildReport> buildContentDb({
//       required String contentDir,   // thư mục chứa sources.yaml, sources/, cards/, [rituals/]
//       required String outPath,      // ghi đè nếu đã có; tạo thư mục cha nếu thiếu
//       StringSink? log,              // nơi in danh sách thẻ bị loại (mỗi thẻ: id + lý do)
//       DateTime? builtAt,            // mặc định DateTime.now().toUtc()
//       String? contentVersion,       // mặc định suy từ built_at
//     });
//   Lỗi (thiếu thư mục, YAML hỏng) trả Err(NepNhaFailure), không ném exception (ADR-006).
//   File tools/build_content_db.dart: main() gọi buildContentDb, đường ra mặc định
//   app/assets/content.db (tính từ thư mục Code), in danh sách thẻ bị loại ra stdout.
//   Cột cố định bởi test: card.id; card_fts(q_accented, q_plain, card_id);
//   content_meta(content_version, built_at). Mỗi sample_question một dòng card_fts, cộng một dòng tiêu đề thẻ.
import 'dart:io';

import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_tools/content_builder.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import 'support.dart' show kSchemaDir, writeTree;

final _fixtures = p.join(Directory.current.path, 'test', 'fixtures');
const _published = {'ok-a', 'ok-mixed-cb', 'ranh-gioi-thu'};
const _rejected = {'only-c', 'self-review', 'no-reviewer'};

late Directory _tmp;

void main() {
  setUp(() => _tmp = Directory.systemTemp.createTempSync('nepnha_6_1_'));
  tearDown(() => _tmp.deleteSync(recursive: true));

  BuildReport build(String outPath, {StringSink? log}) {
    final r = buildContentDb(
      contentDir: _fixtures,
      outPath: outPath,
      log: log,
      schemaDir: '../content/schema',
    );
    expect(
      r,
      isA<Ok<BuildReport>>(),
      reason: 'dựng từ fixture phải thành công',
    );
    return (r as Ok<BuildReport>).value;
  }

  Set<String> column(Database db, String sql) =>
      db.select(sql).map((r) => r.values.first as String).toSet();

  group('AC#2 cấu trúc content.db', () {
    test('AC#2 có đủ bảng của Hình 4.3, card_fts (FTS5) và content_meta', () {
      final out = p.join(_tmp.path, 'content.db');
      build(out);
      final db = sqlite3.open(out, mode: OpenMode.readOnly);
      addTearDown(db.close);
      final tables = column(
        db,
        "SELECT name FROM sqlite_master WHERE type='table'",
      );
      expect(
        tables,
        containsAll([
          'card', 'sample_question', 'citation', 'source', 'revision',
          'ritual_template', 'card_fts', 'content_meta', //
        ]),
      );
      final ddl =
          db
                  .select("SELECT sql FROM sqlite_master WHERE name='card_fts'")
                  .single['sql']
              as String;
      expect(ddl.toLowerCase(), contains('fts5'));
    });

    test(
      'AC#2 card_fts có cột có dấu q_accented, bỏ dấu q_plain và card_id',
      () {
        final out = p.join(_tmp.path, 'content.db');
        build(out);
        final db = sqlite3.open(out, mode: OpenMode.readOnly);
        addTearDown(db.close);
        final cols = column(
          db,
          "SELECT name FROM pragma_table_info('card_fts')",
        );
        expect(cols, containsAll(['q_accented', 'q_plain', 'card_id']));
      },
    );

    test('AC#2 content_meta có đúng một dòng content_version, built_at', () {
      final out = p.join(_tmp.path, 'content.db');
      final r = buildContentDb(
        contentDir: _fixtures,
        outPath: out,
        builtAt: DateTime.utc(2026, 5, 1, 8, 30),
        contentVersion: '2026.05.01-test',
        schemaDir: '../content/schema',
      );
      expect(r, isA<Ok<BuildReport>>());
      final db = sqlite3.open(out, mode: OpenMode.readOnly);
      addTearDown(db.close);
      final rows = db.select(
        'SELECT content_version, built_at FROM content_meta',
      );
      expect(rows, hasLength(1));
      expect(rows.single['content_version'], '2026.05.01-test');
      expect(rows.single['built_at'].toString(), contains('2026-05-01'));
    });

    test('AC#2 content_version mặc định không rỗng', () {
      final out = p.join(_tmp.path, 'content.db');
      build(out);
      final db = sqlite3.open(out, mode: OpenMode.readOnly);
      addTearDown(db.close);
      final v = db
          .select('SELECT content_version FROM content_meta')
          .single
          .values
          .first;
      expect(v.toString(), isNotEmpty);
    });

    test('AC#2 các bảng con chứa dữ liệu của thẻ đã phát hành', () {
      final out = p.join(_tmp.path, 'content.db');
      build(out);
      final db = sqlite3.open(out, mode: OpenMode.readOnly);
      addTearDown(db.close);
      int count(String t) =>
          db.select('SELECT count(*) AS n FROM $t').single['n'] as int;
      // ok-a: 1 nguồn, 3 câu, 1 lịch sử; ok-mixed-cb: 2, 3, 1; ranh-gioi-thu: 1, 3, 1.
      expect(count('card'), 3);
      expect(count('citation'), 4);
      expect(count('sample_question'), 9);
      expect(count('revision'), 3);
      expect(count('source'), greaterThan(0));
    });

    test(
      'AC#2 dựng lại vào cùng đường ra ghi đè, kết quả như nhau (CI dựng lại)',
      () {
        final out = p.join(_tmp.path, 'content.db');
        build(out);
        build(out);
        final db = sqlite3.open(out, mode: OpenMode.readOnly);
        addTearDown(db.close);
        expect(column(db, 'SELECT id FROM card'), _published);
        expect(
          db.select('SELECT count(*) FROM content_meta').single.values.first,
          1,
        );
      },
    );

    test('AC#2 đường ra có dấu tiếng Việt và thư mục cha chưa tồn tại', () {
      final out = p.join(_tmp.path, 'thư mục', 'đầu ra', 'content.db');
      build(out);
      expect(File(out).existsSync(), isTrue);
    });

    test(
      'AC#2 thiếu thư mục nội dung: trả Err, không ném exception, không tạo DB',
      () {
        final out = p.join(_tmp.path, 'content.db');
        final r = buildContentDb(
          contentDir: p.join(_tmp.path, 'khong-ton-tai'),
          outPath: out,
        );
        expect(r, isA<Err<BuildReport>>());
        expect(File(out).existsSync(), isFalse);
      },
    );
  });

  group('AC#3 cổng phát hành lúc dựng', () {
    test('AC#3 TC13 chỉ thẻ đạt cổng có trong bảng card; thẻ bậc C, tự duyệt, chưa duyệt không có', () {
      final out = p.join(_tmp.path, 'content.db');
      build(out);
      final db = sqlite3.open(out, mode: OpenMode.readOnly);
      addTearDown(db.close);
      final ids = column(db, 'SELECT id FROM card');
      expect(ids, _published);
      expect(ids.intersection(_rejected), isEmpty);
    });

    test('AC#3 thẻ bị loại cũng không có trong card_fts', () {
      final out = p.join(_tmp.path, 'content.db');
      build(out);
      final db = sqlite3.open(out, mode: OpenMode.readOnly);
      addTearDown(db.close);
      expect(column(db, 'SELECT DISTINCT card_id FROM card_fts'), _published);
    });

    test('AC#3 ca biên: thẻ có nguồn C và B vẫn được ghi vào DB', () {
      final out = p.join(_tmp.path, 'content.db');
      build(out);
      final db = sqlite3.open(out, mode: OpenMode.readOnly);
      addTearDown(db.close);
      expect(column(db, 'SELECT id FROM card'), contains('ok-mixed-cb'));
    });

    test(
      'AC#3 báo cáo dựng liệt kê thẻ phát hành và thẻ bị loại kèm lý do',
      () {
        final report = build(p.join(_tmp.path, 'content.db'));
        expect(report.publish.published.map((c) => c.id).toSet(), _published);
        final rejected = {
          for (final r in report.publish.rejected) r.card.id: r.reasons,
        };
        expect(rejected.keys.toSet(), _rejected);
        expect(rejected['only-c'], [PublishRejection.noQualifiedSource]);
        expect(rejected['self-review'], [PublishRejection.selfReviewed]);
        expect(rejected['no-reviewer'], [PublishRejection.noReviewer]);
      },
    );

    test('AC#3 bản dựng in danh sách thẻ bị loại (id từng thẻ), không in thẻ đã phát hành', () {
      final log = StringBuffer();
      build(p.join(_tmp.path, 'content.db'), log: log);
      final text = log.toString();
      for (final id in _rejected) {
        expect(text, contains(id), reason: 'log phải nêu thẻ bị loại $id');
      }
      for (final id in _published) {
        expect(
          text,
          isNot(contains(id)),
          reason: 'thẻ $id đã phát hành, không thuộc danh sách loại',
        );
      }
    });
  });

  group('AC#4 thẻ ranh giới đi qua pipeline', () {
    test(
      'AC#4 thẻ trong cards/ranh-gioi/ đạt cổng thì có trong card và card_fts',
      () {
        final out = p.join(_tmp.path, 'content.db');
        build(out);
        final db = sqlite3.open(out, mode: OpenMode.readOnly);
        addTearDown(db.close);
        expect(column(db, 'SELECT id FROM card'), contains('ranh-gioi-thu'));
        expect(
          column(db, 'SELECT DISTINCT card_id FROM card_fts'),
          contains('ranh-gioi-thu'),
        );
      },
    );
  });

  group('AC#5 FTS có dấu và bỏ dấu dùng TextNormalizer', () {
    test(
      'AC#5 tìm "ban tho" trên q_plain ra thẻ có câu "Bàn thờ đặt ở đâu?"',
      () {
        final out = p.join(_tmp.path, 'content.db');
        build(out);
        final db = sqlite3.open(out, mode: OpenMode.readOnly);
        addTearDown(db.close);
        final hit = column(
          db,
          "SELECT card_id FROM card_fts WHERE q_plain MATCH 'ban tho'",
        );
        expect(hit, contains('ok-a'));
      },
    );

    test('AC#5 q_accented giữ nguyên bản có dấu của câu hỏi mẫu', () {
      final out = p.join(_tmp.path, 'content.db');
      build(out);
      final db = sqlite3.open(out, mode: OpenMode.readOnly);
      addTearDown(db.close);
      final qs = column(
        db,
        "SELECT q_accented FROM card_fts WHERE card_id='ok-a'",
      );
      expect(qs, contains('Bàn thờ đặt ở đâu?'));
    });

    test(
      'AC#5 mọi dòng card_fts: q_plain == TextNormalizer.plain(q_accented)',
      () {
        final out = p.join(_tmp.path, 'content.db');
        build(out);
        final db = sqlite3.open(out, mode: OpenMode.readOnly);
        addTearDown(db.close);
        final rows = db.select('SELECT q_accented, q_plain FROM card_fts');
        expect(rows, isNotEmpty);
        for (final r in rows) {
          expect(r['q_plain'], TextNormalizer.plain(r['q_accented'] as String));
        }
      },
    );
  });

  // PKG-K QA độc lập: mẫu văn khấn dùng PublishGate.samePerson (khác dấu, hoa thường, NFD).
  // Dữ liệu giả, tên là nhân vật hư cấu của sample_family, không phải nội dung phong tục.
  group('PKG-K AC#3 mẫu văn khấn tự duyệt so sau chuẩn hóa', () {
    String ritual(String id, String reviewedBy) =>
        '''
id: $id
title: Mẫu thử $id
occasion: thu-nghiem
body: "Nội dung thử, gọi {{danh_xung}}."
author: Đỗ Thị Lan
reviewed_by: "$reviewedBy"
sources:
  - tier: B
    title: Sách thử bậc B
    publisher: NXB thử
    year: 2019
    locator: tr. 7
''';

    BuildReport run(Map<String, String> rituals) {
      final dir = writeTree(_tmp, {
        for (final e in rituals.entries)
          'content/rituals/${e.key}.yaml': ritual(e.key, e.value),
      });
      final r = buildContentDb(
        contentDir: p.join(dir, 'content'),
        outPath: p.join(dir, 'out', 'content.db'),
        schemaDir: kSchemaDir,
      );
      expect(r, isA<Ok<BuildReport>>());
      return (r as Ok<BuildReport>).value;
    }

    test('AC#3 người duyệt chỉ khác dấu, hoa thường, NFD với người soạn: không nạp', () {
      final report = run({
        'khong-dau': 'Do Thi Lan',
        'hoa': '  ĐỖ  THỊ LAN ',
        'nfd': 'Đo\u{302}\u{303} Thi\u{323} Lan',
      });
      expect(report.ritualsLoaded, 0);
      expect(report.ritualsSkipped, 3);
    });

    test('AC#3 đối chứng: người duyệt khác người soạn thì nạp', () {
      final report = run({'khac': 'Võ Văn Tùng'});
      expect(report.ritualsLoaded, 1);
      expect(report.ritualsSkipped, 0);
    });
  });
}
