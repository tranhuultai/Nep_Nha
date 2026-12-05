// Story 3.4 · màn Nếp nhà (widget test, kho FamilyRulesRepository in-memory). Viết từ AC trước khi có mã (RED).
// AC1 đủ mục; AC2 TC17 trên màn (quy tắc ngày 30 "Chưa chọn" → chọn, lưu, áp năm sau); AC3 đổi nếp nhà
// thì lịch và nhắc tính lại; AC4 không mục lịch cúng sau khi mất; 360 dp × chữ 2.0; lưu lỗi.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/app/failure_messages.dart';
import 'package:nepnha/data/repositories/store_family_rules_repository.dart';
import 'package:nepnha/domain/repositories/family_rules_repository.dart';
import 'package:nepnha/features/family_rules/controller/family_rules_controller.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import 'family_rules_harness.dart';

const _holidayIds = [
  'tet-nguyen-dan',
  'thanh-minh',
  'ong-cong-ong-tao',
  'tat-nien',
  'mung-1',
  'ram',
];

/// Kho nếp nhà thật trên kho in-memory, riêng saveRules luôn lỗi kỹ thuật.
final class _FailingSaveRulesRepository implements FamilyRulesRepository {
  _FailingSaveRulesRepository(this._inner);
  final FamilyRulesRepository _inner;

  @override
  Future<Result<void>> saveRules(FamilyRules r) async =>
      const Err(Unknown('hong-ky-thuat StateError saveRules'));

  @override
  Future<Result<Household>> household() => _inner.household();
  @override
  Stream<Household> watchHousehold() => _inner.watchHousehold();
  @override
  Future<Result<void>> saveHousehold(Household h) => _inner.saveHousehold(h);
  @override
  Future<Result<FamilyRules>> rules() => _inner.rules();
  @override
  Stream<FamilyRules> watchRules() => _inner.watchRules();
  @override
  Stream<List<CustomRule>> watchCustomRules() => _inner.watchCustomRules();
  @override
  Future<Result<void>> saveCustomRule(CustomRule c) => _inner.saveCustomRule(c);
  @override
  Future<Result<void>> deleteCustomRule(String id) =>
      _inner.deleteCustomRule(id);
}

Future<void> _tap(WidgetTester tester, String key) async {
  await reveal(tester, key);
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

Finder _inTile(String key, Finder matching) =>
    find.descendant(of: find.byKey(Key(key)), matching: matching);

bool _switchValue(WidgetTester tester) => tester
    .widget<SwitchListTile>(find.byKey(const Key('rules-tien-thuong')))
    .value;

bool? _checkboxValue(WidgetTester tester, String id) =>
    tester.widget<CheckboxListTile>(find.byKey(Key('rules-holiday-$id'))).value;

/// Lịch theo nếp nhà hiện tại (provider được giữ sống bằng listen).
FamilySchedule _schedule(ProviderContainer c) {
  final v = c.read(familyScheduleProvider);
  expect(
    v.hasValue,
    isTrue,
    reason: 'familyScheduleProvider chưa có giá trị: $v',
  );
  return v.requireValue;
}

void main() {
  final sampleRuleId = sampleFamily().customRules.single.id;

  testWidgets(
    'AC1 đủ mục: tiên thường, ngày 30, tháng nhuận, lễ tết, giờ nhắc, quy tắc riêng',
    (tester) async {
      await pumpFamilyRules(tester);

      expect(find.byKey(const Key('stub-family-rules')), findsOneWidget);
      expect(find.text('Nếp nhà'), findsWidgets);
      for (final key in [
        'rules-tien-thuong',
        'rules-day30',
        'rules-leap-month',
        for (final id in _holidayIds) 'rules-holiday-$id',
        'rules-reminder-hour',
        'custom-rule-$sampleRuleId',
        'custom-rule-add',
      ]) {
        await reveal(tester, key);
        expect(find.byKey(Key(key)), findsOneWidget, reason: key);
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('AC1 nhãn và giá trị ban đầu theo nếp nhà mẫu', (tester) async {
    await pumpFamilyRules(tester);

    await reveal(tester, 'rules-tien-thuong');
    expect(
      _inTile('rules-tien-thuong', find.text('Lễ tiên thường')),
      findsOneWidget,
    );
    expect(_switchValue(tester), isTrue);

    await reveal(tester, 'rules-day30');
    expect(_inTile('rules-day30', find.text('Chưa chọn')), findsOneWidget);

    await reveal(tester, 'rules-leap-month');
    expect(_inTile('rules-leap-month', find.text('Chưa chọn')), findsNothing);

    for (final id in _holidayIds) {
      await reveal(tester, 'rules-holiday-$id');
      expect(
        _checkboxValue(tester, id),
        id == 'tet-nguyen-dan' || id == 'thanh-minh',
        reason: id,
      );
    }

    await reveal(tester, 'rules-reminder-hour');
    expect(_inTile('rules-reminder-hour', find.text('07:00')), findsOneWidget);

    await reveal(tester, 'custom-rule-$sampleRuleId');
    expect(
      _inTile('custom-rule-$sampleRuleId', find.text('Giỗ ông nội (mẫu thử)')),
      findsOneWidget,
    );
  });

  testWidgets(
    'Tắt tiên thường → repo tienThuongEnabled false; AC3 lịch không còn tiên thường',
    (tester) async {
      final c = await pumpFamilyRules(tester);
      c.listen(familyScheduleProvider, (_, _) {});
      await tester.pumpAndSettle();
      expect(_schedule(c).gio.any((g) => g.kind == GioKind.tienThuong), isTrue);

      await _tap(tester, 'rules-tien-thuong');

      expect(storedRules(c).tienThuongEnabled, isFalse);
      expect(_switchValue(tester), isFalse);
      expect(
        _schedule(c).gio.any((g) => g.kind == GioKind.tienThuong),
        isFalse,
      );
    },
  );

  testWidgets(
    'AC2 trên màn: day30 "Chưa chọn" → chạm, Lưu → repo lastDayOfMonth, subtitle đổi, hết hỏi',
    (tester) async {
      final y = firstShortChapYear(2026);
      final c = await pumpFamilyRules(
        tester,
        snapshot: tc17Family(),
        clock: clockInLunarYear(y),
      );
      c.listen(familyScheduleProvider, (_, _) {});
      await tester.pumpAndSettle();
      expect(_schedule(c).needs, isNotEmpty);
      await reveal(tester, 'rules-day30');
      expect(_inTile('rules-day30', find.text('Chưa chọn')), findsOneWidget);

      await _tap(tester, 'rules-day30');
      expect(find.byKey(const Key('family-rule-dialog')), findsOneWidget);
      await tester.tap(find.byKey(const Key('family-rule-save')));
      await tester.pumpAndSettle();

      expect(storedRules(c).day30Rule, Day30Rule.lastDayOfMonth);
      await reveal(tester, 'rules-day30');
      expect(_inTile('rules-day30', find.text('Chưa chọn')), findsNothing);
      expect(
        _inTile('rules-day30', find.textContaining('Ngày cuối tháng')),
        findsOneWidget,
      );
      final s = _schedule(c);
      expect(s.needs, isEmpty);
      expect(
        s.gio
            .firstWhere(
              (g) =>
                  g.personId == khangId &&
                  g.kind == GioKind.gio &&
                  g.lunarYear == y,
            )
            .lunarDate,
        LunarDate(y, 12, 29),
      );
    },
  );

  testWidgets('AC2 đóng hộp hỏi bằng Để sau → không lưu, vẫn "Chưa chọn"', (
    tester,
  ) async {
    final c = await pumpFamilyRules(tester, snapshot: tc17Family());

    await _tap(tester, 'rules-day30');
    await tester.tap(find.byKey(const Key('family-rule-cancel')));
    await tester.pumpAndSettle();

    expect(storedRules(c).day30Rule, isNull);
    await reveal(tester, 'rules-day30');
    expect(_inTile('rules-day30', find.text('Chưa chọn')), findsOneWidget);
  });

  testWidgets(
    'Tháng nhuận: chạm → hộp hỏi chọn sẵn quy tắc hiện tại; chọn Tháng nhuận, Lưu → repo',
    (tester) async {
      final c = await pumpFamilyRules(tester);

      await _tap(tester, 'rules-leap-month');
      expect(
        tester.getSemantics(
          find.byKey(const Key('family-rule-option-regularMonth')),
        ),
        isSemantics(isChecked: true),
      );
      await tester.tap(
        find.byKey(const Key('family-rule-option-leapMonthWhenPresent')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('family-rule-save')));
      await tester.pumpAndSettle();

      expect(storedRules(c).leapMonthRule, LeapMonthRule.leapMonthWhenPresent);
    },
  );

  testWidgets(
    'Bật Tất niên giữ id lạ ram-thang-gieng; bỏ Tết thì mất Tết, vẫn giữ id lạ',
    (tester) async {
      final c = await pumpFamilyRules(tester);

      await _tap(tester, 'rules-holiday-tat-nien');
      expect(storedRules(c).holidaysEnabled.toSet(), {
        'tet-nguyen-dan',
        'ram-thang-gieng',
        'thanh-minh',
        'tat-nien',
      });
      expect(_checkboxValue(tester, 'tat-nien'), isTrue);

      await _tap(tester, 'rules-holiday-tet-nguyen-dan');
      expect(storedRules(c).holidaysEnabled.toSet(), {
        'ram-thang-gieng',
        'thanh-minh',
        'tat-nien',
      });
      expect(_checkboxValue(tester, 'tet-nguyen-dan'), isFalse);
    },
  );

  testWidgets('AC3 bỏ Tết trên màn → lịch lễ và nhắc không còn Tết', (
    tester,
  ) async {
    final c = await pumpFamilyRules(
      tester,
      clock: clockDaysBeforeTet(2027, 30),
    );
    c.listen(familyScheduleProvider, (_, _) {});
    await tester.pumpAndSettle();
    expect(
      _schedule(c).reminders.any((r) => r.refId == 'tet-nguyen-dan'),
      isTrue,
    );

    await _tap(tester, 'rules-holiday-tet-nguyen-dan');

    final s = _schedule(c);
    expect(s.holidays.any((h) => h.id == 'tet-nguyen-dan'), isFalse);
    expect(s.reminders.any((r) => r.refId == 'tet-nguyen-dan'), isFalse);
  });

  testWidgets(
    'Giờ nhắc 7 → 19: subtitle "19:00", repo reminderHour 19; AC3 nhắc tính lại giờ 19',
    (tester) async {
      final c = await pumpFamilyRules(
        tester,
        clock: clockDaysBeforeTet(2027, 30),
      );
      c.listen(familyScheduleProvider, (_, _) {});
      await tester.pumpAndSettle();
      expect(_schedule(c).reminders.map((r) => r.hour).toSet(), {7});

      await _tap(tester, 'rules-reminder-hour');
      for (var h = 0; h < 24; h++) {
        expect(
          find.byKey(Key('reminder-hour-$h')),
          findsOneWidget,
          reason: '$h',
        );
      }
      await tester.ensureVisible(find.byKey(const Key('reminder-hour-19')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('reminder-hour-19')));
      await tester.pumpAndSettle();

      expect(storedRules(c).reminderHour, 19);
      await reveal(tester, 'rules-reminder-hour');
      expect(
        _inTile('rules-reminder-hour', find.text('19:00')),
        findsOneWidget,
      );
      final reminders = _schedule(c).reminders;
      expect(reminders, isNotEmpty);
      expect(reminders.map((r) => r.hour).toSet(), {19});
    },
  );

  group('Quy tắc riêng', () {
    testWidgets('thêm (tiêu đề + nội dung) → hiện trong danh sách và repo', (
      tester,
    ) async {
      final c = await pumpFamilyRules(tester);
      final before = storedCustomRules(c);

      await _tap(tester, 'custom-rule-add');
      await tester.enterText(
        find.byKey(const Key('custom-rule-title')),
        'Quy tắc thử',
      );
      await tester.enterText(
        find.byKey(const Key('custom-rule-body')),
        'Nội dung quy tắc thử',
      );
      await tester.tap(find.byKey(const Key('custom-rule-save')));
      await tester.pumpAndSettle();

      final added = storedCustomRules(c)
          .where((r) => !before.contains(r))
          .toList();
      expect(added, hasLength(1));
      expect(added.single.title, 'Quy tắc thử');
      expect(added.single.body, 'Nội dung quy tắc thử');
      expect(added.single.householdId, storedRules(c).householdId);

      await reveal(tester, 'custom-rule-${added.single.id}');
      final tile = 'custom-rule-${added.single.id}';
      expect(_inTile(tile, find.text('Quy tắc thử')), findsOneWidget);
      expect(_inTile(tile, find.text('Nội dung quy tắc thử')), findsOneWidget);
    });

    testWidgets('tiêu đề rỗng → không lưu, hiện "Cần nhập tiêu đề"', (
      tester,
    ) async {
      final c = await pumpFamilyRules(tester);
      final before = storedCustomRules(c);

      await _tap(tester, 'custom-rule-add');
      await tester.enterText(find.byKey(const Key('custom-rule-title')), '   ');
      await tester.enterText(
        find.byKey(const Key('custom-rule-body')),
        'Chỉ có nội dung',
      );
      await tester.tap(find.byKey(const Key('custom-rule-save')));
      await tester.pumpAndSettle();

      expect(storedCustomRules(c), before);
      expect(find.text('Cần nhập tiêu đề'), findsOneWidget);
    });

    testWidgets('xóa → mất khỏi danh sách và repo', (tester) async {
      final c = await pumpFamilyRules(tester);

      await reveal(tester, 'custom-rule-delete-$sampleRuleId');
      expect(
        tester
            .widget<IconButton>(
              find.byKey(Key('custom-rule-delete-$sampleRuleId')),
            )
            .tooltip,
        'Xóa',
      );
      await _tap(tester, 'custom-rule-delete-$sampleRuleId');

      expect(storedCustomRules(c).any((r) => r.id == sampleRuleId), isFalse);
      expect(find.byKey(Key('custom-rule-$sampleRuleId')), findsNothing);
    });
  });

  testWidgets('AC4 không có mục lịch cúng sau khi mất', (tester) async {
    await pumpFamilyRules(
      tester,
      snapshot: tc17Family(),
      size: const Size(480, 6000),
    );
    final postDeath = find.textContaining(
      RegExp(r'sau khi mất|49 ngày|100 ngày|thất', caseSensitive: false),
    );

    expect(postDeath, findsNothing);
    await reveal(tester, 'custom-rule-add');
    expect(postDeath, findsNothing);
  });

  testWidgets(
    '360 dp textScale 2.0: không exception khi cuộn hết và mở từng hộp',
    (tester) async {
      await pumpFamilyRules(
        tester,
        snapshot: tc17Family(),
        size: const Size(360, 800),
        textScale: 2.0,
      );
      expect(tester.takeException(), isNull);

      for (final key in [
        'rules-tien-thuong',
        'rules-day30',
        'rules-leap-month',
        for (final id in _holidayIds) 'rules-holiday-$id',
        'rules-reminder-hour',
        'custom-rule-$sampleRuleId',
        'custom-rule-add',
      ]) {
        await reveal(tester, key);
        expect(
          tester.takeException(),
          isNull,
          reason: 'tràn khi cuộn tới $key',
        );
      }

      for (final key in [
        'rules-day30',
        'rules-leap-month',
        'rules-reminder-hour',
        'custom-rule-add',
      ]) {
        await _tap(tester, key);
        expect(tester.takeException(), isNull, reason: 'tràn khi mở hộp $key');
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'lỗi khi đóng hộp $key');
      }
    },
  );

  testWidgets(
    'Lưu lỗi → SnackBar tiếng Việt, không chứa chuỗi kỹ thuật, không đổi dữ liệu',
    (tester) async {
      final c = await pumpFamilyRules(
        tester,
        repoOverride: (ref) => _FailingSaveRulesRepository(
          InMemoryFamilyRulesRepository(ref.watch(inMemoryFamilyStoreProvider)),
        ),
      );

      await _tap(tester, 'rules-tien-thuong');

      expect(tester.takeException(), isNull);
      final snack = find.byType(SnackBar);
      expect(snack, findsOneWidget);
      final text = tester
          .widgetList<Text>(
            find.descendant(of: snack, matching: find.byType(Text)),
          )
          .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '')
          .join(' ');
      expect(
        text,
        anyOf(
          contains('Không lưu được'),
          contains(failureMessage(const Unknown(null))),
        ),
      );
      for (final tech in ['hong-ky-thuat', 'StateError', 'Unknown', 'Err(']) {
        expect(text, isNot(contains(tech)), reason: tech);
      }
      expect(storedRules(c).tienThuongEnabled, isTrue);
      expect(_switchValue(tester), isTrue, reason: 'không hiện như đã lưu');
    },
  );
}
