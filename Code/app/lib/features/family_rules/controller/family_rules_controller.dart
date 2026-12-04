import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/app/dependency_injection/family_rules_providers.dart';
import 'package:nepnha/domain/repositories/family_rules_repository.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:uuid/uuid.dart';

part 'family_rules_controller.g.dart';

// shortcut: Clock hệ thống tạm trong feature vì lõi chưa có; chuyển sang lõi khi có.
final class SystemClock implements Clock {
  const SystemClock();
  @override
  DateTime nowUtc() => DateTime.now().toUtc();
}

/// Đồng hồ cho lịch theo nếp nhà; test override.
@Riverpod(keepAlive: true)
Clock familyClock(Ref ref) => const SystemClock();

/// Dữ liệu gia đình (nếp nhà, quy ước riêng, ngày mất), phát lại mỗi lần đổi.
// keepAlive: dịch vụ nền (8.4) đọc lịch bằng ref.read(...future), không listen.
@Riverpod(keepAlive: true)
Stream<FamilySnapshot> familyRulesSnapshot(Ref ref) =>
    ref.watch(familyReaderProvider).watch();

typedef FamilyRuleNeed = ({String personId, NeedsFamilyRule need});

typedef FamilySchedule = ({
  List<GioOccurrence> gio,
  List<FamilyRuleNeed> needs,
  List<HolidayOccurrence> holidays,
  List<PlannedReminder> reminders,
});

/// Lịch giỗ, lễ tết và nhắc theo nếp nhà; tự tính lại khi dữ liệu gia đình đổi.
@Riverpod(keepAlive: true)
Future<FamilySchedule> familySchedule(Ref ref) async {
  // Riverpod 3 tạm dừng provider không có listener (kể cả keepAlive): chờ
  // .future của stream sẽ treo khi chỉ ref.read. Nên watch stream chỉ để tính
  // lại khi dữ liệu đổi, còn dữ liệu lấy từ snapshot() hiện tại của kho.
  ref.watch(familyRulesSnapshotProvider);
  final snapshot = ref.watch(familyReaderProvider).snapshot();
  final clock = ref.watch(familyClockProvider);
  final rules = snapshot.familyRules;
  final now = clock.nowUtc().add(const Duration(hours: 7));
  // toLunar ném RangeError ngoài 1900–2100 (ADR-006); chặn như gioSchedule.
  if (now.year < 1900 || now.year > 2100) {
    return (
      gio: <GioOccurrence>[],
      needs: <FamilyRuleNeed>[],
      holidays: <HolidayOccurrence>[],
      reminders: <PlannedReminder>[],
    );
  }
  final today = SolarDate(now.year, now.month, now.day);
  final year = toLunar(today, CalendarTz.utc7).year;
  final persons = {for (final p in snapshot.persons) p.id: p};

  final gio = <GioOccurrence>[];
  final needs = <FamilyRuleNeed>[];
  for (final d in snapshot.deathDates) {
    final p = persons[d.personId];
    if (p == null) continue;
    switch (gioSchedule(p, d, rules, clock: clock)) {
      case GioScheduled(:final occurrences):
        gio.addAll(occurrences);
      case final NeedsFamilyRule need:
        needs.add((personId: p.id, need: need));
    }
  }
  final hs = [...holidays(year, rules), ...holidays(year + 1, rules)];
  return (
    gio: gio,
    needs: needs,
    holidays: hs,
    reminders: planReminders(gio, hs, from: today, rules: rules),
  );
}

// Hàng đợi updateRules theo từng kho (sống qua các instance controller).
final _updateQueue = Expando<Future<void>>();

/// Ghi nếp nhà và quy ước riêng của màn Nếp nhà.
@riverpod
class FamilyRulesController extends _$FamilyRulesController {
  @override
  void build() {}

  FamilyRulesRepository get _repo => ref.read(familyRulesRepositoryProvider);

  Future<Result<void>> saveRules(FamilyRules r) => _repo.saveRules(r);

  /// Đọc nếp nhà mới nhất từ kho rồi ghi [change] lên đó, để không ghi đè
  /// thay đổi khác đã lưu sau lần dựng màn hình (lost update). Các lần gọi
  /// trên cùng kho chạy nối tiếp: hai cập nhật chồng lấn không đọc cùng bản cũ.
  Future<Result<void>> updateRules(
    FamilyRules Function(FamilyRules current) change,
  ) {
    final repo = _repo;
    final run = (_updateQueue[repo] ?? Future<void>.value()).then<Result<void>>(
      (_) async => switch (await repo.rules()) {
        Ok(:final value) => repo.saveRules(change(value)),
        Err(:final failure) => Err<void>(failure),
      },
    );
    _updateQueue[repo] = run.then<void>((_) {}, onError: (_) {});
    return run;
  }

  /// [id] null → quy ước mới. Tiêu đề rỗng sau trim → `Err`, không ghi.
  Future<Result<void>> saveCustomRule({
    String? id,
    required String householdId,
    required String title,
    required String body,
  }) async {
    final t = title.trim();
    if (t.isEmpty) return const Err(Unknown('tieu-de-rong'));
    return _repo.saveCustomRule(
      CustomRule(
        id: id ?? const Uuid().v4(),
        householdId: householdId,
        title: t,
        body: body.trim(),
      ),
    );
  }

  Future<Result<void>> deleteCustomRule(String id) =>
      _repo.deleteCustomRule(id);
}
