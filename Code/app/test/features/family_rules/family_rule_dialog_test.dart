// Story 3.4 · AC2 TC17 trên hộp hỏi quy tắc nhà (askFamilyRule / chooseFamilyRule, plan 3.4 §Interfaces).
// Viết từ AC trước khi có mã (RED). Mặc định chọn sẵn ngày 29; Lưu trả nếp nhà mới; Để sau/Back trả null.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/theme.dart';
import 'package:nepnha/features/family_rules/ui/family_rule_dialog.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import 'family_rules_harness.dart';

/// Kết quả hộp hỏi: [done] = đã đóng, [value] = giá trị trả về.
final class _Outcome {
  bool done = false;
  FamilyRules? value;
}

FamilyRules _rulesWithout({Day30Rule? day30, LeapMonthRule? leap}) {
  final r = sampleFamily().familyRules;
  return FamilyRules(
    householdId: r.householdId,
    tienThuongEnabled: r.tienThuongEnabled,
    day30Rule: day30,
    leapMonthRule: leap,
    reminderHour: r.reminderHour,
    holidaysEnabled: r.holidaysEnabled,
  );
}

Future<_Outcome> _open(
  WidgetTester tester,
  Future<FamilyRules?> Function(BuildContext context) show,
) async {
  final out = _Outcome();
  await tester.pumpWidget(
    MaterialApp(
      theme: buildNepNhaTheme(),
      locale: const Locale('vi'),
      supportedLocales: const [Locale('vi')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            key: const Key('open'),
            onPressed: () async {
              out.value = await show(context);
              out.done = true;
            },
            child: const Text('Mở'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const Key('open')));
  await tester.pumpAndSettle();
  expect(find.byKey(const Key('family-rule-dialog')), findsOneWidget);
  return out;
}

Finder _option(String name) => find.byKey(Key('family-rule-option-$name'));

void _expectChecked(WidgetTester tester, String name, bool checked) {
  expect(
    tester.getSemantics(_option(name)),
    isSemantics(isChecked: checked),
    reason: 'family-rule-option-$name phải ${checked ? '' : 'không '}được chọn',
  );
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

void main() {
  final y = firstShortChapYear(2026);
  final day30Need = NeedsFamilyRule(
    FamilyRuleKind.day30,
    y,
    LunarDate(y, 12, 29),
  );
  final current = _rulesWithout(leap: LeapMonthRule.regularMonth);

  group('AC2 TC17 askFamilyRule (day30)', () {
    testWidgets('AC2 TC17 hộp hỏi chọn sẵn ngày 29', (tester) async {
      await _open(tester, (ctx) => askFamilyRule(ctx, day30Need, current));

      _expectChecked(tester, 'lastDayOfMonth', true);
      _expectChecked(tester, 'firstDayOfNextMonth', false);
      expect(
        find.descendant(
          of: _option('lastDayOfMonth'),
          matching: find.textContaining('Ngày 29 tháng 12'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _option('firstDayOfNextMonth'),
          matching: find.textContaining('Mùng 1 tháng sau'),
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('Năm âm $y, tháng 12 chỉ có 29 ngày'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'AC2 Lưu không đổi gì → trả day30Rule lastDayOfMonth, giữ các trường khác',
      (tester) async {
        final out = await _open(
          tester,
          (ctx) => askFamilyRule(ctx, day30Need, current),
        );

        await _tapKey(tester, 'family-rule-save');

        expect(out.done, isTrue);
        expect(
          out.value,
          current.copyWith(day30Rule: Day30Rule.lastDayOfMonth),
        );
        expect(find.byKey(const Key('family-rule-dialog')), findsNothing);
      },
    );

    testWidgets('AC2 chọn Mùng 1 tháng sau → firstDayOfNextMonth', (
      tester,
    ) async {
      final out = await _open(
        tester,
        (ctx) => askFamilyRule(ctx, day30Need, current),
      );

      await tester.tap(_option('firstDayOfNextMonth'));
      await tester.pumpAndSettle();
      _expectChecked(tester, 'firstDayOfNextMonth', true);
      await _tapKey(tester, 'family-rule-save');

      expect(
        out.value,
        current.copyWith(day30Rule: Day30Rule.firstDayOfNextMonth),
      );
    });

    testWidgets('Để sau → null, không đổi gì', (tester) async {
      final out = await _open(
        tester,
        (ctx) => askFamilyRule(ctx, day30Need, current),
      );

      await _tapKey(tester, 'family-rule-cancel');

      expect(out.done, isTrue);
      expect(out.value, isNull);
      expect(find.byKey(const Key('family-rule-dialog')), findsNothing);
    });

    testWidgets('Back → null', (tester) async {
      final out = await _open(
        tester,
        (ctx) => askFamilyRule(ctx, day30Need, current),
      );

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(out.done, isTrue);
      expect(out.value, isNull);
      expect(find.byKey(const Key('family-rule-dialog')), findsNothing);
    });

    testWidgets('Quy tắc đã có → chọn sẵn quy tắc đó', (tester) async {
      final chosen = _rulesWithout(day30: Day30Rule.firstDayOfNextMonth);
      await _open(tester, (ctx) => askFamilyRule(ctx, day30Need, chosen));

      _expectChecked(tester, 'firstDayOfNextMonth', true);
      _expectChecked(tester, 'lastDayOfMonth', false);
    });
  });

  group('leapMonth', () {
    final leapNeed = NeedsFamilyRule(
      FamilyRuleKind.leapMonth,
      2020,
      const LunarDate(2020, 4, 15),
    );
    final noLeap = _rulesWithout(day30: Day30Rule.lastDayOfMonth);

    testWidgets(
      'leapMonth: chọn sẵn regularMonth; chọn Tháng nhuận → leapMonthWhenPresent',
      (tester) async {
        final out = await _open(
          tester,
          (ctx) => askFamilyRule(ctx, leapNeed, noLeap),
        );

        _expectChecked(tester, 'regularMonth', true);
        _expectChecked(tester, 'leapMonthWhenPresent', false);
        expect(
          find.textContaining('Năm âm 2020 có tháng 4 nhuận'),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: _option('leapMonthWhenPresent'),
            matching: find.textContaining('Tháng nhuận'),
          ),
          findsOneWidget,
        );

        await tester.tap(_option('leapMonthWhenPresent'));
        await tester.pumpAndSettle();
        await _tapKey(tester, 'family-rule-save');

        expect(
          out.value,
          noLeap.copyWith(leapMonthRule: LeapMonthRule.leapMonthWhenPresent),
        );
      },
    );
  });

  group('chooseFamilyRule (từ màn Nếp nhà)', () {
    testWidgets(
      'day30 chưa chọn → chọn sẵn ngày cuối tháng, Lưu trả lastDayOfMonth',
      (tester) async {
        final out = await _open(
          tester,
          (ctx) => chooseFamilyRule(ctx, FamilyRuleKind.day30, current),
        );

        _expectChecked(tester, 'lastDayOfMonth', true);
        expect(
          find.descendant(
            of: _option('lastDayOfMonth'),
            matching: find.textContaining('Ngày cuối tháng'),
          ),
          findsOneWidget,
        );
        await _tapKey(tester, 'family-rule-save');

        expect(
          out.value,
          current.copyWith(day30Rule: Day30Rule.lastDayOfMonth),
        );
      },
    );

    testWidgets('leapMonth đã có → chọn sẵn; Để sau → null', (tester) async {
      final chosen = _rulesWithout(leap: LeapMonthRule.leapMonthWhenPresent);
      final out = await _open(
        tester,
        (ctx) => chooseFamilyRule(ctx, FamilyRuleKind.leapMonth, chosen),
      );

      _expectChecked(tester, 'leapMonthWhenPresent', true);
      await _tapKey(tester, 'family-rule-cancel');

      expect(out.done, isTrue);
      expect(out.value, isNull);
    });
  });
}
