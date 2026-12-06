// Story 9.1: sao lưu, khôi phục qua Firestore (TC03, TC04).
import 'dart:async';
import 'dart:convert';
import 'dart:io' show gzip;
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/services/backup_service.dart';
import 'package:nepnha/services/nepnha_archive_service.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import '../support/fake_auth.dart';
import '../support/fake_backup_store.dart';

/// Chuỗi khó nén để bản sao lưu vượt 900 KiB.
final _rnd = Random(42);
String _noise() => base64.encode(List.generate(400, (_) => _rnd.nextInt(256)));

void main() {
  late FakeBackupStore store;
  late FakeAuthService auth;
  var clock = DateTime.utc(2026, 12, 5, 8);

  BackupService service() => BackupService(
    store,
    auth,
    now: () => clock = clock.add(const Duration(minutes: 1)),
  );

  setUp(() {
    store = FakeBackupStore();
    auth = FakeAuthService.signedIn();
  });

  test('L4 malformed scalar pending does not block account data deletion', () async {
    store.docs['users/u1'] = <String, Object>{'pending': 'invalid'};
    store.seedChunk('u1', 's2', 0);
    expect(await service().deleteAllBackups('u1'), isA<Ok<void>>());
    expect(store.under('u1'), isEmpty);
  });

  test('permission denied is not a network error', () async {
    store = _PermissionDeniedStore();
    final svc = service();
    for (final result in [
      await svc.list(),
      await svc.backup(sampleFamily()),
      await svc.deleteAllBackups('u1'),
    ]) {
      expect((result as Err).failure,
          isA<Unknown>().having((e) => e.cause, 'cause', 'firestore-permission-denied'));
    }
  });

  test('AC1 chưa xác minh email thì không sao lưu', () async {
    auth = FakeAuthService.signedIn(verified: false);
    expect(
      (await service().backup(sampleFamily())) as Err,
      isA<Err>().having((e) => e.failure, 'failure', isA<EmailNotVerified>()),
    );
    expect(store.docs, isEmpty);
  });

  test('AC1 không có mạng thì báo NetworkUnavailable', () async {
    store.offline = true;
    final r = await service().backup(sampleFamily());
    expect((r as Err).failure, isA<NetworkUnavailable>());
  });

  test('AC2 TC03 sao lưu rồi khôi phục được đúng dữ liệu', () async {
    final s = sampleFamily();
    final info = (await service().backup(s) as Ok<BackupInfo>).value;
    expect(info.chunkCount, 1);
    expect(info.schemaVersion, NepnhaArchiveService.schemaVersion);
    expect(store.docs['users/u1/backups/${info.id}'], info.toMap());
    expect(store.docs['users/u1'], containsPair('displayName', 'Trần Văn An'));

    // "Máy B": dịch vụ mới, cùng tài khoản, đọc từ máy chủ.
    final list = (await service().list() as Ok<List<BackupInfo>>).value;
    expect(list.map((b) => b.id), [info.id]);
    final back = await service().restore(list.single);
    expect((back as Ok<FamilySnapshot>).value, s);
  });

  test('AC2 dữ liệu lớn chia nhiều phần, mỗi phần < 900 KiB', () async {
    final s = sampleFamily();
    final big = s.copyWith(
      persons: [
        ...s.persons,
        for (var i = 0; i < 4000; i++)
          Person(
            id: 'p$i',
            fullName: 'Người ${base64.encode(sha256.convert([i]).bytes)}',
            gender: Gender.male,
            biography: _noise(),
          ),
      ],
    );
    final info = (await service().backup(big) as Ok<BackupInfo>).value;
    expect(info.chunkCount, greaterThan(1));
    for (var i = 0; i < info.chunkCount; i++) {
      final c =
          store.docs['users/u1/backups/${info.id}/chunks/$i'] as Uint8List;
      expect(c.length, lessThan(900 * 1024));
    }
    expect((await service().restore(info) as Ok<FamilySnapshot>).value, big);
  });

  test('AC2 giữ 2 bản mới nhất, xóa bản cũ nhất cùng các phần', () async {
    final ids = <String>[];
    for (var i = 0; i < 3; i++) {
      ids.add(
        (await service().backup(sampleFamily()) as Ok<BackupInfo>).value.id,
      );
    }
    final left = (await service().list() as Ok<List<BackupInfo>>).value;
    expect(left.map((b) => b.id), [ids[2], ids[1]]);
    expect(store.docs.keys.where((k) => k.contains(ids[0])), isEmpty);
  });

  test(
    'AC3 TC04 mất mạng giữa lúc ghi: không có mô tả, bản trước vẫn khôi phục',
    () async {
      final s = sampleFamily();
      final first = (await service().backup(s) as Ok<BackupInfo>).value;

      store.failAfterChunks =
          1; // phần đầu của bản sau đã ghi xong, phần thứ hai thì mất mạng
      final changed = s.copyWith(persons: s.persons.skip(1).toList());
      final big = changed.copyWith(
        persons: [
          ...changed.persons,
          for (var i = 0; i < 4000; i++)
            Person(
              id: 'q$i',
              fullName: 'Q$i',
              gender: Gender.female,
              biography: _noise(),
            ),
        ],
      );
      final r = await service().backup(big);
      expect((r as Err).failure, isA<NetworkUnavailable>());

      store.offline = false;
      store.failAfterChunks = null;
      final list = (await service().list() as Ok<List<BackupInfo>>).value;
      expect(list.map((b) => b.id), [first.id], reason: 'bản dở không hiện');
      expect(
        (await service().restore(list.single) as Ok<FamilySnapshot>).value,
        s,
      );

      // Lần sao lưu sau dọn phần dở dang.
      await service().backup(s);
      expect(await store.pending('u1'), isEmpty);
      expect(
        store.docs.keys
            .where(
              (k) =>
                  k.contains('/chunks/') &&
                  list.every((b) => !k.contains(b.id)),
            )
            .length,
        1,
        reason: 'chỉ còn phần của bản mới (bản đầu vẫn giữ)',
      );
    },
  );

  test('AC4 phần bị sửa thì sha256 sai, báo BackupIncomplete', () async {
    final info =
        (await service().backup(sampleFamily()) as Ok<BackupInfo>).value;
    final key = 'users/u1/backups/${info.id}/chunks/0';
    final bad = Uint8List.fromList(store.docs[key] as Uint8List)..[20] ^= 1;
    store.docs[key] = bad;
    expect(
      ((await service().restore(info)) as Err).failure,
      isA<BackupIncomplete>(),
    );
  });

  test('AC4 thiếu phần thì báo BackupIncomplete', () async {
    final info =
        (await service().backup(sampleFamily()) as Ok<BackupInfo>).value;
    store.docs.remove('users/u1/backups/${info.id}/chunks/0');
    expect(
      ((await service().restore(info)) as Err).failure,
      isA<BackupIncomplete>(),
    );
  });

  test('AC4 schemaVersion mới hơn app thì báo SchemaTooNew', () async {
    final packed = Uint8List.fromList(
      gzip.encode(
        utf8.encode(
          jsonEncode({
            'schemaVersion': NepnhaArchiveService.schemaVersion + 1,
            'family': snapshotToJson(sampleFamily()),
          }),
        ),
      ),
    );
    final info = BackupInfo(
      id: '1',
      createdAt: DateTime.utc(2026),
      appVersion: '9.9.9',
      schemaVersion: NepnhaArchiveService.schemaVersion,
      chunkCount: 1,
      sizeBytes: packed.length,
      sha256: sha256.convert(packed).toString(),
    );
    await store.writeChunk('u1', '1', 0, packed);
    await store.writeManifest('u1', info);
    expect(
      ((await service().restore(info)) as Err).failure,
      isA<SchemaTooNew>(),
    );
  });

  test('9.3 AC2 deleteAllBackups xóa hết dưới users/{uid}', () async {
    await service().backup(sampleFamily());
    store.failAfterChunks = 0;
    await service().backup(sampleFamily());
    store.offline = false;
    expect(await service().deleteAllBackups('u1'), isA<Ok<void>>());
    expect(store.under('u1'), isEmpty);
  });

  // ---- 9.2 hardening (ADR-004/012): 3 slot cố định s0..s2 để Rules chặn orphan ----
  const slots = {'s0', 's1', 's2'};
  const legacyOld = '1733380000000000'; // id cũ = microsecondsSinceEpoch
  const legacyNew = '1733390000000000';

  /// Gieo một bản có mô tả + 1 phần thẳng vào store (bỏ qua BackupService).
  void seed(String id, DateTime createdAt, {bool valid = false}) {
    // valid: snapshot thật đã gzip (đúng định dạng BackupService.backup) để restore() được.
    final data = valid
        ? Uint8List.fromList(
            gzip.encode(
              utf8.encode(
                jsonEncode({
                  'schemaVersion': NepnhaArchiveService.schemaVersion,
                  'family': snapshotToJson(sampleFamily()),
                }),
              ),
            ),
          )
        : Uint8List.fromList([1, 2, 3]);
    store.docs['users/u1/backups/$id/chunks/0'] = data;
    store.docs['users/u1/backups/$id'] = BackupInfo(
      id: id,
      createdAt: createdAt,
      appVersion: '0.9.0',
      schemaVersion: NepnhaArchiveService.schemaVersion,
      chunkCount: 1,
      sizeBytes: data.length,
      sha256: sha256.convert(data).toString(),
    ).toMap();
  }

  void seedPending(List<String> ids) {
    store.docs['users/u1'] = <String, Object>{
      'createdAt': 'now',
      'displayName': 'x',
      'pending': <String>[...ids],
    };
  }

  Set<String> manifestIds() => {
    for (final k in store.docs.keys)
      if (RegExp(r'^users/u1/backups/[^/]+$').hasMatch(k)) k.split('/').last,
  };

  Set<String> backupIdsInDocs() => {
    for (final k in store.docs.keys)
      if (k.startsWith('users/u1/backups/')) k.split('/')[3],
  };

  test('9.2 AC1 id bản mới là một slot s0..s2 chưa dùng', () async {
    final first = (await service().backup(sampleFamily()) as Ok<BackupInfo>);
    expect(slots, contains(first.value.id));

    // Đang có s0, s1 thì bản mới phải là s2.
    store = FakeBackupStore();
    seed('s0', DateTime.utc(2026, 12, 1, 1));
    seed('s1', DateTime.utc(2026, 12, 1, 2));
    final b = (await service().backup(sampleFamily()) as Ok<BackupInfo>).value;
    expect(b.id, 's2');

    // Đang có s0, s2 thì bản mới phải là s1.
    store = FakeBackupStore();
    seed('s0', DateTime.utc(2026, 12, 1, 1));
    seed('s2', DateTime.utc(2026, 12, 1, 2));
    final c = (await service().backup(sampleFamily()) as Ok<BackupInfo>).value;
    expect(c.id, 's1');
  });

  test('9.2 AC1 dọn bản vượt keep và pending dở TRƯỚC khi ghi '
      '(store có 3 bản + 1 pending vẫn còn slot trống)', () async {
    seed('s0', DateTime.utc(2026, 12, 1, 1));
    seed('s1', DateTime.utc(2026, 12, 1, 2));
    seed('s2', DateTime.utc(2026, 12, 1, 3));
    // Bản dở của lần trước: có phần nhưng chưa có mô tả.
    store.docs['users/u1/backups/dở/chunks/0'] = Uint8List.fromList([9]);
    seedPending(['dở']);

    final spy = _SpyStore(store);
    store = spy;
    final info = (await service().backup(sampleFamily()) as Ok<BackupInfo>)
        .value;

    // Tại thời điểm ghi phần đầu tiên: bản dở đã bị dọn và còn ≤ keep bản mô tả,
    // nên luôn có slot trống cho bản mới.
    expect(spy.atFirstWrite, isNotNull, reason: 'phải có ghi phần');
    expect(spy.atFirstWrite!.manifests.length, lessThanOrEqualTo(2));
    expect(
      spy.atFirstWrite!.manifests,
      isNot(contains(info.id)),
      reason: 'id mới không đè lên bản đang có',
    );
    expect(spy.atFirstWrite!.docKeys.where((k) => k.contains('dở')), isEmpty);
    expect(spy.atFirstWrite!.pending, isEmpty);
    // Bản cũ nhất (s0) bị dọn trước; hai bản mới hơn còn khi bắt đầu ghi; slot trống là s0.
    expect(spy.atFirstWrite!.manifests, {'s1', 's2'});
    expect(info.id, 's0');
    expect(slots, contains(info.id));
  });

  test('9.2 AC1 có bản cũ id dài (legacy) vẫn sao lưu được, dọn đúng thứ tự', () async {
    seed(legacyOld, DateTime.utc(2026, 12, 1, 1));
    seed(legacyNew, DateTime.utc(2026, 12, 1, 2));
    seed('s0', DateTime.utc(2026, 12, 1, 3));

    final r = await service().backup(sampleFamily());
    expect(r, isA<Ok<BackupInfo>>());
    final info = (r as Ok<BackupInfo>).value;
    expect(slots, contains(info.id));
    expect(info.id, isNot('s0'));

    // Giữ đúng 2 bản mới nhất: bản mới + s0. Hai bản legacy bị xóa cả các phần.
    final left = (await service().list() as Ok<List<BackupInfo>>).value;
    expect(left.map((b) => b.id), [info.id, 's0']);
    expect(backupIdsInDocs(), {info.id, 's0'});
  });

  test('9.2 AC2 sau khi ghi xong giữ đúng 2 bản mới nhất, id luôn trong slot', () async {
    final ids = <String>[];
    for (var i = 0; i < 6; i++) {
      final info = (await service().backup(sampleFamily()) as Ok<BackupInfo>)
          .value;
      expect(slots, contains(info.id), reason: 'lần ${i + 1}');
      ids.add(info.id);
      expect(manifestIds().length, lessThanOrEqualTo(2));
    }
    final left = (await service().list() as Ok<List<BackupInfo>>).value;
    expect(left.map((b) => b.id), [ids[5], ids[4]]);
    expect(backupIdsInDocs().difference(slots), isEmpty);
    expect(await store.pending('u1'), isEmpty);
  });

  test('9.2 M1 pending còn id của bản hợp lệ (s0) KHÔNG xóa s0/s1 trước khi ghi; '
      'chỉ gỡ khỏi pending', () async {
    seed('s0', DateTime.utc(2026, 12, 2, 1)); // mới nhất
    seed('s1', DateTime.utc(2026, 12, 1, 1));
    seedPending(['s0']); // clearPending lỗi ở lần trước

    final spy = _SpyStore(store);
    store = spy;
    final info = (await service().backup(sampleFamily()) as Ok<BackupInfo>)
        .value;

    expect(info.id, 's2', reason: 'ghi vào slot trống');
    expect(
      spy.deletedBeforeFirstWrite,
      isEmpty,
      reason: 'không deleteBackup s0/s1 trước khi ghi bản mới',
    );
    expect(spy.atFirstWrite!.manifests, {'s0', 's1'});
    expect(spy.atFirstWrite!.pending, isEmpty, reason: 's0 gỡ khỏi pending');
    // Sau khi ghi giữ 2 bản mới nhất: bản mới (s2) và s0.
    final left = (await service().list() as Ok<List<BackupInfo>>).value;
    expect(left.map((b) => b.id), ['s2', 's0']);
    expect(backupIdsInDocs(), {'s2', 's0'});
  });

  test('9.2 M1 pending chứa s0 hợp lệ + ghi mới thất bại giữa chừng: '
      's0 và s1 còn nguyên', () async {
    seed('s0', DateTime.utc(2026, 12, 2, 1), valid: true);
    seed('s1', DateTime.utc(2026, 12, 1, 1), valid: true);
    seedPending(['s0']);
    final before = {
      for (final k in store.docs.keys.where((k) => k.contains('/backups/')))
        k: store.docs[k],
    };

    store.failAfterChunks = 0; // phần đầu của bản mới thất bại
    final r = await service().backup(sampleFamily());
    expect((r as Err).failure, isA<NetworkUnavailable>());
    store.offline = false;
    store.failAfterChunks = null;

    for (final e in before.entries) {
      expect(store.docs[e.key], e.value, reason: '${e.key} phải còn nguyên');
    }
    final list = (await service().list() as Ok<List<BackupInfo>>).value;
    expect(list.map((b) => b.id).toSet(), {'s0', 's1'});
    for (final info in list) {
      expect(await service().restore(info), isA<Ok<FamilySnapshot>>());
    }
  });

  test('9.2 AC3 mất mạng giữa chừng: không có mô tả mới, hai bản cũ còn nguyên', () async {
    final s = sampleFamily();
    final a = (await service().backup(s) as Ok<BackupInfo>).value;
    final b = (await service().backup(s) as Ok<BackupInfo>).value;
    final chunksBefore = store.docs.keys.where((k) => k.contains('/chunks/'));
    final snapshotBefore = {for (final k in store.docs.keys) k: store.docs[k]};

    store.failAfterChunks = chunksBefore.length; // phần đầu của bản mới thất bại
    final r = await service().backup(s);
    expect((r as Err).failure, isA<NetworkUnavailable>());

    store.offline = false;
    store.failAfterChunks = null;
    final list = (await service().list() as Ok<List<BackupInfo>>).value;
    expect(list.map((e) => e.id).toSet(), {a.id, b.id},
        reason: 'không có manifest mới');
    for (final id in [a.id, b.id]) {
      for (final k in snapshotBefore.keys.where(
        (k) => k.startsWith('users/u1/backups/$id'),
      )) {
        expect(store.docs[k], snapshotBefore[k], reason: '$k phải còn nguyên');
      }
    }
    for (final info in list) {
      expect(await service().restore(info), isA<Ok<FamilySnapshot>>());
    }
  });

  // ======================================================================
  // Follow-up PR #89 (RED): L3/L4 xóa tài khoản không phụ thuộc parse manifest,
  // L6 keep>=3, L7 đồng thời, hạn mức 12 phần, manifest hỏng không chặn list/backup.
  // Giao diện GREEN: BackupStore.rawBackupIds; hạn mức vượt -> Err(BackupIncomplete).
  // ======================================================================
  Map<String, Object?> okManifest(String id) => BackupInfo(
    id: id,
    createdAt: DateTime.utc(2026, 12, 1),
    appVersion: '1.0.0',
    schemaVersion: NepnhaArchiveService.schemaVersion,
    chunkCount: 1,
    sizeBytes: 3,
    sha256: 'a' * 64,
  ).toMap();

  /// Dữ liệu u2 phải nguyên vẹn sau mọi thao tác của u1.
  void seedOtherUser() {
    store.docs['users/u2'] = <String, Object>{'displayName': 'khac'};
    store.seedRawManifest('u2', 's0', okManifest('s0'));
    store.seedChunk('u2', 's0', 0);
  }

  Map<String, Object> snapshotOf(String uid) => {
    for (final k in store.under(uid)) k: store.docs[k]!,
  };

  group('PR89 L3/L4 deleteAllBackups không phụ thuộc parse manifest', () {
    test('AC9.3-2 manifest createdAt không phải ISO: xóa sạch, trả Ok, không đụng uid khác', () async {
      seed('s0', DateTime.utc(2026, 12, 1)); // bản tốt
      store.seedRawManifest('u1', 's1', {...okManifest('s1'), 'createdAt': 'hôm qua'});
      store.seedChunk('u1', 's1', 0);
      seedOtherUser();
      final other = snapshotOf('u2');
      // Tiền đề: list() bỏ qua manifest hỏng (s1) nhưng rawBackupIds vẫn thấy.
      expect((await store.list('u1')).map((b) => b.id), ['s0']);
      expect(await store.rawBackupIds('u1'), containsAll(['s0', 's1']));

      final r = await service().deleteAllBackups('u1');

      expect(r, isA<Ok<void>>());
      expect(store.under('u1'), isEmpty);
      expect(snapshotOf('u2'), other, reason: 'không đụng uid khác');
    });

    for (final (label, bad) in <(String, Map<String, Object?>)>[
      ('thiếu trường sha256', {...okManifest('s1')..remove('sha256')}),
      ('sai kiểu chunkCount', {...okManifest('s1'), 'chunkCount': '1'}),
      ('rỗng hoàn toàn', <String, Object?>{}),
    ]) {
      test('AC9.3-2 manifest $label: vẫn xóa hết, trả Ok', () async {
        store.seedRawManifest('u1', 's1', bad);
        store.seedChunk('u1', 's1', 0);
        store.seedChunk('u1', 's1', 1);
        expect(await store.list('u1'), isEmpty);
        expect(await store.rawBackupIds('u1'), ['s1']);
        expect(await service().deleteAllBackups('u1'), isA<Ok<void>>());
        expect(store.under('u1'), isEmpty);
      });
    }

    test('AC9.3-2 không gọi list(): kể cả khi list() sẽ ném', () async {
      store.seedRawManifest('u1', 's0', {'createdAt': 'x'});
      store.listCalls = 0;
      await service().deleteAllBackups('u1');
      expect(store.listCalls, 0, reason: 'phải dùng rawBackupIds, không parse manifest');
    });

    test('AC9.3-2 chunk mồ côi (không manifest, không pending) ở s0..s2 bị quét', () async {
      for (final id in ['s0', 's1', 's2']) {
        store.seedChunk('u1', id, 0);
        store.seedChunk('u1', id, 11);
      }
      store.docs['users/u1'] = <String, Object>{'displayName': 'x'};
      expect(await service().deleteAllBackups('u1'), isA<Ok<void>>());
      expect(store.under('u1'), isEmpty, reason: 'còn: ${store.under('u1')}');
    });

    test('AC9.3-2 id legacy dài có manifest hỏng và chunk bị xóa', () async {
      store.seedRawManifest('u1', legacyOld, {'createdAt': 123});
      store.seedChunk('u1', legacyOld, 0);
      store.seedChunk('u1', legacyOld, 1);
      expect(await service().deleteAllBackups('u1'), isA<Ok<void>>());
      expect(store.under('u1'), isEmpty);
    });

    test('AC9.3-2 pending chứa phần tử không phải chuỗi/rỗng/có "/": không ném, '
        'chỉ xóa id hợp lệ, không deleteBackup id xấu', () async {
      store.seedChunk('u1', 'dở', 0);
      store.seedPendingRaw('u1', [123, null, '', 'a/b', '../u2', true, 'dở']);
      seedOtherUser();
      final other = snapshotOf('u2');

      final r = await service().deleteAllBackups('u1');

      expect(r, isA<Ok<void>>());
      expect(store.under('u1'), isEmpty);
      expect(store.deleteCalls, contains('dở'));
      for (final id in store.deleteCalls) {
        expect(id, isNotEmpty);
        expect(id.contains('/'), isFalse, reason: 'id "$id" không hợp lệ');
        expect(id, isNot('..'));
      }
      expect(snapshotOf('u2'), other);
    });

    test('AC9.3-2 mất mạng: Err(NetworkUnavailable), dữ liệu còn nguyên', () async {
      seed('s0', DateTime.utc(2026, 12, 1));
      store.seedChunk('u1', 's2', 0);
      final before = snapshotOf('u1');
      store.offline = true;
      final r = await service().deleteAllBackups('u1');
      expect((r as Err).failure, isA<NetworkUnavailable>());
      expect(snapshotOf('u1'), before);
    });
  });

  group('PR89 L4/L6 list và _freeSlot chịu manifest hỏng, keep>=3', () {
    test('list() bỏ qua manifest hỏng, vẫn trả bản tốt, không ném', () async {
      seed('s0', DateTime.utc(2026, 12, 1));
      store.seedRawManifest('u1', 's1', {...okManifest('s1'), 'createdAt': 'hôm qua'});
      store.seedRawManifest('u1', 's2', {'chunkCount': 'x'});
      final r = await service().list();
      expect(r, isA<Ok<List<BackupInfo>>>());
      expect((r as Ok<List<BackupInfo>>).value.map((b) => b.id), ['s0']);
    });

    test('backup() khi có manifest hỏng ở s0 và bản tốt s1: Ok, dọn bản hỏng, '
        'giữ s1', () async {
      store.seedRawManifest('u1', 's0', {...okManifest('s0'), 'createdAt': 'hôm qua'});
      store.seedChunk('u1', 's0', 0);
      seed('s1', DateTime.utc(2026, 12, 1), valid: true);

      final r = await service().backup(sampleFamily());

      expect(r, isA<Ok<BackupInfo>>());
      final info = (r as Ok<BackupInfo>).value;
      expect(info.id, isNot('s1'));
      expect(slots, contains(info.id));
      final left = (await service().list() as Ok<List<BackupInfo>>).value;
      expect(left.map((b) => b.id).toSet(), {info.id, 's1'});
      expect(await service().restore(info), isA<Ok<FamilySnapshot>>());
    });

    test('_freeSlot dọn slot được chọn TRƯỚC khi ghi: chunk cũ còn sót (3, 4) bị xóa', () async {
      // s0 có chunk mồ côi 0..4 (bản lớn trước đây đã mất manifest).
      for (var i = 0; i < 5; i++) {
        store.seedChunk('u1', 's0', i);
      }
      final spy = _SpyStore(store);
      store = spy;

      final info = (await service().backup(sampleFamily()) as Ok<BackupInfo>)
          .value;

      expect(info.id, 's0', reason: 'slot trống đầu tiên');
      expect(
        spy.atFirstWrite!.docKeys.where((k) => k.startsWith('users/u1/backups/s0')),
        isEmpty,
        reason: 'slot phải sạch tại thời điểm ghi phần đầu',
      );
      final chunks = store.docs.keys
          .where((k) => k.startsWith('users/u1/backups/s0/chunks/'))
          .toList();
      expect(chunks, ['users/u1/backups/s0/chunks/0']);
      expect(await service().restore(info), isA<Ok<FamilySnapshot>>());
    });

    test('keep=3: nhiều lần sao lưu không ném, luôn Ok, không vượt 3 slot, '
        'id trong s0..s2', () async {
      final svc = BackupService(
        store,
        auth,
        keep: 3,
        now: () => clock = clock.add(const Duration(minutes: 1)),
      );
      for (var i = 0; i < 5; i++) {
        final r = await svc.backup(sampleFamily());
        expect(r, isA<Ok<BackupInfo>>(), reason: 'lần ${i + 1}: $r');
        expect(slots, contains((r as Ok<BackupInfo>).value.id));
        expect(manifestIds().length, lessThanOrEqualTo(3));
      }
      expect(backupIdsInDocs().difference(slots), isEmpty);
      final left = (await svc.list() as Ok<List<BackupInfo>>).value;
      expect(left.length, lessThanOrEqualTo(3));
      for (final b in left) {
        expect(await svc.restore(b), isA<Ok<FamilySnapshot>>());
      }
    });
  });

  group('PR89 hạn mức, nhất quán, đồng thời', () {
    test('D: snapshot nén > 12 phần bị từ chối TRƯỚC khi ghi gì (Err BackupIncomplete)', () async {
      // ~12 MB ngẫu nhiên -> base64 -> gzip vẫn > 12 * chunkBytes (11.06 MB).
      final r = Random(7);
      final raw = Uint8List(12000000);
      for (var i = 0; i < raw.length; i++) {
        raw[i] = r.nextInt(256);
      }
      final s = sampleFamily();
      final huge = s.copyWith(
        persons: [
          ...s.persons,
          Person(
            id: 'to',
            fullName: 'Rất lớn',
            gender: Gender.male,
            biography: base64.encode(raw),
          ),
        ],
      );
      seed('s0', DateTime.utc(2026, 12, 1), valid: true);
      final before = snapshotOf('u1');
      store.writeLog.clear();

      final res = await service().backup(huge);

      expect(res, isA<Err<BackupInfo>>());
      expect((res as Err).failure, isA<BackupIncomplete>());
      expect(store.writeLog, isEmpty, reason: 'không markPending/writeChunk/writeManifest');
      expect(snapshotOf('u1'), before, reason: 'không đổi gì trong store');
    }, timeout: const Timeout(Duration(minutes: 2)));

    test('manifest ghi lỗi: Err (không phải Ok), bản cũ còn nguyên và khôi phục được', () async {
      // Bảo vệ hồi quy (đã đúng ở mã hiện tại).
      final s = sampleFamily();
      final a = (await service().backup(s) as Ok<BackupInfo>).value;
      store.failManifestWrite = true;
      final r = await service().backup(s);
      expect(r, isA<Err<BackupInfo>>());
      store.failManifestWrite = false;
      final list = (await service().list() as Ok<List<BackupInfo>>).value;
      expect(list.map((b) => b.id), [a.id], reason: 'không có manifest mới');
      expect((await service().restore(a) as Ok<FamilySnapshot>).value, s);
    });

    test('L7 hai backup() đồng thời trên cùng BackupService: không ghi đè lẫn '
        'chunk; mỗi Ok khôi phục đúng dữ liệu của mình', () async {
      final a = sampleFamily();
      final b = a.copyWith(persons: a.persons.skip(1).toList());
      expect(a == b, isFalse, reason: 'tiền đề: hai snapshot khác nhau');

      final reached = Completer<void>();
      final release = Completer<void>();
      var first = true;
      store.onWriteChunk = (uid, id, i) async {
        if (first) {
          first = false;
          reached.complete();
          await release.future; // chặn lần ghi phần đầu của backup thứ nhất
        }
      };

      final svc = service();
      final f1 = svc.backup(a);
      await reached.future;
      final f2 = svc.backup(b); // chạy trong lúc f1 đang dở
      await pumpEventQueue();
      release.complete();
      final r1 = await f1;
      final r2 = await f2;

      expect(r1, isA<Ok<BackupInfo>>(), reason: 'lần thứ nhất phải thành công');
      final okInfos = [
        if (r1 is Ok<BackupInfo>) (r1.value, a),
        if (r2 is Ok<BackupInfo>) (r2.value, b),
      ];
      if (okInfos.length == 2) {
        expect(okInfos[0].$1.id, isNot(okInfos[1].$1.id), reason: 'khác slot');
      }
      for (final (info, snap) in okInfos) {
        final back = await service().restore(info);
        expect(back, isA<Ok<FamilySnapshot>>(), reason: 'bản ${info.id}: $back');
        expect((back as Ok<FamilySnapshot>).value, snap);
      }
      expect(manifestIds().length, lessThanOrEqualTo(2));
      expect(backupIdsInDocs().difference(slots), isEmpty);
    });

    test('L7 hàng đợi: lệnh backup() trước ném/lỗi KHÔNG chặn lệnh sau (không deadlock)', () async {
      final a = sampleFamily();
      final b = a.copyWith(persons: a.persons.skip(1).toList());
      var first = true;
      store.onWriteChunk = (uid, id, i) async {
        if (first) {
          first = false;
          throw ArgumentError('loi-bat-ngo-khi-ghi-phan');
        }
      };
      final svc = service();
      final f1 = svc.backup(a);
      final f2 = svc.backup(b); // xếp hàng sau f1 ngay lập tức
      // f1 có thể trả Err hoặc ném; chỉ yêu cầu nó kết thúc và không chặn f2.
      Object? f1Outcome;
      try {
        f1Outcome = await f1.timeout(const Duration(seconds: 10));
      } on TimeoutException {
        fail('f1 treo');
      } catch (e) {
        f1Outcome = e;
      }
      expect(f1Outcome, isNotNull);
      final r2 = await f2.timeout(
        const Duration(seconds: 10),
        onTimeout: () => fail('f2 bị chặn bởi lỗi của f1 (deadlock hàng đợi)'),
      );
      expect(r2, isA<Ok<BackupInfo>>(), reason: '$r2');
      final back = await service().restore((r2 as Ok<BackupInfo>).value);
      expect((back as Ok<FamilySnapshot>).value, b);
      // Sau lỗi vẫn gọi tiếp được (hàng đợi còn sống).
      expect(await svc.backup(a), isA<Ok<BackupInfo>>());
    });
  });

  group('PR89 final L9/L10/L11', () {
    final unsafe = <String>['.', '..', '', 'a/b', '__xyz__', 'x' * 1501];

    test('L9 list() ném một lần khi cả s0,s1,s2 có bản tốt: Err(NetworkUnavailable), '
        'không ghi/xóa gì, 3 bản còn nguyên', () async {
      seed('s0', DateTime.utc(2026, 12, 1, 1), valid: true);
      seed('s1', DateTime.utc(2026, 12, 1, 2), valid: true);
      seed('s2', DateTime.utc(2026, 12, 1, 3), valid: true);
      final before = Map<String, Object>.from(store.docs);
      store.failListOnce = true;

      final r = await service().backup(sampleFamily());

      expect((r as Err).failure, isA<NetworkUnavailable>());
      expect(store.writeLog, isEmpty, reason: 'không ghi gì');
      expect(store.deleteCalls, isEmpty, reason: 'không xóa gì');
      expect(store.docs.keys.toSet(), before.keys.toSet());
      for (final e in before.entries) {
        expect(store.docs[e.key], e.value, reason: '${e.key} còn nguyên');
      }
      final list = (await service().list() as Ok<List<BackupInfo>>).value;
      expect(list.map((b) => b.id).toSet(), {'s0', 's1', 's2'});
    });

    test('L10 deleteAllBackups bỏ qua id pending không an toàn, vẫn xóa id hợp lệ '
        'và users/{uid}', () async {
      seed('s0', DateTime.utc(2026, 12, 1, 1));
      seedPending([...unsafe, 'ok1']);
      store.seedChunk('u1', 'ok1', 0);

      final r = await service().deleteAllBackups('u1');

      expect(r, isA<Ok<void>>());
      for (final id in unsafe) {
        expect(
          store.deleteCalls,
          isNot(contains(id)),
          reason: 'không được deleteBackup("$id")',
        );
      }
      expect(store.deleteCalls, contains('ok1'));
      expect(store.under('u1'), isEmpty);
    });

    test('L10 backup()/_freeSlot không deleteBackup/clearPending id pending '
        'không an toàn', () async {
      seed('s0', DateTime.utc(2026, 12, 1, 1));
      seedPending([...unsafe, 'dở']);
      store.docs['users/u1/backups/dở/chunks/0'] = Uint8List.fromList([9]);

      final r = await service().backup(sampleFamily());

      expect(r, isA<Ok<BackupInfo>>(), reason: '$r');
      for (final id in unsafe) {
        expect(store.deleteCalls, isNot(contains(id)), reason: 'delete "$id"');
        expect(store.clearCalls, isNot(contains(id)), reason: 'clear "$id"');
      }
      expect(store.deleteCalls, contains('dở'));
    });

    test('L11 bản hợp lệ legacy (id số) thuộc keep bản mới nhất KHÔNG bị xóa '
        'khi backup() thất bại giữa chừng; vẫn restore được', () async {
      const legacyOldest = '1733370000000000';
      seed(legacyOldest, DateTime.utc(2026, 12, 1, 0), valid: true);
      seed(legacyOld, DateTime.utc(2026, 12, 1, 1), valid: true);
      seed(legacyNew, DateTime.utc(2026, 12, 1, 2), valid: true);

      final spy = _SpyStore(store);
      store = spy;
      spy.failAfterChunks = 0;
      final r = await service().backup(sampleFamily());
      expect((r as Err).failure, isA<NetworkUnavailable>());
      spy.offline = false;
      spy.failAfterChunks = null;

      // Chỉ được xóa khe được chọn / pending dở trước khi ghi; không đụng legacy.
      expect(
        spy.deletedBeforeFirstWrite.toSet().difference(slots),
        isEmpty,
        reason: 'xóa bản hợp lệ legacy: ${spy.deletedBeforeFirstWrite}',
      );
      final list = (await service().list() as Ok<List<BackupInfo>>).value;
      expect(list.map((b) => b.id), containsAll([legacyNew, legacyOld]));
      for (final info in list.where(
        (b) => b.id == legacyNew || b.id == legacyOld,
      )) {
        expect(await service().restore(info), isA<Ok<FamilySnapshot>>());
      }
    });

    test('L11 thành công: dọn bản cũ SAU khi ghi xong, còn đúng keep bản mới '
        'nhất, kể cả manifest hỏng', () async {
      seed(legacyOld, DateTime.utc(2026, 12, 1, 1), valid: true);
      seed(legacyNew, DateTime.utc(2026, 12, 1, 2), valid: true);
      seed('1733360000000000', DateTime.utc(2026, 11, 30, 1), valid: true);
      store.seedRawManifest('u1', 'hong', {'createdAt': 'khong-iso'});
      store.seedChunk('u1', 'hong', 0);

      final spy = _SpyStore(store);
      store = spy;
      final info = (await service().backup(sampleFamily()) as Ok<BackupInfo>)
          .value;

      expect(
        spy.deletedBeforeFirstWrite,
        isEmpty,
        reason: 'không xóa gì trước khi bản mới ghi xong',
      );
      expect(spy.atFirstWrite!.manifests, contains(legacyNew));
      expect(spy.atFirstWrite!.manifests, contains(legacyOld));
      final left = (await service().list() as Ok<List<BackupInfo>>).value;
      expect(left.map((b) => b.id), [info.id, legacyNew]);
      expect(backupIdsInDocs(), {info.id, legacyNew});
    });
  });

  group('PR89 final QA ca biên L9-L11', () {
    BackupService svcAt(DateTime at) =>
        BackupService(store, auth, now: () => at);
    Future<List<BackupInfo>> listed() async =>
        (await svcAt(DateTime.utc(2027)).list() as Ok<List<BackupInfo>>).value;

    test('E1 3 khe đầy đều tốt, keep=2: ghi OK, còn bản mới + bản nhì, restore được', () async {
      seed('s0', DateTime.utc(2026, 12, 1, 1), valid: true);
      seed('s1', DateTime.utc(2026, 12, 1, 2), valid: true);
      seed('s2', DateTime.utc(2026, 12, 1, 3), valid: true);
      final info = (await svcAt(DateTime.utc(2026, 12, 2)).backup(sampleFamily())
              as Ok<BackupInfo>)
          .value;
      expect(info.id, 's0', reason: 'đè bản cũ nhất (không thuộc kept)');
      final l = await listed();
      expect(l.map((b) => b.id), ['s0', 's2']);
      for (final b in l) {
        expect(await svcAt(DateTime.utc(2027)).restore(b), isA<Ok<FamilySnapshot>>());
      }
    });

    test('E1b 3 khe đầy, ghi lỗi giữa chừng: 2 bản mới nhất còn restore được', () async {
      seed('s0', DateTime.utc(2026, 12, 1, 1), valid: true);
      seed('s1', DateTime.utc(2026, 12, 1, 2), valid: true);
      seed('s2', DateTime.utc(2026, 12, 1, 3), valid: true);
      store.failAfterChunks = 0;
      final r = await svcAt(DateTime.utc(2026, 12, 2)).backup(sampleFamily());
      expect(r, isA<Err<BackupInfo>>());
      store.offline = false;
      store.failAfterChunks = null;
      final l = await listed();
      expect(l.map((b) => b.id), containsAll(['s2', 's1']));
      for (final b in l) {
        expect(await svcAt(DateTime.utc(2027)).restore(b), isA<Ok<FamilySnapshot>>());
      }
    });

    test('E2 legacy 3 bản + 0 khe: ghi vào s0, còn bản mới + legacy mới nhất', () async {
      seed('1001', DateTime.utc(2026, 12, 1, 1), valid: true);
      seed('1002', DateTime.utc(2026, 12, 1, 2), valid: true);
      seed('1003', DateTime.utc(2026, 12, 1, 3), valid: true);
      final info = (await svcAt(DateTime.utc(2026, 12, 2)).backup(sampleFamily())
              as Ok<BackupInfo>)
          .value;
      expect(info.id, 's0');
      expect((await listed()).map((b) => b.id), ['s0', '1003']);
    });

    test('E3 đồng hồ máy lùi: bản vừa ghi Ok phải còn tồn tại', () async {
      seed('s0', DateTime.utc(2030, 1, 1), valid: true);
      seed('s1', DateTime.utc(2030, 1, 2), valid: true);
      final info = (await svcAt(DateTime.utc(2026, 12, 2)).backup(sampleFamily())
              as Ok<BackupInfo>)
          .value;
      final ids = (await listed()).map((b) => b.id).toList();
      expect(ids, contains(info.id), reason: 'bản vừa báo Ok bị xóa: $ids');
    });

    test('E4 hai manifest cùng createdAt với bản mới: bản mới không bị xóa', () async {
      final t = DateTime.utc(2026, 12, 2);
      seed('1001', t, valid: true);
      seed('1002', t, valid: true);
      final info =
          (await svcAt(t).backup(sampleFamily()) as Ok<BackupInfo>).value;
      final ids = (await listed()).map((b) => b.id).toList();
      expect(ids, contains(info.id), reason: 'còn: $ids');
    });

    test('E5 không đụng dữ liệu uid khác (backup + deleteAllBackups)', () async {
      store.docs['users/other/backups/s0'] = {'x': 1};
      store.docs['users/other/backups/s0/chunks/0'] = Uint8List.fromList([1]);
      seed('s0', DateTime.utc(2026, 12, 1, 1), valid: true);
      seed('s1', DateTime.utc(2026, 12, 1, 2), valid: true);
      seed('s2', DateTime.utc(2026, 12, 1, 3), valid: true);
      await svcAt(DateTime.utc(2026, 12, 2)).backup(sampleFamily());
      await svcAt(DateTime.utc(2026, 12, 3)).deleteAllBackups('u1');
      expect(store.docs.keys.where((k) => k.startsWith('users/other/')), hasLength(2));
    });

    test('E6 hai backup() gọi đồng thời chạy tuần tự: 2 id khác nhau', () async {
      seed('s0', DateTime.utc(2026, 12, 1, 1), valid: true);
      final s = svcAt(DateTime.utc(2026, 12, 2));
      final rs = await Future.wait([s.backup(sampleFamily()), s.backup(sampleFamily())]);
      final ids = rs.map((r) => (r as Ok<BackupInfo>).value.id).toList();
      expect(ids.toSet().length, 2, reason: '$ids');
    });

    test('E7 deleteAllBackups quét s0..s2 + id thô + pending an toàn', () async {
      seed('1001', DateTime.utc(2026, 12, 1), valid: true);
      store.seedChunk('u1', 's2', 0);
      store.seedPendingRaw('u1', ['okp', '..', '__a__']);
      store.seedChunk('u1', 'okp', 0);
      await svcAt(DateTime.utc(2026, 12, 3)).deleteAllBackups('u1');
      expect(store.deleteCalls.toSet(), containsAll(['1001', 's0', 's1', 's2', 'okp']));
      expect(store.deleteCalls, isNot(contains('..')));
      expect(store.deleteCalls, isNot(contains('__a__')));
      expect(store.under('u1'), isEmpty);
    });

    group('F-N1/F-N2 nghiệm thu lại: id vừa ghi luôn giữ, tổng <= keep', () {
      BackupService svcKeep(int k, DateTime at) =>
          BackupService(store, auth, keep: k, now: () => at);
      Future<List<String>> ids() async =>
          (await svcAt(DateTime.utc(2027)).list() as Ok<List<BackupInfo>>)
              .value
              .map((b) => b.id)
              .toList();

      test('G1 keep=1, đồng hồ lùi, 3 khe đầy: còn đúng 1 bản = bản vừa ghi', () async {
        seed('s0', DateTime.utc(2030, 1, 1), valid: true);
        seed('s1', DateTime.utc(2030, 1, 2), valid: true);
        seed('s2', DateTime.utc(2030, 1, 3), valid: true);
        final info = (await svcKeep(1, DateTime.utc(2026, 12, 2))
                .backup(sampleFamily()) as Ok<BackupInfo>)
            .value;
        expect(await ids(), [info.id]);
      });

      test('G2 keep=2, đồng hồ lùi, 3 khe đầy: còn bản vừa ghi + 1 bản khác', () async {
        seed('s0', DateTime.utc(2030, 1, 1), valid: true);
        seed('s1', DateTime.utc(2030, 1, 2), valid: true);
        seed('s2', DateTime.utc(2030, 1, 3), valid: true);
        final info = (await svcKeep(2, DateTime.utc(2026, 12, 2))
                .backup(sampleFamily()) as Ok<BackupInfo>)
            .value;
        final l = await ids();
        expect(l, contains(info.id));
        expect(l.length, 2, reason: '$l');
      });

      test('G3 keep=2, createdAt trùng, legacy + manifest hỏng: có id mới, <=2, hỏng bị dọn', () async {
        final t = DateTime.utc(2026, 12, 2);
        seed('1001', t, valid: true);
        seed('1002', t, valid: true);
        store.seedRawManifest('u1', 'hong', {'createdAt': 'khong-iso'});
        final info = (await svcKeep(2, t).backup(sampleFamily()) as Ok<BackupInfo>).value;
        final l = await ids();
        expect(l, contains(info.id));
        expect(l.length, lessThanOrEqualTo(2), reason: '$l');
        expect(store.deleteCalls, isNot(contains(info.id)));
      });

      test('G4 nhiều lần ghi đồng hồ lùi keep=2: mỗi lần id vừa ghi còn, không vượt 2, uid khác nguyên', () async {
        store.docs['users/other/backups/s0'] = {'x': 1};
        var at = DateTime.utc(2030);
        for (var i = 0; i < 5; i++) {
          at = at.subtract(const Duration(days: 1));
          final info = (await svcKeep(2, at).backup(sampleFamily()) as Ok<BackupInfo>).value;
          final l = await ids();
          expect(l, contains(info.id), reason: 'lần $i: $l');
          expect(l.length, lessThanOrEqualTo(2), reason: 'lần $i: $l');
        }
        expect(store.docs.containsKey('users/other/backups/s0'), isTrue);
      });
    });

    test('E8 isSafeBackupId biên', () {
      for (final bad in ['', '.', '..', 'a/b', '__x__', '____', 'x' * 1501]) {
        expect(isSafeBackupId(bad), isFalse, reason: bad.length > 20 ? 'long' : bad);
      }
      for (final ok in ['s0', '1733380000000000', 'x' * 1500, '_a', 'a__', '__a', 'dở']) {
        expect(isSafeBackupId(ok), isTrue, reason: ok);
      }
    });
  });
}

/// Ghi lại trạng thái store ngay trước lần ghi phần đầu tiên (kiểm thứ tự dọn dẹp).
class _SpyStore extends FakeBackupStore {
  _SpyStore(FakeBackupStore from) {
    docs.addAll(from.docs);
  }

  ({Set<String> manifests, List<String> docKeys, List<String> pending})?
  atFirstWrite;

  /// Các id đã bị deleteBackup trước lần ghi phần đầu tiên.
  final deletedBeforeFirstWrite = <String>[];

  @override
  Future<void> deleteBackup(String uid, String id) async {
    if (atFirstWrite == null) deletedBeforeFirstWrite.add(id);
    await super.deleteBackup(uid, id);
  }

  @override
  Future<void> writeChunk(String uid, String id, int i, Uint8List data) async {
    atFirstWrite ??= (
      manifests: {
        for (final k in docs.keys)
          if (RegExp(r'^users/u1/backups/[^/]+$').hasMatch(k))
            k.split('/').last,
      },
      docKeys: docs.keys.toList(),
      pending: [
        for (final p in (docs['users/u1'] as Map?)?['pending'] as List? ?? [])
          if (p != id) p as String,
      ],
    );
    await super.writeChunk(uid, id, i, data);
  }
}

class _PermissionDeniedStore extends FakeBackupStore {
  @override
  Future<void> ping(String uid) async => throw FirebaseException(
    plugin: 'cloud_firestore', code: 'permission-denied',
  );

  @override
  Future<List<String>> rawBackupIds(String uid) async => throw FirebaseException(
    plugin: 'cloud_firestore', code: 'permission-denied',
  );
}