// Story 2.8: nhập ngày mất (TC08, TC09), dùng lõi lịch thật và kho trong bộ nhớ.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/app/paths.dart';
import 'package:nepnha/presentation/death_date/controller/death_date_controller.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import '../../features/today/today_harness.dart';

/// Ngày dương 1968–1975 mà UTC+7 và UTC+8 cho hai ngày âm khác nhau (TC08).
SolarDate _ambiguous() {
  for (var d = DateTime.utc(1968, 1, 1); ; d = d.add(const Duration(days: 1))) {
    final s = SolarDate(d.year, d.month, d.day);
    if (toLunar(s, CalendarTz.utc7) != toLunar(s, CalendarTz.utc8)) return s;
  }
}

/// Tháng âm thiếu (29 ngày) của năm 2023 (TC09).
int _shortMonth2023() {
  for (var m = 1; m <= 12; m++) {
    if (toSolar(LunarDate(2023, m, 30), CalendarTz.utc7) is Err) return m;
  }
  throw StateError('không có tháng thiếu');
}

/// Đồng hồ đổi được giữa hai lần lưu (F2).
final class _MutableClock implements Clock {
  _MutableClock(this.now);

  DateTime now;

  @override
  DateTime nowUtc() => now;
}

String get _selfId => sampleFamily().persons.firstWhere((p) => p.isSelf).id;

DeathDate? _dd(ProviderContainer c, String id) => c
    .read(familyRepositoryProvider)
    .snapshot()
    .deathDates
    .where((d) => d.personId == id)
    .firstOrNull;

Future<ProviderContainer> _open(WidgetTester t, String id) => pumpNepNha(
  t,
  location: '${AppPaths.deathDate}?id=$id',
  size: const Size(480, 2400),
);

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> _date(
  WidgetTester t, {
  int? day,
  int? month,
  required int year,
}) async {
  if (day != null) {
    await t.enterText(find.byKey(const Key('death-day')), '$day');
  }
  if (month != null) {
    await t.enterText(find.byKey(const Key('death-month')), '$month');
  }
  await t.enterText(find.byKey(const Key('death-year')), '$year');
  await t.pumpAndSettle();
}

Future<void> _pick(WidgetTester t, String key, String item) async {
  await _tap(t, find.byKey(Key(key)));
  await t.tap(find.text(item).last);
  await t.pumpAndSettle();
}

String _preview(WidgetTester t) =>
    t.widget<Text>(find.byKey(const Key('death-status-preview'))).data!;

void main() {
  testWidgets(
    'AC1: hỏi nơi mất chỉ khi ngày trong 1968–1975; chỉ năm thì ẩn ngày, tháng',
    (t) async {
      await _open(t, khangId);
      await _tap(t, find.text('Dương lịch'));
      await _date(t, day: 10, month: 3, year: 1972);
      expect(find.byKey(const Key('death-region')), findsOneWidget);
      await _date(t, day: 10, month: 3, year: 1980);
      expect(find.byKey(const Key('death-region')), findsNothing);
      await _tap(t, find.text('Chỉ biết năm'));
      expect(find.byKey(const Key('death-day')), findsNothing);
      expect(find.byKey(const Key('death-month')), findsNothing);
    },
  );

  testWidgets(
    'AC2: hiện ngày âm, can chi, lịch đã dùng; trước 1976 có nhãn "chưa kiểm chứng"',
    (t) async {
      await _open(t, khangId);
      await _tap(t, find.text('Dương lịch'));
      await _date(t, day: 10, month: 3, year: 2000);
      final l = toLunar(const SolarDate(2000, 3, 10), CalendarTz.utc7);
      expect(
        find.textContaining(
          'ngày ${l.day} tháng ${l.month} năm ${canChiOfYear(l.year)}',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('lịch UTC+7'), findsOneWidget);
      expect(find.byKey(const Key('death-unverified')), findsNothing);

      await _date(t, day: 10, month: 3, year: 1960);
      expect(find.byKey(const Key('death-unverified')), findsOneWidget);
      expect(find.textContaining('lịch UTC+8'), findsOneWidget);
    },
  );

  testWidgets(
    'TC08: hai phương án có nhãn, "Cần xác nhận", chưa sinh giỗ tới khi chọn và có nguồn',
    (t) async {
      final s = _ambiguous();
      final c = await _open(t, khangId);
      await _tap(t, find.text('Dương lịch'));
      await _date(t, day: s.day, month: s.month, year: s.year);
      await _tap(
        t,
        find.descendant(
          of: find.byKey(const Key('death-region')),
          matching: find.text('Chưa rõ'),
        ),
      );
      expect(find.byKey(const Key('death-choose')), findsOneWidget);
      expect(find.textContaining('Phương án 1:'), findsOneWidget);
      expect(find.textContaining('Phương án 2:'), findsOneWidget);
      expect(_preview(t), contains('Cần xác nhận'));

      await _tap(t, find.byKey(const Key('death-save')));
      var d = _dd(c, khangId)!;
      expect(d.status, DateStatus.needsConfirmation);
      expect(
        d.lunarDate,
        isNull,
        reason: 'chưa chọn lịch thì chưa có ngày âm để sinh giỗ',
      );
      expect(d.solarDate, s);
      final snap = c.read(familyRepositoryProvider).snapshot();
      expect(
        gioSchedule(
          snap.personById(khangId)!,
          d,
          snap.familyRules,
          clock: defaultClock(),
          years: 1,
        ),
        isA<GioScheduled>().having(
          (g) => g.occurrences,
          'occurrences',
          isEmpty,
        ),
      );

      await _tap(t, find.byKey(const Key('death-option-1')));
      expect(_preview(t), contains('Cần xác nhận'), reason: 'chưa có nguồn');
      await _pick(t, 'death-source', 'Bia mộ');
      expect(_preview(t), contains('Đã xác nhận'));
      await _tap(t, find.byKey(const Key('death-save')));

      d = _dd(c, khangId)!;
      expect(d.status, DateStatus.confirmed);
      expect(d.calendarTz, CalendarTz.utc8);
      expect(d.lunarDate, toLunar(s, CalendarTz.utc8));
      expect(d.confirmedBy, _selfId);
      expect(d.confirmedAt, isNotNull);
      final sources = c
          .read(familyRepositoryProvider)
          .snapshot()
          .dateSources
          .where((e) => e.personId == khangId);
      expect(sources.map((e) => e.kind), contains(DateSourceKind.tombstone));
    },
  );

  testWidgets('TC09: ngày không tồn tại thì nêu lý do, không có nút lưu', (
    t,
  ) async {
    final c = await _open(t, khangId);
    final before = _dd(c, khangId);
    await _tap(t, find.text('Dương lịch'));
    await _date(t, day: 31, month: 2, year: 1980);
    expect(find.textContaining('chỉ có 29 ngày'), findsOneWidget);
    expect(find.byKey(const Key('death-save')), findsNothing);

    await _tap(t, find.text('Âm lịch'));
    final m = _shortMonth2023();
    await _date(t, day: 30, month: m, year: 2023);
    expect(find.textContaining('tháng thiếu'), findsOneWidget);
    expect(find.byKey(const Key('death-save')), findsNothing);

    await _date(t, day: 1, month: 4, year: 2021);
    await _tap(t, find.byKey(const Key('death-leap')));
    expect(find.textContaining('không có tháng 4 nhuận'), findsOneWidget);
    expect(find.byKey(const Key('death-save')), findsNothing);
    expect(_dd(c, khangId), before);
  });

  testWidgets('Chỉ năm: lưu là Ước lượng', (t) async {
    final c = await _open(t, khangId);
    await _tap(t, find.text('Chỉ biết năm'));
    await _date(t, year: 1950);
    expect(find.byKey(const Key('death-estimated')), findsOneWidget);
    await _tap(t, find.byKey(const Key('death-save')));
    final d = _dd(c, khangId)!;
    expect(d.status, DateStatus.estimated);
    expect(d.estimatedYear, 1950);
    expect(d.lunarDate, isNull);
  });

  testWidgets('Ước lượng → Đã xác nhận; đánh dấu có dị bản', (t) async {
    final c = await _open(t, locId);
    expect(find.textContaining('Hiện tại: Ước lượng'), findsOneWidget);
    await _tap(t, find.text('Âm lịch'));
    await _date(t, day: 5, month: 3, year: 1980);
    await _pick(t, 'death-source', 'Lời kể');
    await _tap(t, find.byKey(const Key('death-save')));
    expect(_dd(c, locId)!.status, DateStatus.confirmed);
    expect(_dd(c, locId)!.lunarDate, const LunarDate(1980, 3, 5));

    // Lưu lại khi chưa sửa ngày: nguồn đã ghi vẫn làm chứng.
    expect(_preview(t), contains('Đã xác nhận'));
    await _tap(t, find.byKey(const Key('death-save')));
    expect(_dd(c, locId)!.status, DateStatus.confirmed);

    await _tap(t, find.byKey(const Key('death-variant')));
    expect(_preview(t), contains('Có dị bản'));
    await _tap(t, find.byKey(const Key('death-save')));
    expect(_dd(c, locId)!.status, DateStatus.variant);

    // Sửa ngày thì nguồn cũ không còn làm chứng cho ngày mới.
    await _tap(t, find.byKey(const Key('death-variant')));
    await _date(t, day: 6, month: 3, year: 1980);
    expect(_preview(t), contains('Cần xác nhận'));
    await _tap(t, find.byKey(const Key('death-save')));
    expect(_dd(c, locId)!.status, DateStatus.needsConfirmation);
    expect(_preview(t), contains('Cần xác nhận'));
  });

  // ---- 2.8 sửa finding F1/F5/F2 (bước RED) ----

  testWidgets(
    'F1: ngày có dị bản nhưng không có dòng nguồn nào, bỏ tích dị bản rồi lưu thì KHÔNG thành Đã xác nhận',
    (t) async {
      final base = sampleFamily();
      final snap = base.copyWith(
        dateSources: [
          for (final s in base.dateSources)
            if (s.personId != dinhId) s,
        ],
      );
      expect(
        snap.deathDates.firstWhere((d) => d.personId == dinhId).status,
        DateStatus.variant,
        reason: 'tiền điều kiện: dinhId đang Có dị bản, không còn nguồn',
      );
      final c = await pumpNepNha(
        t,
        location: '${AppPaths.deathDate}?id=$dinhId',
        size: const Size(480, 2400),
        snapshot: snap,
      );
      await _tap(t, find.byKey(const Key('death-variant')));
      expect(
        _preview(t),
        contains('Cần xác nhận'),
        reason: 'không có nguồn thật thì không thể là Đã xác nhận',
      );
      await _tap(t, find.byKey(const Key('death-save')));
      expect(_dd(c, dinhId)!.status, DateStatus.needsConfirmation);
      expect(_dd(c, dinhId)!.confirmedAt, isNull);
    },
  );

  testWidgets(
    'F1 (chống hồi quy): ngày Đã xác nhận có dòng nguồn, mở và lưu lại không sửa thì vẫn Đã xác nhận',
    (t) async {
      final c = await _open(t, maiId);
      expect(_preview(t), contains('Đã xác nhận'));
      await _tap(t, find.byKey(const Key('death-save')));
      expect(_dd(c, maiId)!.status, DateStatus.confirmed);
    },
  );

  test('F1: statusFor với dị bản và nguồn đã có (chống hồi quy)', () {
    const one = ConversionOutcome([
      ConversionOption(CalendarTz.utc7, LunarDate(2000, 1, 1)),
    ], verified: true);
    expect(
      statusFor(outcome: one, sourceOnFile: true, variant: true),
      DateStatus.variant,
    );
    expect(
      statusFor(outcome: one, sourceOnFile: false, variant: false),
      DateStatus.needsConfirmation,
    );
  });

  testWidgets(
    'F5: chọn nguồn rồi chuyển sang "Chỉ biết năm" thì lưu KHÔNG ghi thêm dòng nguồn',
    (t) async {
      final c = await _open(t, khangId);
      List<DateSource> mine() => c
          .read(familyRepositoryProvider)
          .snapshot()
          .dateSources
          .where((e) => e.personId == khangId)
          .toList();
      final before = mine().length;
      await _pick(t, 'death-source', 'Bia mộ');
      await _tap(t, find.text('Chỉ biết năm'));
      expect(find.byKey(const Key('death-source')), findsNothing);
      await _date(t, year: 1950);
      await _tap(t, find.byKey(const Key('death-save')));
      expect(_dd(c, khangId)!.status, DateStatus.estimated);
      expect(
        mine().length,
        before,
        reason: 'ngày ước lượng không được kèm nguồn ẩn',
      );
    },
  );

  testWidgets(
    'F2: lưu lại ngày Đã xác nhận khi chưa sửa thì giữ nguyên confirmedAt/confirmedBy',
    (t) async {
      final t1 = DateTime.utc(2027, 1, 10, 3);
      final clock = _MutableClock(t1);
      final c = await pumpNepNha(
        t,
        location: '${AppPaths.deathDate}?id=$locId',
        size: const Size(480, 2400),
        clock: clock,
      );
      await _tap(t, find.text('Âm lịch'));
      await _date(t, day: 5, month: 3, year: 1980);
      await _pick(t, 'death-source', 'Lời kể');
      await _tap(t, find.byKey(const Key('death-save')));
      expect(_dd(c, locId)!.status, DateStatus.confirmed);
      expect(_dd(c, locId)!.confirmedAt, t1);

      clock.now = DateTime.utc(2027, 2, 10, 3);
      await _tap(t, find.byKey(const Key('death-save')));
      expect(_dd(c, locId)!.status, DateStatus.confirmed);
      expect(_dd(c, locId)!.confirmedAt, t1);
      expect(_dd(c, locId)!.confirmedBy, _selfId);
    },
  );

  testWidgets(
    'F2: ngày Đã xác nhận có sẵn (Mai, do người khác xác nhận) lưu lại không sửa thì giữ người và thời điểm cũ',
    (t) async {
      final before = sampleFamily().deathDates.firstWhere(
        (d) => d.personId == maiId,
      );
      expect(before.confirmedBy, isNot(_selfId), reason: 'tiền điều kiện');
      final c = await _open(t, maiId);
      await _tap(t, find.byKey(const Key('death-save')));
      final d = _dd(c, maiId)!;
      expect(d.status, DateStatus.confirmed);
      expect(d.confirmedBy, before.confirmedBy);
      expect(d.confirmedAt, before.confirmedAt);
    },
  );

  // ---- 2.8 nghiệm thu độc lập: ca biên bổ sung (hành vi đã chọn, phải xanh ngay) ----

  testWidgets(
    'F1+F2: ngày Có dị bản CÓ dòng nguồn, bỏ tích dị bản rồi lưu thì Đã xác nhận MỚI (người và lúc hiện tại, không giữ giá trị cũ)',
    (t) async {
      final base = sampleFamily();
      final oldAt = DateTime.utc(2026, 1, 5, 1);
      final snap = base.copyWith(
        deathDates: [
          for (final d in base.deathDates)
            if (d.personId == dinhId)
              d.copyWith(confirmedBy: thuId, confirmedAt: oldAt)
            else
              d,
        ],
      );
      expect(
        base.dateSources.where((s) => s.personId == dinhId),
        isNotEmpty,
        reason: 'tiền điều kiện: dinhId có dòng nguồn',
      );
      final now = DateTime.utc(2027, 3, 1, 4);
      final c = await pumpNepNha(
        t,
        location: '${AppPaths.deathDate}?id=$dinhId',
        size: const Size(480, 2400),
        snapshot: snap,
        clock: _MutableClock(now),
      );
      await _tap(t, find.byKey(const Key('death-variant')));
      expect(_preview(t), contains('Đã xác nhận'));
      await _tap(t, find.byKey(const Key('death-save')));
      final d = _dd(c, dinhId)!;
      expect(d.status, DateStatus.confirmed);
      expect(d.confirmedAt, now, reason: 'xác nhận mới, không giữ lúc cũ');
      expect(d.confirmedBy, _selfId, reason: 'người xác nhận hiện tại');
    },
  );

  testWidgets(
    'F2 (dữ liệu cũ): ngày Đã xác nhận không có dòng nguồn nào, mở và lưu lại không sửa thì vẫn Đã xác nhận và giữ người, lúc cũ',
    (t) async {
      final before = sampleFamily().deathDates.firstWhere(
        (d) => d.personId == khangId,
      );
      expect(
        sampleFamily().dateSources.where((s) => s.personId == khangId),
        isEmpty,
        reason: 'tiền điều kiện: dữ liệu cũ, không có nguồn',
      );
      final c = await pumpNepNha(
        t,
        location: '${AppPaths.deathDate}?id=$khangId',
        size: const Size(480, 2400),
        clock: _MutableClock(DateTime.utc(2027, 3, 1, 4)),
      );
      await _tap(t, find.byKey(const Key('death-save')));
      final d = _dd(c, khangId)!;
      expect(d.status, DateStatus.confirmed);
      expect(d.confirmedBy, before.confirmedBy);
      expect(d.confirmedAt, before.confirmedAt);
    },
  );

  test('statusFor theo Hình 3.4', () {
    const one = ConversionOutcome([
      ConversionOption(CalendarTz.utc7, LunarDate(2000, 1, 1)),
    ], verified: true);
    expect(
      statusFor(outcome: const ConversionOutcome([], estimated: true)),
      DateStatus.estimated,
    );
    expect(statusFor(outcome: one), DateStatus.needsConfirmation);
    expect(
      statusFor(outcome: one, source: DateSourceKind.document),
      DateStatus.confirmed,
    );
    expect(
      statusFor(outcome: one, source: DateSourceKind.document, variant: true),
      DateStatus.variant,
    );
    expect(statusFor(outcome: one, sourceOnFile: true), DateStatus.confirmed);
  });
}
