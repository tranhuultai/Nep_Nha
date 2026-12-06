import 'package:nepnha/services/restore_grace.dart';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/app/dependency_injection/bootstrap.dart';
import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/data/models/family_state.dart';
import 'package:nepnha/data/stores/family_store.dart';
import 'package:nepnha/data/stores/in_memory_family_store.dart';
import 'package:nepnha/data/stores/restore_grace.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import '../../data/fake_media_storage.dart';

final _t0 = DateTime.utc(2026, 12, 6, 10);
const _keptPath = 'media/ghi-am-con-tham-chieu.m4a';
const _orphanPath = 'media/ghi-am-mo-coi.m4a';
const _recId = '10000000-0000-4000-8000-0000000000a1';

FamilySnapshot _family() => sampleFamily().copyWith(
  recordings: [
    Recording(
      id: _recId,
      tellerId: hoaId,
      subjectId: khangId,
      filePath: _keptPath,
      consentRecorded: true,
      durationSeconds: 30,
      createdAt: DateTime.utc(2026, 12, 1),
    ),
  ],
);

/// Grace mà `active` ném (đọc lỗi).
final class _ThrowingActive implements RestoreGrace {
  int clears = 0;
  @override
  Future<void> start(DateTime now) async {}
  @override
  Future<bool> active(DateTime now) async => throw StateError('doc-loi');
  @override
  Future<void> clear() async => clears++;
}

/// Grace luôn hết hạn nhưng `clear` ném.
final class _ClearThrows implements RestoreGrace {
  @override
  Future<void> start(DateTime now) async {}
  @override
  Future<bool> active(DateTime now) async => false;
  @override
  Future<void> clear() async => throw StateError('clear-loi');
}

/// Ghi lại số lần gọi, bọc [InMemoryRestoreGrace].
final class _Spy implements RestoreGrace {
  final inner = InMemoryRestoreGrace();
  int clears = 0;
  int actives = 0;
  @override
  Future<void> start(DateTime now) => inner.start(now);
  @override
  Future<bool> active(DateTime now) {
    actives++;
    return inner.active(now);
  }

  @override
  Future<void> clear() {
    clears++;
    return inner.clear();
  }
}

void main() {
  group('cleanUpMediaUnlessGrace (đơn vị, kho bộ nhớ)', () {
    late InMemoryFamilyStore store;
    late FakeMediaStorage media;
    late String kept;
    late String orphanA;
    late String orphanB;

    setUp(() async {
      media = FakeMediaStorage();
      Future<String> save(int b, String ext) async =>
          (await media.saveBytes([b, b + 1], extension: ext) as Ok<String>).value;
      kept = await save(1, 'm4a');
      orphanA = await save(10, 'm4a');
      orphanB = await save(20, 'jpg');
      final s = _family();
      store = InMemoryFamilyStore(
        initial: s.copyWith(
          recordings: [s.recordings.single.copyWith(filePath: kept)],
        ),
      );
      addTearDown(store.dispose);
    });

    List<String> all() => media.inner.files.keys.toList();

    Future<void> run(RestoreGrace g, DateTime now) => cleanUpMediaUnlessGrace(
      store: store,
      media: media,
      candidates: all(),
      isProtected: () => g.active(now),
    );

    test('AC#d trong ân hạn: KHÔNG xóa gì, không gọi delete, không clear marker', () async {
      final g = _Spy();
      await g.start(_t0);
      await run(g, _t0.add(const Duration(days: 1)));
      expect(media.deleteCalls, isEmpty);
      expect(media.inner.files.keys, containsAll([kept, orphanA, orphanB]));
      expect(g.clears, 0, reason: 'còn ân hạn thì giữ marker');
      expect(await g.inner.active(_t0.add(const Duration(days: 1))), isTrue);
    });

    test('Ngày 30 và 31 vẫn giữ tệp và marker', () async {
      final g = _Spy();
      await g.start(_t0);
      for (final day in [30, 31]) {
        await run(g, _t0.add(Duration(days: day)));
        expect(media.deleteCalls, isEmpty);
        expect(media.inner.files.keys, containsAll([kept, orphanA, orphanB]));
        expect(g.clears, 0);
      }
    });

    test('AC#d chưa từng khôi phục (không marker): cleanup chạy như cũ', () async {
      final g = _Spy();
      await run(g, _t0);
      expect(media.deleteCalls.toSet(), {orphanA, orphanB});
      expect(media.inner.files.keys, contains(kept));
    });

    test('AC#d đọc ân hạn LỖI (active ném) → bỏ qua dọn, không ném, tệp còn nguyên', () async {
      final g = _ThrowingActive();
      await run(g, _t0.add(const Duration(days: 100)));
      expect(media.deleteCalls, isEmpty);
      expect(media.inner.files.keys, containsAll([kept, orphanA, orphanB]));
    });

    test('AC#d clear ném sau khi dọn xong → hàm không ném (bootstrap không được hỏng)', () async {
      await run(_ClearThrows(), _t0);
      expect(media.deleteCalls.toSet(), {orphanA, orphanB});
    });

    test('AC#d xóa tệp lỗi giữa chừng (chưa khôi phục): không ném, DB nguyên vẹn, tệp được tham chiếu còn', () async {
      media.failOn.add(orphanA);
      media.throwOn.add(orphanB);
      final before = store.snapshot;
      final g = InMemoryRestoreGrace();
      await run(g, _t0.add(const Duration(days: 31)));
      expect(store.snapshot, before, reason: 'lỗi xóa tệp không đụng DB');
      expect(media.inner.files.keys, containsAll([kept, orphanA, orphanB]));
      expect(media.deleteCalls.toSet(), containsAll([orphanA, orphanB]));
    });

    test('AC#d lần mở sau chưa khôi phục nhưng xóa lỗi trước đó: thử lại và dọn được', () async {
      media.failOn.add(orphanA);
      final g = InMemoryRestoreGrace();
      await run(g, _t0.add(const Duration(days: 31)));
      expect(media.inner.files.keys, contains(orphanA));
      media.failOn.clear();
      await run(g, _t0.add(const Duration(days: 32)));
      expect(media.inner.files.keys, isNot(contains(orphanA)),
          reason: 'không được "kẹt": cleanup tiếp theo vẫn dọn nốt');
    });
  });

  group('bootstrap thật trên đĩa + FileRestoreGrace', () {
    late Directory dir;
    final containers = <ProviderContainer>[];
    final stores = <FamilyStore>[];

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('Nếp Nhà grace bootstrap ');
      Directory('${dir.path}/media').createSync();
      File('${dir.path}/$_keptPath').writeAsBytesSync([1, 2, 3]);
      File('${dir.path}/$_orphanPath').writeAsBytesSync([9, 9, 9]);
    });

    tearDown(() async {
      for (final c in containers) {
        c.dispose();
      }
      for (final s in stores) {
        await s.dispose();
      }
      containers.clear();
      stores.clear();
      try {
        await dir.delete(recursive: true);
      } on FileSystemException {
        // Windows có thể còn giữ tệp một lúc.
      }
    });

    File orphan() => File('${dir.path}/$_orphanPath');
    File kept() => File('${dir.path}/$_keptPath');
    File marker() => File('${dir.path}${Platform.pathSeparator}restore-grace.txt');

    Future<ProviderContainer> boot({RestoreGrace? grace, DateTime Function()? now}) async {
      final result = grace == null && now == null
          ? await bootstrap(
              dataDirectory: dir,
              newUuid: () => '08476c27-1a7f-43a9-beeb-40a98dba50f4',
              demoSeed: FamilyState(_family(), const []),
            )
          : await bootstrap(
              dataDirectory: dir,
              newUuid: () => '08476c27-1a7f-43a9-beeb-40a98dba50f4',
              demoSeed: FamilyState(_family(), const []),
              restoreGrace: grace,
              now: now,
            );
      expect(result, isA<Ok<List<Override>>>(), reason: '$result');
      final c = ProviderContainer(overrides: (result as Ok<List<Override>>).value);
      containers.add(c);
      stores.add(c.read(familyStoreProvider));
      return c;
    }

    Future<void> closeApp() async {
      for (final c in containers) {
        c.dispose();
      }
      for (final s in stores) {
        await s.dispose();
      }
      containers.clear();
      stores.clear();
    }

    test('AC#d marker còn hạn: mở app KHÔNG xóa tệp mồ côi; marker còn', () async {
      final g = FileRestoreGrace(dir.path);
      await g.start(_t0);
      await boot(grace: g, now: () => _t0.add(const Duration(days: 2)));
      expect(orphan().existsSync(), isTrue);
      expect(kept().existsSync(), isTrue);
      expect(marker().existsSync(), isTrue);
    });

    test('AC#d "đóng app giữa chừng": marker đã ghi, DB chưa đổi → lần mở sau vẫn bỏ qua dọn, lặp lại nhiều lần', () async {
      await FileRestoreGrace(dir.path).start(_t0);
      for (var day = 1; day <= 3; day++) {
        await boot(
          grace: FileRestoreGrace(dir.path),
          now: () => _t0.add(Duration(days: day)),
        );
        await closeApp();
        expect(orphan().existsSync(), isTrue, reason: 'ngày $day');
      }
    });

    test('AC#d marker cũ quá 30 ngày: giữ tệp và marker qua khởi động lại', () async {
      final g = FileRestoreGrace(dir.path);
      marker().writeAsStringSync(_t0.toIso8601String());
      await boot(grace: g, now: () => _t0.add(const Duration(days: 31)));
      expect(orphan().existsSync(), isTrue);
      expect(kept().existsSync(), isTrue);
      expect(marker().existsSync(), isTrue);
    });

    test('AC#d marker hỏng → coi là ân hạn: không xóa', () async {
      marker().writeAsStringSync('hong \u0000');
      await boot(grace: FileRestoreGrace(dir.path), now: () => _t0.add(const Duration(days: 999)));
      expect(orphan().existsSync(), isTrue);
    });

    test('AC#d mặc định (không truyền restoreGrace): bootstrap dùng marker trong chính thư mục dữ liệu', () async {
      await FileRestoreGrace(dir.path).start(DateTime.now());
      await boot();
      expect(orphan().existsSync(), isTrue, reason: 'marker thật trong dataDirectory phải được tôn trọng');
    });

    test('AC#d không có marker: hành vi cũ giữ nguyên (mồ côi bị dọn)', () async {
      await boot(grace: FileRestoreGrace(dir.path), now: () => _t0);
      expect(orphan().existsSync(), isFalse);
      expect(kept().existsSync(), isTrue);
    });

    test('AC#d restoreGraceProvider của container bootstrap = FileRestoreGrace trên dataDirectory (marker bền)', () async {
      final c = await boot(grace: FileRestoreGrace(dir.path), now: () => _t0);
      final g = c.read(restoreGraceProvider);
      expect(g, isA<FileRestoreGrace>());
      await g.start(DateTime.now());
      expect(marker().existsSync(), isTrue, reason: 'marker ghi vào <dataDirectory>/restore-grace.txt');
    });
  });
}
