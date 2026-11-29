import 'package:nepnha_core/nepnha_core.dart';
import 'package:test/test.dart';

void main() {
  group('AC#1 PromptQuestion.fromMap (đọc một mục YAML đã parse)', () {
    final good = <String, Object?>{
      'id': 'q-1',
      'theme': 'ritual',
      'text': 'Câu thử',
      'missing_item': 'death_lunar_date',
    };

    test('AC#1 map hợp lệ cho Ok với đúng trường', () {
      final r = PromptQuestion.fromMap(good);
      final v = (r as Ok<PromptQuestion>).value;
      expect(v.id, 'q-1');
      expect(v.theme, PromptTheme.ritual);
      expect(v.missingItem, MissingItem.deathLunarDate);
      expect(v.text, 'Câu thử');
    });

    test('AC#1 đủ 6 giá trị missing_item và 3 theme được nhận', () {
      const items = {
        'death_lunar_date': MissingItem.deathLunarDate,
        'life_story': MissingItem.lifeStory,
        'advice': MissingItem.advice,
        'worship_custom': MissingItem.worshipCustom,
        'burial_place': MissingItem.burialPlace,
        'homeland': MissingItem.homeland,
      };
      items.forEach((k, want) {
        final r = PromptQuestion.fromMap({...good, 'missing_item': k});
        expect((r as Ok<PromptQuestion>).value.missingItem, want);
      });
      const themes = {
        'ritual': PromptTheme.ritual,
        'life_advice': PromptTheme.lifeAndAdvice,
        'genealogy': PromptTheme.genealogy,
      };
      themes.forEach((k, want) {
        final r = PromptQuestion.fromMap({...good, 'theme': k});
        expect((r as Ok<PromptQuestion>).value.theme, want);
      });
    });

    test('AC#1 thiếu missing_item cho Err, không ném exception', () {
      final m = {...good}..remove('missing_item');
      expect(PromptQuestion.fromMap(m), isA<Err<PromptQuestion>>());
    });

    test('AC#1 missing_item lạ cho Err', () {
      expect(
        PromptQuestion.fromMap({...good, 'missing_item': 'khac'}),
        isA<Err<PromptQuestion>>(),
      );
    });

    test('AC#1 theme lạ cho Err', () {
      expect(
        PromptQuestion.fromMap({...good, 'theme': 'khac'}),
        isA<Err<PromptQuestion>>(),
      );
    });

    test('AC#1 thiếu id hoặc text cho Err', () {
      expect(
        PromptQuestion.fromMap({...good}..remove('id')),
        isA<Err<PromptQuestion>>(),
      );
      expect(
        PromptQuestion.fromMap({...good}..remove('text')),
        isA<Err<PromptQuestion>>(),
      );
    });

    test('AC#1 giá trị sai kiểu (id là số) cho Err, không ném exception', () {
      expect(
        PromptQuestion.fromMap({...good, 'id': 5}),
        isA<Err<PromptQuestion>>(),
      );
    });
  });
}
