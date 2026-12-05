// PKG-D1 checkpoint 1 · Story 1.3 AC#2 (CRUD + stream phát giá trị mới) cho DeathDateRepository
// (death_date + date_source). Viết từ AC + hợp đồng PKG-D1.cp1 trước khi có mã sản phẩm (RED).
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/app/dependency_injection/death_date_providers.dart';
import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import 'data_test_helpers.dart';

void main() {
  final sample = sampleFamily();
  DeathDate sampleDeath(String personId) =>
      sample.deathDates.singleWhere((d) => d.personId == personId);

  group('AC#2 ngày mất', () {
    test('AC#2 byPerson trả ngày mất của người; người chưa có → Ok(null)', () async {
      final repo = makeContainer().read(deathDateRepositoryProvider);

      expect(okValue(await repo.byPerson(khangId)), equals(sampleDeath(khangId)));
      expect(okValue(await repo.byPerson(minhId)), isNull);
    });

    test('AC#2 watchAll phát danh sách hiện tại ngay khi nghe', () async {
      final repo = makeContainer().read(deathDateRepositoryProvider);
      final rec = Recorder(repo.watchAll());
      await flush();

      expect(rec.values, equals([sample.deathDates]));
    });

    test('AC#2 save() ngày mất mới → Ok, watchByPerson phát null rồi giá trị mới', () async {
      final repo = makeContainer().read(deathDateRepositoryProvider);
      final rec = Recorder(repo.watchByPerson(hoaId));
      await flush();
      expect(rec.values, equals(<DeathDate?>[null]));

      final d = DeathDate(
        personId: hoaId,
        lunarDate: const LunarDate(2025, 3, 8),
        region: Region.north,
        calendarTz: CalendarTz.utc7,
        status: DateStatus.confirmed,
        verified: true,
        confirmedBy: minhId,
        confirmedAt: DateTime.utc(2026, 12, 1, 1),
      );
      expect(await repo.save(d), isA<Ok<void>>());
      await flush();

      expect(rec.values, equals([null, d]));
      expect(okValue(await repo.byPerson(hoaId)), equals(d));
    });

    test('AC#2 save() người đã có ngày mất → thay bản ghi (upsert theo personId), watchAll phát mới', () async {
      final container = makeContainer();
      final repo = container.read(deathDateRepositoryProvider);
      final rec = Recorder(repo.watchAll());
      await flush();
      final updated = sampleDeath(phucId).copyWith(status: DateStatus.confirmed);

      okValue(await repo.save(updated));
      await flush();

      expect(rec.values, hasLength(2));
      expect(rec.values.last, hasLength(sample.deathDates.length));
      expect(rec.values.last.where((d) => d.personId == phucId).single, equals(updated));
      expect(container.read(familyRepositoryProvider).snapshot().deathDates, equals(rec.values.last));
    });

    test('AC#3 save() với personId không tồn tại → Err(Unknown), dữ liệu cũ nguyên', () async {
      final container = makeContainer();
      final repo = container.read(deathDateRepositoryProvider);

      final result = await repo.save(const DeathDate(personId: missingId, estimatedYear: 1990));

      expect(result, isErrUnknown());
      expect(okValue(await repo.byPerson(missingId)), isNull);
      expect(container.read(familyRepositoryProvider).snapshot(), equals(sampleFamily()));
    });

    test('AC#2 delete(personId) xóa ngày mất, watchByPerson phát null', () async {
      final repo = makeContainer().read(deathDateRepositoryProvider);
      final rec = Recorder(repo.watchByPerson(locId));
      await flush();

      expect(await repo.delete(locId), isA<Ok<void>>());
      await flush();

      expect(rec.values, equals([sampleDeath(locId), null]));
      expect(okValue(await repo.byPerson(locId)), isNull);
    });
  });

  group('AC#2 nguồn ngày mất', () {
    test('AC#2 watchSources phát các nguồn của đúng người, giữ thứ tự', () async {
      final repo = makeContainer().read(deathDateRepositoryProvider);
      final rec = Recorder(repo.watchSources(dinhId));
      await flush();

      expect(rec.values, equals([sample.dateSources.where((s) => s.personId == dinhId).toList()]));
    });

    test('AC#2 saveSource thêm nguồn → watchSources phát danh sách mới', () async {
      final repo = makeContainer().read(deathDateRepositoryProvider);
      final rec = Recorder(repo.watchSources(maiId));
      await flush();
      const src = DateSource(
        id: newPerson2Id,
        personId: maiId,
        kind: DateSourceKind.tombstone,
        note: 'Bia mộ (mẫu thử)',
      );

      expect(await repo.saveSource(src), isA<Ok<void>>());
      await flush();

      final before = sample.dateSources.where((s) => s.personId == maiId).toList();
      expect(rec.values, equals([before, [...before, src]]));
    });

    test('AC#3 saveSource với personId không tồn tại → Err(Unknown), không lưu', () async {
      final container = makeContainer();
      final repo = container.read(deathDateRepositoryProvider);

      final result = await repo.saveSource(
        const DateSource(id: newPerson2Id, personId: missingId, kind: DateSourceKind.oral),
      );

      expect(result, isErrUnknown());
      expect(container.read(familyRepositoryProvider).snapshot().dateSources, equals(sample.dateSources));
    });

    test('AC#2 deleteSource xóa đúng nguồn', () async {
      final container = makeContainer();
      final repo = container.read(deathDateRepositoryProvider);
      final target = sample.dateSources[1];

      expect(await repo.deleteSource(target.id), isA<Ok<void>>());

      expect(
        container.read(familyRepositoryProvider).snapshot().dateSources,
        equals(sample.dateSources.where((s) => s.id != target.id).toList()),
      );
    });
  });
}
