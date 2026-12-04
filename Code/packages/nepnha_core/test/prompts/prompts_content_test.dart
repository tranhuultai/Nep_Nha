import 'dart:io';

import 'package:nepnha_core/nepnha_core.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

// AC#1: kiểm cấu trúc file nội dung (đếm câu, chủ đề, missing_item); KHÔNG kiểm nội dung chữ.
// Nguồn câu hỏi: ThuyetMinhChiTiet_2 Phụ lục C, Bảng C.1 (16 câu, 3 chủ đề); việc chép nguyên văn
// do người soạn/TV1 duyệt, máy không đối chiếu được.
// Chạy từ Code/packages/nepnha_core nên file ở ../../content/prompts.yaml.
void main() {
  final file = File('../../content/prompts.yaml');

  List<YamlMap> load() {
    final doc = loadYaml(file.readAsStringSync()) as YamlMap;
    return [for (final e in doc['questions'] as YamlList) e as YamlMap];
  }

  test(
    'AC#1 content/prompts.yaml tồn tại và có khóa questions là danh sách',
    () {
      expect(file.existsSync(), isTrue, reason: 'thiếu content/prompts.yaml');
      final doc = loadYaml(file.readAsStringSync());
      expect(doc, isA<YamlMap>());
      expect((doc as YamlMap)['questions'], isA<YamlList>());
    },
  );

  test('AC#1 không còn TODO(người soạn) chưa xử lý', () {
    expect(file.readAsStringSync(), isNot(contains('TODO(')));
  });

  test('AC#1 có >= 15 câu hỏi', () {
    expect(load().length, greaterThanOrEqualTo(15));
  });

  test('AC#1 đúng 3 chủ đề (ritual, life_advice, genealogy)', () {
    final themes = load().map((e) => e['theme']).toSet();
    expect(themes, {'ritual', 'life_advice', 'genealogy'});
  });

  test('AC#1 mỗi câu gắn missing_item thuộc 6 mục', () {
    const six = {
      'death_lunar_date',
      'life_story',
      'advice',
      'worship_custom',
      'burial_place',
      'homeland',
    };
    for (final e in load()) {
      expect(six, contains(e['missing_item']), reason: 'câu ${e['id']}');
    }
  });

  test('AC#1 id duy nhất, text không rỗng, mọi câu đọc được bằng PromptQuestion.fromMap', () {
    final ids = <Object?>{};
    for (final e in load()) {
      expect(ids.add(e['id']), isTrue, reason: 'trùng id ${e['id']}');
      expect('${e['text']}'.trim(), isNotEmpty);
      final r = PromptQuestion.fromMap(Map<String, Object?>.from(e));
      expect(r, isA<Ok<PromptQuestion>>(), reason: 'câu ${e['id']}');
    }
  });

  test(
    'AC#1 QA: ô thay thế chỉ là doi_tuong/nguoi_ke, không còn ngoặc vuông',
    () {
      final slot = RegExp(r'\{\{([^}]*)\}\}');
      for (final e in load()) {
        for (final m in slot.allMatches('${e['text']}')) {
          expect(
            {'doi_tuong', 'nguoi_ke'},
            contains(m[1]),
            reason: '${e['id']}',
          );
        }
        expect('${e['text']}', isNot(contains('[')), reason: '${e['id']}');
      }
    },
  );

  test('AC#1 đủ 6 mục: mỗi mục có ít nhất một câu để lấp', () {
    final items = load().map((e) => e['missing_item']).toSet();
    expect(items, hasLength(6));
  });
}
