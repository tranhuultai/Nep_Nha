// Story 3.4 · provider lịch theo nếp nhà (plan 3.4 §Interfaces). Viết từ AC trước khi có mã (RED).
// AC2 TC17 (lõi qua provider), AC3 đổi nếp nhà thì lịch giỗ và nhắc tính lại, AC4 không lịch cúng
// sau khi mất; edge: hai người cùng mất ngày 30 tháng Chạp; tháng nhuận chưa chọn quy tắc.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/features/family_rules/controller/family_rules_controller.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import 'family_rules_harness.dart';

/// Giữ provider sống suốt test rồi đọc lịch sau khi kho kịp phát thay đổi.
Future<FamilySchedule> _schedule(ProviderContainer c) async {
  await flush();
  return c.read(familyScheduleProvider.future);
}

ProviderContainer _container({FamilySnapshot? snapshot, required Clock clock}) {
  final c = makeFamilyContainer(snapshot: snapshot, clock: clock);
  c.listen(familyScheduleProvider, (_, _) {});
  c.listen(familyRulesControllerProvider, (_, _) {});
  return c;
}

Future<void> _saveRules(
  ProviderContainer c,
  FamilyRules Function(FamilyRules) change,
) async {
  final current = storedRules(c);
  final result = await c
      .read(familyRulesControllerProvider.notifier)
      .saveRules(change(current));
  expect(result, isA<Ok<void>>(), reason: 'lưu nếp nhà phải Ok: $result');
}

void main() {
  // TC17: năm Chạp thiếu đầu tiên từ 2026, đồng hồ đặt trong năm âm đó.
  final y = firstShortChapYear(2026);
  final tc17Clock = clockInLunarYear(y);
  // Tết năm sau còn 30 ngày: có sự kiện trong cửa sổ nhắc 60 ngày.
  final nearTet = clockDaysBeforeTet(2027, 30);

  group('AC2 TC17 qua provider', () {
    test(
      'AC2 TC17 lõi: năm Chạp thiếu → needs có day30, suggested ngày 29',
      () async {
        final c = _container(snapshot: tc17Family(), clock: tc17Clock);

        final s = await _schedule(c);

        expect(s.needs, hasLength(1));
        final n = s.needs.single;
        expect(n.personId, khangId);
        expect(n.need.kind, FamilyRuleKind.day30);
        expect(n.need.lunarYear, y);
        expect(n.need.suggested, LunarDate(y, 12, 29));
        expect(
          s.gio.where((g) => g.personId == khangId),
          isEmpty,
          reason: 'chưa chọn quy tắc thì chưa có lịch giỗ của người đó',
        );
      },
    );

    test(
      'AC2 lưu lastDayOfMonth → hết hỏi mọi năm sau, năm Y ra 29/12',
      () async {
        final c = _container(snapshot: tc17Family(), clock: tc17Clock);
        expect((await _schedule(c)).needs, isNotEmpty);

        await _saveRules(
          c,
          (r) => r.copyWith(day30Rule: Day30Rule.lastDayOfMonth),
        );
        final s = await _schedule(c);

        expect(s.needs, isEmpty);
        final gio = s.gio
            .where((g) => g.personId == khangId && g.kind == GioKind.gio)
            .toList();
        expect(gio, hasLength(20), reason: '20 năm, không năm nào bị bỏ');
        expect(
          gio.firstWhere((g) => g.lunarYear == y).lunarDate,
          LunarDate(y, 12, 29),
        );
        expect(storedRules(c).day30Rule, Day30Rule.lastDayOfMonth);
      },
    );

    test('Edge 2 người cùng ngày 30: needs có 2 người; lưu một lần → cả hai hết hỏi', () async {
      final c = _container(snapshot: tc17Family(people: 2), clock: tc17Clock);

      final before = await _schedule(c);
      expect(before.needs.map((n) => n.personId).toSet(), {khangId, dinhId});
      expect(
        before.needs.every((n) => n.need.kind == FamilyRuleKind.day30),
        isTrue,
      );

      await _saveRules(
        c,
        (r) => r.copyWith(day30Rule: Day30Rule.lastDayOfMonth),
      );
      final after = await _schedule(c);

      expect(after.needs, isEmpty);
      for (final id in [khangId, dinhId]) {
        final g = after.gio.firstWhere(
          (g) => g.personId == id && g.kind == GioKind.gio && g.lunarYear == y,
        );
        expect(g.lunarDate, LunarDate(y, 12, 29), reason: id);
      }
    });

    test(
      'Edge tháng nhuận chưa chọn quy tắc → needs leapMonth; lưu → hết hỏi',
      () async {
        // Mẫu: bà Mai mất 15 tháng 4 nhuận năm 2020; năm 2020 có tháng 4 nhuận.
        final base = sampleFamily();
        final r = base.familyRules;
        final snapshot = base.copyWith(
          familyRules: FamilyRules(
            householdId: r.householdId,
            tienThuongEnabled: r.tienThuongEnabled,
            reminderHour: r.reminderHour,
            holidaysEnabled: r.holidaysEnabled,
          ),
        );
        final c = _container(snapshot: snapshot, clock: clockInLunarYear(2020));

        final before = await _schedule(c);
        final n = before.needs.singleWhere((n) => n.personId == maiId);
        expect(n.need.kind, FamilyRuleKind.leapMonth);
        expect(n.need.lunarYear, 2020);

        await _saveRules(
          c,
          (r) => r.copyWith(leapMonthRule: LeapMonthRule.regularMonth),
        );
        expect((await _schedule(c)).needs, isEmpty);
      },
    );
  });

  group('AC3 đổi nếp nhà thì lịch giỗ và nhắc tính lại', () {
    test('AC3 đổi reminderHour → reminders tính lại với giờ mới', () async {
      final c = _container(clock: nearTet);
      final before = await _schedule(c);
      expect(before.reminders, isNotEmpty);
      expect(before.reminders.map((r) => r.hour).toSet(), {7});

      await _saveRules(c, (r) => r.copyWith(reminderHour: 19));
      final after = await _schedule(c);

      expect(after.reminders, isNotEmpty);
      expect(after.reminders.map((r) => r.hour).toSet(), {19});
    });

    test(
      'AC3 nhắc chỉ trong 60 ngày từ hôm nay (giờ VN), có Tết sắp tới',
      () async {
        final c = _container(clock: nearTet);
        final s = await _schedule(c);

        final now = nearTet.nowUtc().add(const Duration(hours: 7));
        final today = DateTime.utc(now.year, now.month, now.day);
        for (final r in s.reminders) {
          final d = DateTime.utc(
            r.notifyDate.year,
            r.notifyDate.month,
            r.notifyDate.day,
          );
          expect(d.isBefore(today), isFalse, reason: '$r');
          expect(d.difference(today).inDays, lessThan(60), reason: '$r');
        }
        expect(s.reminders.any((r) => r.refId == 'tet-nguyen-dan'), isTrue);
      },
    );

    test(
      'AC3 tắt tiên thường → không còn GioKind.tienThuong; bật lại → có',
      () async {
        final c = _container(clock: nearTet);
        expect(
          (await _schedule(c)).gio.any((g) => g.kind == GioKind.tienThuong),
          isTrue,
        );

        await _saveRules(c, (r) => r.copyWith(tienThuongEnabled: false));
        final off = await _schedule(c);
        expect(off.gio, isNotEmpty);
        expect(off.gio.any((g) => g.kind == GioKind.tienThuong), isFalse);

        await _saveRules(c, (r) => r.copyWith(tienThuongEnabled: true));
        expect(
          (await _schedule(c)).gio.any((g) => g.kind == GioKind.tienThuong),
          isTrue,
        );
      },
    );

    test('AC3 bỏ một lễ tết → holidays và reminders không còn id đó', () async {
      final c = _container(clock: nearTet);
      final before = await _schedule(c);
      expect(before.holidays.any((h) => h.id == 'tet-nguyen-dan'), isTrue);
      expect(before.reminders.any((r) => r.refId == 'tet-nguyen-dan'), isTrue);

      await _saveRules(
        c,
        (r) => r.copyWith(
          holidaysEnabled: [
            for (final id in r.holidaysEnabled)
              if (id != 'tet-nguyen-dan') id,
          ],
        ),
      );
      final after = await _schedule(c);

      expect(after.holidays.any((h) => h.id == 'tet-nguyen-dan'), isFalse);
      expect(after.reminders.any((r) => r.refId == 'tet-nguyen-dan'), isFalse);
      expect(after.holidays.any((h) => h.id == 'thanh-minh'), isTrue);
    });

    test('AC3 holidays gồm năm âm hiện tại và năm sau', () async {
      final c = _container(clock: nearTet);
      final s = await _schedule(c);
      final year = lunarYearOf(nearTet);

      final tetYears = s.holidays
          .where((h) => h.id == 'tet-nguyen-dan')
          .map((h) => h.lunarDate!.year)
          .toSet();
      expect(tetYears, {year, year + 1});
    });
  });

  group('AC4 không lịch cúng sau khi mất (BR-07)', () {
    test('AC4 mọi gio.kind ⊆ {gio, tienThuong}', () async {
      final c = _container(clock: nearTet);
      final s = await _schedule(c);

      expect(s.gio, isNotEmpty);
      expect(
        s.gio.map((g) => g.kind).toSet().difference({
          GioKind.gio,
          GioKind.tienThuong,
        }),
        isEmpty,
      );
    });
  });

  group('AC3 FamilyRulesController.updateRules gọi chồng lấn', () {
    // Review TV2 PR #34: hai lần updateRules chạy song song đều đọc nếp nhà cũ,
    // lần ghi sau đè lần ghi trước (lost update).
    test(
      'AC3 hai updateRules không await xen giữa → kho có cả hai thay đổi',
      () async {
        final base = sampleFamily();
        final c = _container(
          snapshot: base.copyWith(
            familyRules: base.familyRules.copyWith(
              tienThuongEnabled: false,
              reminderHour: 7,
            ),
          ),
          clock: nearTet,
        );
        final controller = c.read(familyRulesControllerProvider.notifier);

        final results = await Future.wait([
          controller.updateRules((r) => r.copyWith(tienThuongEnabled: true)),
          controller.updateRules((r) => r.copyWith(reminderHour: 20)),
        ]);

        expect(results, everyElement(isA<Ok<void>>()));
        final stored = storedRules(c);
        expect(stored.tienThuongEnabled, isTrue, reason: 'thay đổi thứ nhất');
        expect(stored.reminderHour, 20, reason: 'thay đổi thứ hai');
      },
    );
  });

  group('FamilyRulesController quy tắc riêng', () {
    test('tiêu đề chỉ khoảng trắng → Err(Unknown), không lưu', () async {
      final c = _container(clock: nearTet);
      final before = storedCustomRules(c);

      final result = await c
          .read(familyRulesControllerProvider.notifier)
          .saveCustomRule(
            householdId: storedRules(c).householdId,
            title: '   ',
            body: 'Nội dung thử',
          );

      expect(
        result,
        isA<Err<void>>().having((e) => e.failure, 'failure', isA<Unknown>()),
      );
      expect(storedCustomRules(c), before);
    });

    test(
      'id null → tạo id mới, lưu tiêu đề/nội dung đã trim; xóa thì mất',
      () async {
        final c = _container(clock: nearTet);
        final before = storedCustomRules(c);
        final controller = c.read(familyRulesControllerProvider.notifier);

        final saved = await controller.saveCustomRule(
          householdId: storedRules(c).householdId,
          title: '  Quy tắc thử  ',
          body: '  Nội dung thử  ',
        );
        expect(saved, isA<Ok<void>>());

        final added = storedCustomRules(c)
            .where((r) => !before.contains(r))
            .toList();
        expect(added, hasLength(1));
        expect(added.single.title, 'Quy tắc thử');
        expect(added.single.body, 'Nội dung thử');
        expect(
          added.single.id,
          matches(
            RegExp(
              r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
            ),
          ),
        );

        expect(
          await controller.deleteCustomRule(added.single.id),
          isA<Ok<void>>(),
        );
        expect(storedCustomRules(c), before);
      },
    );
  });
}
