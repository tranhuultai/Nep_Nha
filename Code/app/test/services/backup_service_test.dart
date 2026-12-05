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
}
