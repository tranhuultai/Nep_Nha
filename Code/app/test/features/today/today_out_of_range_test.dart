// K18: đồng hồ máy ngoài 1900–2100 → Hôm nay báo ngoài phạm vi, không để RangeError lọt (ADR-006).
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/app/paths.dart';
import 'package:nepnha/app/strings_common_vi.dart';
import 'package:nepnha_core/testing/fakes.dart';

import 'today_harness.dart';

void main() {
  for (final (name, utc) in [
    ('năm 2103', DateTime.utc(2103, 6, 1, 3)),
    ('năm 1899', DateTime.utc(1899, 6, 1, 3)),
  ]) {
    testWidgets('đồng hồ $name → câu ngoài phạm vi, không lỗi lập trình', (
      tester,
    ) async {
      await pumpNepNha(
        tester,
        location: AppPaths.today,
        clock: FixedClock(utc),
      );

      expect(
        find.text(CommonStrings.failureOutOfSupportedRange),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
