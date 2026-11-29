/// Fixture riêng của story 5.1, không phụ thuộc content/prompts.yaml.
/// Câu hỏi ở đây là câu thử nghiệm của test (không phải nội dung phong tục).
/// Người và quan hệ lấy từ lib/testing/sample_family.dart (nhân vật hư cấu):
/// bà Hòa (sinh 1940, còn sống) kể về ông Khang (đã mất, lunarDate xác nhận);
/// An (isSelf) là người dùng app, người hỏi.
library;

import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/fakes.dart';
import 'package:nepnha_core/testing/sample_family.dart';

/// Hôm nay cố định: 29/11/2026 (năm 2026).
final fixedClock = FixedClock(DateTime.utc(2026, 11, 29, 3));

PromptQuestion q(
  String id,
  MissingItem item, {
  PromptTheme theme = PromptTheme.ritual,
  String? text,
}) => PromptQuestion(
  id: id,
  theme: theme,
  missingItem: item,
  text: text ?? 'Câu thử $id',
);

/// Bộ câu thử: thứ tự gốc cố ý đặt "lời dặn" ở cuối để thấy việc đưa lên đầu.
final testBank = <PromptQuestion>[
  q('q-death', MissingItem.deathLunarDate),
  q('q-story', MissingItem.lifeStory, theme: PromptTheme.lifeAndAdvice),
  q('q-worship', MissingItem.worshipCustom),
  q('q-burial', MissingItem.burialPlace, theme: PromptTheme.genealogy),
  q('q-home', MissingItem.homeland, theme: PromptTheme.genealogy),
  q('q-advice-1', MissingItem.advice, theme: PromptTheme.lifeAndAdvice),
  q('q-advice-2', MissingItem.advice, theme: PromptTheme.lifeAndAdvice),
];

Recording recordingFor(String promptId, String subjectId, String tellerId) =>
    Recording(
      id: 'rec-$promptId',
      tellerId: tellerId,
      subjectId: subjectId,
      promptId: promptId,
      filePath: 'media/ghi-am/$promptId.m4a',
      consentRecorded: true,
      durationSeconds: 60,
      createdAt: DateTime.utc(2026, 11, 28),
    );

Person _khangFull(Person p) => p.copyWith(
  biography: 'Tiểu sử mẫu',
  hometown: 'Nam Định',
  burialPlace: 'Nghĩa trang mẫu',
);

/// Ông Khang đủ mọi mục TRỪ lời dặn: ngày mất âm đã xác nhận (có sẵn trong sample),
/// chuyện đời (biography), quê gốc, nơi an táng, nếp cúng giỗ (qua bản ghi gắn q-worship).
FamilySnapshot snapshotMissingOnlyAdvice() {
  final s = sampleFamily();
  return s.copyWith(
    persons: [for (final p in s.persons) p.id == khangId ? _khangFull(p) : p],
    recordings: [...s.recordings, recordingFor('q-worship', khangId, hoaId)],
  );
}

/// Ông Khang đủ cả 6 mục (thêm bản ghi gắn một câu lời dặn).
FamilySnapshot snapshotAllSix() {
  final s = snapshotMissingOnlyAdvice();
  return s.copyWith(
    recordings: [...s.recordings, recordingFor('q-advice-2', khangId, hoaId)],
  );
}

FamilySnapshot withPerson(
  FamilySnapshot s,
  String id,
  Person Function(Person) f,
) => s.copyWith(persons: [for (final p in s.persons) p.id == id ? f(p) : p]);

PromptService serviceFor(
  FamilySnapshot snapshot, {
  List<PromptQuestion>? bank,
  PromptAddressResolver? resolver,
}) => PromptService(
  family: FakeFamilyReader(snapshot),
  questions: bank ?? testBank,
  clock: fixedClock,
  addressResolver: resolver,
);

/// Resolver giả: tra theo cặp (fromId, toId), ghi lại các lần gọi.
final class FakeResolver implements PromptAddressResolver {
  FakeResolver(this.terms);
  final Map<(String, String), String> terms;
  final calls = <(String, String)>[];

  @override
  String? termFor({required String fromId, required String toId}) {
    calls.add((fromId, toId));
    return terms[(fromId, toId)];
  }
}
