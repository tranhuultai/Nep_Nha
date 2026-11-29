import 'package:equatable/equatable.dart';

import '../result/failures.dart';
import '../result/result.dart';

/// Sáu mục thông tin của một người có thể còn thiếu (Bảng C.1, Phụ lục C).
enum MissingItem {
  deathLunarDate('death_lunar_date'),
  lifeStory('life_story'),
  advice('advice'),
  worshipCustom('worship_custom'),
  burialPlace('burial_place'),
  homeland('homeland');

  const MissingItem(this.key);
  final String key;
}

enum PromptTheme {
  ritual('ritual'),
  lifeAndAdvice('life_advice'),
  genealogy('genealogy');

  const PromptTheme(this.key);
  final String key;
}

/// Một câu hỏi gợi ý ghi âm; `text` có thể chứa ô {{doi_tuong}} và {{nguoi_ke}}.
final class PromptQuestion extends Equatable {
  const PromptQuestion({
    required this.id,
    required this.theme,
    required this.missingItem,
    required this.text,
  });

  final String id;
  final PromptTheme theme;
  final MissingItem missingItem;
  final String text;

  static const _keys = {'id', 'theme', 'text', 'missing_item'};

  /// Đọc một mục YAML đã parse; thiếu khóa, khóa lạ hoặc sai kiểu thì trả Err.
  static Result<PromptQuestion> fromMap(Map<String, Object?> m) {
    final extra = m.keys.where((k) => !_keys.contains(k));
    if (extra.isNotEmpty) return Err(Unknown('khóa lạ: ${extra.join(', ')}'));
    final id = m['id'];
    final text = m['text'];
    if (id is! String || id.isEmpty) {
      return const Err(Unknown('id không hợp lệ'));
    }
    if (text is! String || text.trim().isEmpty) {
      return Err(Unknown('text không hợp lệ ($id)'));
    }
    final theme = PromptTheme.values
        .where((t) => t.key == m['theme'])
        .firstOrNull;
    if (theme == null) return Err(Unknown('theme không hợp lệ ($id)'));
    final item = MissingItem.values
        .where((i) => i.key == m['missing_item'])
        .firstOrNull;
    if (item == null) return Err(Unknown('missing_item không hợp lệ ($id)'));
    return Ok(
      PromptQuestion(id: id, theme: theme, missingItem: item, text: text),
    );
  }

  @override
  List<Object?> get props => [id, theme, missingItem, text];
}
