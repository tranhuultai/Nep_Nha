// Story 3.4 · tiện ích dùng chung cho test màn Nếp nhà (không phải file test, chỉ được import).
// Dữ liệu TC17 dựng từ sampleFamily() (nhân vật hư cấu); năm âm tính bằng lõi, không gõ tay.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/app/dependency_injection/family_rules_providers.dart';
import 'package:nepnha/app/theme.dart';
import 'package:nepnha/data/stores/in_memory_family_store.dart';
import 'package:nepnha/domain/repositories/family_rules_repository.dart';
import 'package:nepnha/features/family_rules/controller/family_rules_controller.dart';
import 'package:nepnha/features/family_rules/ui/family_rules_screen.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/fakes.dart';
import 'package:nepnha_core/testing/sample_family.dart';

bool _chapHas30(int y) =>
    toSolar(LunarDate(y, 12, 30), CalendarTz.utc7) is Ok<SolarDate>;

/// Năm âm `y >= from` đầu tiên có tháng Chạp thiếu (không có ngày 30).
int firstShortChapYear(int from) {
  for (var y = from; y <= 2100; y++) {
    if (!_chapHas30(y)) return y;
  }
  throw StateError('Không có năm Chạp thiếu từ $from');
}

/// Năm âm `y < to` gần nhất có tháng Chạp đủ (có ngày 30).
int fullChapYearBefore(int to) {
  for (var y = to - 1; y >= 1900; y--) {
    if (_chapHas30(y)) return y;
  }
  throw StateError('Không có năm Chạp đủ trước $to');
}

SolarDate _solar(LunarDate l) => switch (toSolar(l, CalendarTz.utc7)) {
  Ok(:final value) => value,
  Err() => throw StateError('Ngày âm không tồn tại: $l'),
};

/// Đồng hồ ở 10 giờ sáng giờ Việt Nam ngày 10 tháng Giêng năm âm [y].
FixedClock clockInLunarYear(int y) {
  final s = _solar(LunarDate(y, 1, 10));
  return FixedClock(DateTime.utc(s.year, s.month, s.day, 3));
}

/// Đồng hồ [days] ngày trước Tết năm âm [y] (10 giờ sáng giờ Việt Nam).
FixedClock clockDaysBeforeTet(int y, int days) {
  final s = _solar(LunarDate(y, 1, 1));
  return FixedClock(
    DateTime.utc(s.year, s.month, s.day, 3).subtract(Duration(days: days)),
  );
}

/// Năm âm của "hôm nay" theo [clock] (giờ Việt Nam).
int lunarYearOf(Clock clock) {
  final now = clock.nowUtc().add(const Duration(hours: 7));
  return toLunar(SolarDate(now.year, now.month, now.day), CalendarTz.utc7).year;
}

/// Người đầu tiên (và thứ hai khi [people] = 2) được đổi ngày mất sang 30 tháng Chạp.
const tc17PersonIds = [khangId, dinhId];

/// Gia đình TC17: [people] người mất ngày 30 tháng Chạp của một năm Chạp đủ,
/// trạng thái confirmed; nếp nhà chưa chọn quy tắc ngày 30.
FamilySnapshot tc17Family({int people = 1}) {
  assert(people == 1 || people == 2);
  final base = sampleFamily();
  final ids = tc17PersonIds.take(people).toSet();
  final death = LunarDate(fullChapYearBefore(2020), 12, 30);
  final r = base.familyRules;
  return base.copyWith(
    deathDates: [
      for (final d in base.deathDates)
        ids.contains(d.personId)
            ? d.copyWith(lunarDate: death, status: DateStatus.confirmed)
            : d,
    ],
    // copyWith không đặt lại null được: dựng lại để day30Rule chắc chắn null.
    familyRules: FamilyRules(
      householdId: r.householdId,
      tienThuongEnabled: r.tienThuongEnabled,
      leapMonthRule: r.leapMonthRule,
      reminderHour: r.reminderHour,
      holidaysEnabled: r.holidaysEnabled,
    ),
  );
}

/// Override kho trong bộ nhớ bằng [snapshot]; kho đóng khi provider bị hủy.
Override storeOverride(FamilySnapshot snapshot) =>
    inMemoryFamilyStoreProvider.overrideWith((ref) {
      final store = InMemoryFamilyStore(initial: snapshot);
      ref.onDispose(store.dispose);
      return store;
    });

/// Container cho test provider: kho [snapshot] (mặc định sampleFamily) + đồng hồ [clock].
ProviderContainer makeFamilyContainer({
  FamilySnapshot? snapshot,
  required Clock clock,
  List<Override> extra = const [],
}) {
  final container = ProviderContainer(
    overrides: [
      storeOverride(snapshot ?? sampleFamily()),
      familyClockProvider.overrideWithValue(clock),
      ...extra,
    ],
  );
  addTearDown(container.dispose);
  return container;
}

/// Chạy hết microtask/timer 0 đang chờ để stream của kho kịp phát.
Future<void> flush() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

/// Mở màn Nếp nhà với kho [snapshot] và đồng hồ [clock]; trả container để đọc kho/provider.
Future<ProviderContainer> pumpFamilyRules(
  WidgetTester tester, {
  FamilySnapshot? snapshot,
  Clock? clock,
  Size size = const Size(480, 1600),
  double textScale = 1,
  FamilyRulesRepository Function(Ref ref)? repoOverride,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        storeOverride(snapshot ?? sampleFamily()),
        familyClockProvider.overrideWithValue(
          clock ?? clockDaysBeforeTet(2027, 30),
        ),
        if (repoOverride != null)
          familyRulesRepositoryProvider.overrideWith(repoOverride),
      ],
      child: MaterialApp(
        theme: buildNepNhaTheme(),
        locale: const Locale('vi'),
        supportedLocales: const [Locale('vi')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: const FamilyRulesScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(
    tester.element(find.byType(FamilyRulesScreen)),
  );
}

/// Danh sách cuộn của màn Nếp nhà.
Finder get rulesScrollable => find
    .descendant(
      of: find.byKey(const Key('stub-family-rules')),
      matching: find.byType(Scrollable),
    )
    .first;

/// Về đầu danh sách rồi cuộn xuống tới khi thấy [key] (ListView dựng lười;
/// không phụ thuộc thứ tự các mục).
Future<void> reveal(WidgetTester tester, String key) async {
  await tester.drag(rulesScrollable, const Offset(0, 20000));
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(
    find.byKey(Key(key)),
    150,
    scrollable: rulesScrollable,
  );
  await tester.pumpAndSettle();
}

/// Nếp nhà hiện có trong kho.
FamilyRules storedRules(ProviderContainer c) =>
    c.read(familyReaderProvider).snapshot().familyRules;

/// Quy ước riêng hiện có trong kho.
List<CustomRule> storedCustomRules(ProviderContainer c) =>
    c.read(familyReaderProvider).snapshot().customRules;
