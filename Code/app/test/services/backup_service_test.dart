// Story 9.1: sao lưu, khôi phục qua Firestore (TC03, TC04).
import 'dart:convert';
import 'dart:io' show gzip;
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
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
