// Story 3.4 · ca biên do QA thêm khi kiểm độc lập (Task 3): ranh giới lỗi ADR-006
// (không ném exception qua ranh giới lớp), hợp đồng đọc lịch cho 3.2/8.4, lỗi stream trên màn.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/failure_messages.dart';
import 'package:nepnha/features/family_rules/controller/family_rules_controller.dart';
import 'package:nepnha/features/family_rules/ui/family_rules_screen.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/fakes.dart';

import 'family_rules_harness.dart';

/// Đọc lịch; trả lỗi bắt được (null nếu tính xong).
Future<Object?> _scheduleError(ProviderContainer c) async {
  c.listen(familyScheduleProvider, (_, _) {});
  await flush();
  try {
    await c.read(familyScheduleProvider.future);
    return null;
  } catch (e) {
    return e;
  }
}

void main() {
  group('ADR-006 đồng hồ ngoài 1900–2100 không ném lỗi lập trình', () {
    for (final (name, utc) in [
      ('năm 2103', DateTime.utc(2103, 6, 1, 3)),
      ('năm 1899', DateTime.utc(1899, 6, 1, 3)),
    ]) {
      test('familySchedule với đồng hồ $name → không RangeError', () async {
        final c = makeFamilyContainer(clock: FixedClock(utc));

        final error = await _scheduleError(c);

        expect(
          error,
          isNot(isA<Error>()),
          reason:
              'toLunar ném RangeError ngoài 1900–2100; provider không được để '
              'lỗi lập trình lọt qua (gioSchedule đã tự chặn trường hợp này)',
        );
      });
    }
  });

  test('Hợp đồng 3.2: await ref.read(familyScheduleProvider.future) không cần listen', () async {
    final c = makeFamilyContainer(clock: clockDaysBeforeTet(2027, 30));

    final s = await c
        .read(familyScheduleProvider.future)
        .timeout(const Duration(seconds: 5));

    expect(s.gio, isNotEmpty);
    expect(s.reminders, isNotEmpty);
  });

  testWidgets('Stream dữ liệu lỗi → câu tiếng Việt, không lộ chuỗi kỹ thuật', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          familyRulesSnapshotProvider.overrideWith(
            (ref) => Stream<FamilySnapshot>.error(
              StateError('db-locked SqliteException'),
            ),
          ),
        ],
        child: const MaterialApp(home: FamilyRulesScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(failureMessage(const Unknown(null))), findsOneWidget);
    expect(find.textContaining('StateError'), findsNothing);
    expect(find.textContaining('db-locked'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
