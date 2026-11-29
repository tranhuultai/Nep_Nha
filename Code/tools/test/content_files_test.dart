// Story 6.1 AC#1 (schema JSON tồn tại và đúng ràng buộc cốt lõi) và AC#4 (thẻ ranh giới thật).
// Chạy từ Code/tools. Đọc nội dung thật ở Code/content/ (do người soạn): test chỉ kiểm cấu trúc,
// không kiểm lời văn. Việc CI chạy kiểm schema trên mọi YAML (AC#1) và CI dựng lại content.db
// (AC#5) là ngoại lệ X5 do người làm: test này KHÔNG kiểm được.
//
// Quy ước tên tệp (Dev Notes ADR-017: schema JSON ở content/schema/):
//   content/schema/card.schema.json, source.schema.json, ritual.schema.json
// Trường thẻ theo ADR-017: author, reviewed_by, sources[]{tier,title,publisher,year,locator},
// regional_notes, revisions[], sample_questions (>= 3). tier thuộc {A,B,C,D}.
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

final _code = Directory.current.parent.path; // Code/ (test chạy từ Code/tools)
final _schemaDir = p.join(_code, 'content', 'schema');

Map<String, dynamic> _schema(String name) {
  final f = File(p.join(_schemaDir, name));
  expect(f.existsSync(), isTrue, reason: 'thiếu ${f.path}');
  final j = jsonDecode(f.readAsStringSync());
  expect(j, isA<Map<String, dynamic>>());
  return j as Map<String, dynamic>;
}

/// Tìm giá trị của khóa [key] ở bất kỳ độ sâu nào; trả mọi giá trị tìm thấy.
Iterable<Object?> _findAll(Object? node, String key) sync* {
  if (node is Map) {
    for (final e in node.entries) {
      if (e.key == key) yield e.value;
      yield* _findAll(e.value, key);
    }
  } else if (node is List) {
    for (final x in node) {
      yield* _findAll(x, key);
    }
  }
}

void main() {
  group('AC#1 JSON schema ở content/schema/', () {
    for (final name in const [
      'card.schema.json',
      'source.schema.json',
      'ritual.schema.json',
    ]) {
      test(
        'AC#1 $name tồn tại, là JSON hợp lệ, khai báo \$schema và type object',
        () {
          final s = _schema(name);
          expect(s[r'$schema'], isA<String>());
          expect(s['type'], 'object');
          expect(s['required'], isA<List>());
        },
      );
    }

    test('AC#1 schema thẻ bắt buộc các trường ADR-017 (trừ reviewed_by để cổng báo lý do)', () {
      final s = _schema('card.schema.json');
      expect(
        (s['required'] as List).cast<String>(),
        containsAll([
          'id',
          'author',
          'sources',
          'revisions',
          'sample_questions',
        ]),
      );
      final props = (s['properties'] as Map).keys.cast<String>();
      expect(props, containsAll(['reviewed_by', 'regional_notes']));
    });

    test('AC#1 schema thẻ: sample_questions có minItems 3', () {
      final s = _schema('card.schema.json');
      final q = (s['properties'] as Map)['sample_questions'] as Map;
      expect(q['minItems'], 3);
    });

    test('AC#1 schema: tier chỉ nhận A, B, C, D', () {
      final s = _schema('card.schema.json');
      final tiers = _findAll(s, 'tier').whereType<Map>().toList();
      expect(tiers, isNotEmpty, reason: 'schema thẻ phải mô tả sources[].tier');
      expect(tiers.first['enum'], ['A', 'B', 'C', 'D']);
    });

    test('AC#1 schema nguồn tồn tại với tier cùng tập A-D', () {
      final s = _schema('source.schema.json');
      final tiers = _findAll(s, 'tier').whereType<Map>().toList();
      expect(tiers, isNotEmpty);
      expect(tiers.first['enum'], ['A', 'B', 'C', 'D']);
    });

    test(
      'AC#1 thẻ fixture đạt (ok-a) có đủ các trường required của schema thẻ',
      () {
        final required = (_schema('card.schema.json')['required'] as List)
            .cast<String>();
        final y = loadYaml(
          File(
            p.join(
              Directory.current.path,
              'test',
              'fixtures',
              'cards',
              'thu-nghiem',
              'ok-a.yaml',
            ),
          ).readAsStringSync(),
        ) as YamlMap;
        expect(y.keys, containsAll(required));
      },
    );
  });

  group('AC#1/AC#2 nội dung thật', () {
    test('AC#2 content/sources.yaml tồn tại và là YAML đọc được', () {
      final f = File(p.join(_code, 'content', 'sources.yaml'));
      expect(f.existsSync(), isTrue, reason: 'thiếu ${f.path}');
      expect(() => loadYaml(f.readAsStringSync()), returnsNormally);
    });
  });

  group('AC#4 thẻ ranh giới nội dung thật', () {
    final dir = Directory(p.join(_code, 'content', 'cards', 'ranh-gioi'));

    test('AC#4 có ít nhất một thẻ YAML trong content/cards/ranh-gioi/', () {
      expect(dir.existsSync(), isTrue, reason: 'thiếu ${dir.path}');
      final files = dir.listSync().whereType<File>().where(
        (f) => f.path.endsWith('.yaml'),
      );
      expect(files, isNotEmpty);
    });

    test('AC#4 mỗi thẻ ranh giới là YAML đọc được, có id, title, author, sample_questions >= 3', () {
      expect(dir.existsSync(), isTrue, reason: 'thiếu ${dir.path}');
      final files = dir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.yaml'))
          .toList();
      expect(files, isNotEmpty);
      for (final f in files) {
        final y = loadYaml(f.readAsStringSync());
        expect(y, isA<YamlMap>(), reason: f.path);
        final m = y as YamlMap;
        expect(m['id'], isA<String>(), reason: f.path);
        expect(m['title'], isA<String>(), reason: f.path);
        expect(m['author'], isA<String>(), reason: f.path);
        expect(
          (m['sample_questions'] as List).length,
          greaterThanOrEqualTo(3),
          reason: f.path,
        );
      }
    });
  });
}
