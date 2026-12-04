import 'package:equatable/equatable.dart';

import '../models/family.dart';
import '../models/family_snapshot.dart';
import '../ports/clock.dart';
import '../ports/family_reader.dart';
import '../result/failures.dart';
import '../result/result.dart';
import 'prompt_question.dart';

/// Cách người `fromId` gọi người `toId` (ví dụ "ông nội"); null nếu không biết.
/// Bản cài theo KinshipService: `KinshipPromptResolver` (lib/src/kinship/).
abstract interface class PromptAddressResolver {
  String? termFor({required String fromId, required String toId});
}

final class PromptSuggestion extends Equatable {
  const PromptSuggestion({
    required this.id,
    required this.theme,
    required this.missingItem,
    required this.text,
    required this.fillsMissing,
  });

  final String id;
  final PromptTheme theme;
  final MissingItem missingItem;

  /// Đã thay ô xưng hô.
  final String text;
  final bool fillsMissing;

  @override
  List<Object?> get props => [id, theme, missingItem, text, fillsMissing];
}

/// Gợi ý câu hỏi ghi âm: câu lấp mục còn thiếu của người được kể đứng trước.
class PromptService {
  PromptService({
    required FamilyReader family,
    required List<PromptQuestion> questions,
    required Clock clock,
    PromptAddressResolver? addressResolver,
  }) : _family = family,
       _questions = List.unmodifiable(questions),
       _clock = clock,
       _resolver = addressResolver;

  final FamilyReader _family;
  final List<PromptQuestion> _questions;
  final Clock _clock;
  final PromptAddressResolver? _resolver;

  /// Người kể dưới 7 tuổi không có câu nào (Dev Notes §2.1.2).
  static const _minTellerAge = 7;

  static final _slot = RegExp(r'\{\{(doi_tuong|nguoi_ke)\}\}');

  Result<List<PromptSuggestion>> promptsFor(String tellerId, String subjectId) {
    try {
      final s = _family.snapshot();
      final teller = s.personById(tellerId);
      final subject = s.personById(subjectId);
      if (teller == null || subject == null) {
        return Err(Unknown('không có người $tellerId hoặc $subjectId'));
      }
      final born = teller.birthYear;
      if (born != null && _clock.nowUtc().year - born < _minTellerAge) {
        return const Ok([]);
      }
      final missing = _missingItems(s, subject);
      final asker = s.persons.where((p) => p.isSelf).firstOrNull;
      final all = [
        for (final q in _questions)
          PromptSuggestion(
            id: q.id,
            theme: q.theme,
            missingItem: q.missingItem,
            text: _fill(q.text, asker, subject, teller),
            fillsMissing: missing.contains(q.missingItem),
          ),
      ];
      return Ok([
        ...all.where((x) => x.fillsMissing),
        ...all.where((x) => !x.fillsMissing),
      ]);
    } on Object catch (e) {
      return Err(Unknown(e));
    }
  }

  Set<MissingItem> _missingItems(FamilySnapshot s, Person p) {
    bool blank(String? v) => v == null || v.trim().isEmpty;
    // Bản ghi của chính người được kể lấp mục mà câu gắn promptId nhắm tới.
    final recorded = <MissingItem>{};
    for (final r in s.recordings) {
      if (r.subjectId != p.id || r.promptId == null) continue;
      for (final q in _questions) {
        if (q.id == r.promptId) recorded.add(q.missingItem);
      }
    }
    final dead = !p.isLiving;
    final hasDeathDate = s.deathDates.any(
      (d) =>
          d.personId == p.id &&
          d.status == DateStatus.confirmed &&
          d.lunarDate != null,
    );
    return {
      if (dead && !hasDeathDate) MissingItem.deathLunarDate,
      if (blank(p.biography) && !recorded.contains(MissingItem.lifeStory))
        MissingItem.lifeStory,
      if (blank(p.hometown)) MissingItem.homeland,
      if (dead && blank(p.burialPlace)) MissingItem.burialPlace,
      if (!recorded.contains(MissingItem.advice)) MissingItem.advice,
      if (dead && !recorded.contains(MissingItem.worshipCustom))
        MissingItem.worshipCustom,
    };
  }

  String _fill(String text, Person? asker, Person subject, Person teller) {
    return text.replaceAllMapped(_slot, (m) {
      final target = m[1] == 'doi_tuong' ? subject : teller;
      final t = asker == null
          ? null
          : _resolver?.termFor(fromId: asker.id, toId: target.id);
      if (t == null || t.isEmpty) return target.fullName;
      return m.start == 0 ? t[0].toUpperCase() + t.substring(1) : t;
    });
  }
}
