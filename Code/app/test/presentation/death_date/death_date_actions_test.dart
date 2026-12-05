// Story 2.8, review PR #67 (người mẫu đang "Ước lượng"): lỗi ở bước lưu nào cũng không để lại ngày "đã xác nhận" thiếu nguồn.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/app/dependency_injection/death_date_providers.dart';
import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/data/repositories/store_death_date_repository.dart';
import 'package:nepnha/domain/repositories/death_date_repository.dart';
import 'package:nepnha/features/family_rules/controller/family_rules_controller.dart';
import 'package:nepnha/presentation/death_date/controller/death_date_controller.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import '../../features/today/today_harness.dart';

final class _Flaky implements DeathDateRepository {
  _Flaky(this.inner);

  final DeathDateRepository inner;
  bool failSave = false, failSaveSource = false, failDeleteSource = false;
  static const _boom = Err<void>(Unknown('hỏng'));

  @override
  Future<Result<void>> save(DeathDate d) async =>
      failSave ? _boom : inner.save(d);

  @override
  Future<Result<void>> saveSource(DateSource s) async =>
      failSaveSource ? _boom : inner.saveSource(s);

  @override
  Future<Result<void>> deleteSource(String id) async =>
      failDeleteSource ? _boom : inner.deleteSource(id);

  @override
  Future<Result<DeathDate?>> byPerson(String personId) =>
      inner.byPerson(personId);

  @override
  Stream<DeathDate?> watchByPerson(String personId) =>
      inner.watchByPerson(personId);

  @override
  Stream<List<DeathDate>> watchAll() => inner.watchAll();

  @override
  Future<Result<void>> delete(String personId) => inner.delete(personId);

  @override
  Stream<List<DateSource>> watchSources(String personId) =>
      inner.watchSources(personId);
}

void main() {
  late ProviderContainer c;
  late _Flaky repo;

  setUp(() {
    c = ProviderContainer(
      overrides: [
        storeOverride(sampleFamily()),
        familyClockProvider.overrideWithValue(defaultClock()),
        deathDateRepositoryProvider.overrideWith(
          (ref) => repo = _Flaky(
            StoreDeathDateRepository(ref.watch(familyStoreProvider)),
          ),
        ),
      ],
    );
    c.read(deathDateRepositoryProvider);
  });
  tearDown(() => c.dispose());

  FamilySnapshot snap() => c.read(familyRepositoryProvider).snapshot();
  DeathDate? date() =>
      snap().deathDates.where((d) => d.personId == locId).firstOrNull;
  List<DateSource> sources() =>
      snap().dateSources.where((s) => s.personId == locId).toList();

  Future<Result<DateStatus>> confirm() => c
      .read(deathDateActionsProvider)
      .save(
        personId: locId,
        input: DeathInput.lunar,
        outcome: const ConversionOutcome([
          ConversionOption(CalendarTz.utc7, LunarDate(1980, 3, 5)),
        ], verified: true),
        day: 5,
        month: 3,
        year: 1980,
        source: DateSourceKind.tombstone,
      );

  test('Lưu được: ngày đã xác nhận kèm nguồn', () async {
    expect(await confirm(), const Ok(DateStatus.confirmed));
    expect(date()!.status, DateStatus.confirmed);
    expect(sources().map((s) => s.kind), contains(DateSourceKind.tombstone));
  });

  test('Ghi nguồn lỗi: ngày không đổi, không thành đã xác nhận', () async {
    final (d0, s0) = (date(), sources());
    repo.failSaveSource = true;
    expect(await confirm(), isA<Err<DateStatus>>());
    expect(date(), d0);
    expect(date()!.status, isNot(DateStatus.confirmed));
    expect(sources(), s0);
  });

  test('Ghi ngày lỗi: nguồn vừa ghi được gỡ lại', () async {
    final (d0, s0) = (date(), sources());
    repo.failSave = true;
    expect(await confirm(), const Err<DateStatus>(Unknown('hỏng')));
    expect(date(), d0);
    expect(sources(), s0);
  });

  test('Ghi ngày lỗi và gỡ nguồn cũng lỗi: báo kèm mã nguồn thừa', () async {
    final before = date();
    repo
      ..failSave = true
      ..failDeleteSource = true;
    final r = await confirm();
    expect(date(), before);
    final cause =
        ((r as Err).failure as Unknown).cause!
            as ({
              NepNhaFailure save,
              String orphanSource,
              NepNhaFailure cleanup,
            });
    expect(cause.save, const Unknown('hỏng'));
    expect(cause.cleanup, const Unknown('hỏng'));
    expect(sources().map((s) => s.id), contains(cause.orphanSource));
  });
}
