import 'package:nepnha/app/dependency_injection/death_date_providers.dart';
import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/features/family_rules/controller/family_rules_controller.dart'
    show familyClockProvider;
import 'package:nepnha_core/nepnha_core.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:uuid/uuid.dart';

part 'death_date_controller.g.dart';

/// Cách nhập ngày mất (2.8 AC1).
enum DeathInput { solar, lunar, year }

/// Lỗi nhập, để màn hình nêu lý do (TC09). Không lưu khi có lỗi.
enum DeathInputProblem {
  missing,
  solarMonth,
  solarDay,
  lunarMonth,
  lunarDay,
  lunarDayNotInMonth,
  leapMonthNotInYear,
  outOfRange,
}

/// Kết quả kiểm và đổi ngày: đúng một trong [outcome], [problem] khác null.
final class DeathDateCheck {
  const DeathDateCheck.ok(ConversionOutcome this.outcome) : problem = null;
  const DeathDateCheck.bad(DeathInputProblem this.problem) : outcome = null;

  final ConversionOutcome? outcome;
  final DeathInputProblem? problem;
}

/// Ngày nằm trong 1968–1975 thì cần hỏi nơi mất (2.8 AC1, Bảng 2.3).
bool needsRegion(DeathInput input, int? year) =>
    input != DeathInput.year && year != null && year >= 1968 && year <= 1975;

/// Kiểm và đổi ngày bằng lõi (thuần, không ném).
DeathDateCheck checkDeathDate({
  required DeathInput input,
  int? day,
  int? month,
  int? year,
  bool leap = false,
  Region? region,
}) {
  if (year == null ||
      (input != DeathInput.year && (day == null || month == null))) {
    return const DeathDateCheck.bad(DeathInputProblem.missing);
  }
  if (input == DeathInput.year) {
    if (year < 1800 || year > 2100) {
      return const DeathDateCheck.bad(DeathInputProblem.outOfRange);
    }
    return DeathDateCheck.ok(
      (convertDeathDate(year: year) as Ok<ConversionOutcome>).value,
    );
  }
  if (input == DeathInput.solar) {
    if (month! < 1 || month > 12) {
      return const DeathDateCheck.bad(DeathInputProblem.solarMonth);
    }
    if (day! < 1 || day > DateTime.utc(year, month + 1, 0).day) {
      return const DeathDateCheck.bad(DeathInputProblem.solarDay);
    }
  } else {
    if (month! < 1 || month > 12) {
      return const DeathDateCheck.bad(DeathInputProblem.lunarMonth);
    }
    if (day! < 1 || day > 30) {
      return const DeathDateCheck.bad(DeathInputProblem.lunarDay);
    }
  }
  final r = input == DeathInput.solar
      ? convertDeathDate(solar: SolarDate(year, month, day), region: region)
      : convertDeathDate(
          lunar: LunarDate(year, month, day, isLeap: leap),
          region: region,
        );
  return switch (r) {
    Ok(:final value) => DeathDateCheck.ok(value),
    Err(failure: InvalidLunarDate(:final reason)) => DeathDateCheck.bad(
      switch (reason) {
        InvalidLunarDateReason.dayNotInMonth =>
          DeathInputProblem.lunarDayNotInMonth,
        InvalidLunarDateReason.leapMonthNotInYear =>
          DeathInputProblem.leapMonthNotInYear,
        InvalidLunarDateReason.outOfSupportedRange =>
          DeathInputProblem.outOfRange,
      },
    ),
    Err() => const DeathDateCheck.bad(DeathInputProblem.outOfRange),
  };
}

/// Trạng thái sẽ lưu (Hình 3.4): chỉ năm → Ước lượng; chưa chọn phương án hoặc
/// chưa có nguồn → Cần xác nhận; có dị bản → Có dị bản; đủ → Đã xác nhận.
/// [sourceOnFile]: đã ghi nguồn cho đúng ngày này từ lần lưu trước.
DateStatus statusFor({
  required ConversionOutcome outcome,
  ConversionOption? chosen,
  DateSourceKind? source,
  bool sourceOnFile = false,
  bool variant = false,
}) {
  if (outcome.estimated) return DateStatus.estimated;
  final pick =
      chosen ?? (outcome.options.length == 1 ? outcome.options.first : null);
  if (pick == null) return DateStatus.needsConfirmation;
  if (variant) return DateStatus.variant;
  return source == null && !sourceOnFile
      ? DateStatus.needsConfirmation
      : DateStatus.confirmed;
}

/// Gia phả hiện tại cho màn ngày mất.
@riverpod
Stream<FamilySnapshot> deathDateFamily(Ref ref) =>
    ref.watch(familyReaderProvider).watch();

/// Nguồn ngày mất đã ghi của một người.
@riverpod
Stream<List<DateSource>> deathDateSources(Ref ref, String personId) =>
    ref.watch(deathDateRepositoryProvider).watchSources(personId);

@Riverpod(keepAlive: true)
DeathDateActions deathDateActions(Ref ref) => DeathDateActions(ref);

class DeathDateActions {
  DeathDateActions(this._ref);

  final Ref _ref;
  static const _uuid = Uuid();

  /// Lưu ngày mất và nguồn (nếu có). Lỗi trả `Result`, không ném (ADR-006).
  Future<Result<DateStatus>> save({
    required String personId,
    required DeathInput input,
    required ConversionOutcome outcome,
    int? day,
    int? month,
    required int year,
    bool leap = false,
    Region? region,
    ConversionOption? chosen,
    DateSourceKind? source,
    bool sourceOnFile = false,
    String? note,
    String? confirmerId,
    bool variant = false,
    String? keepConfirmedBy,
    DateTime? keepConfirmedAt,
  }) async {
    final status = statusFor(
      outcome: outcome,
      chosen: chosen,
      source: source,
      sourceOnFile: sourceOnFile,
      variant: variant,
    );
    final pick =
        chosen ?? (outcome.options.length == 1 ? outcome.options.first : null);
    final solar = input == DeathInput.solar
        ? SolarDate(year, month!, day!)
        : pick == null
        ? null
        : switch (toSolar(pick.lunarDate, pick.tz)) {
            Ok(:final value) => value,
            Err() => null,
          };
    final confirmed = status == DateStatus.confirmed;
    // Lưu lại ngày Đã xác nhận chưa sửa: giữ người và lúc xác nhận cũ.
    final keep = confirmed && keepConfirmedAt != null;
    final d = DeathDate(
      personId: personId,
      solarDate: input == DeathInput.year ? null : solar,
      lunarDate: input == DeathInput.lunar
          ? LunarDate(year, month!, day!, isLeap: leap)
          : pick?.lunarDate,
      estimatedYear: input == DeathInput.year ? year : null,
      region: region,
      calendarTz: pick?.tz,
      status: status,
      verified: outcome.verified,
      confirmedBy: keep ? keepConfirmedBy : (confirmed ? confirmerId : null),
      confirmedAt: keep
          ? keepConfirmedAt
          : (confirmed ? _ref.read(familyClockProvider).nowUtc() : null),
    );
    final repo = _ref.read(deathDateRepositoryProvider);
    // Nguồn ghi trước ngày: lỗi ở bước nào cũng không để lại ngày "đã xác nhận" thiếu nguồn.
    String? sourceId;
    if (source != null) {
      final n = note?.trim();
      sourceId = _uuid.v4();
      final s = await repo.saveSource(
        DateSource(
          id: sourceId,
          personId: personId,
          kind: source,
          note: n == null || n.isEmpty ? null : n,
        ),
      );
      if (s case Err(:final failure)) return Err(failure);
    }
    final saved = await repo.save(d);
    if (saved case Err(:final failure)) {
      if (sourceId == null) return Err(failure);
      return switch (await repo.deleteSource(sourceId)) {
        Ok() => Err(failure),
        Err(failure: final cleanup) => Err(
          Unknown((save: failure, orphanSource: sourceId, cleanup: cleanup)),
        ),
      };
    }
    return Ok(status);
  }
}
