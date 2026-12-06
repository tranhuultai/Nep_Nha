import 'dart:async';
import 'dart:convert';
import 'dart:io' show gzip;
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:nepnha_core/nepnha_core.dart' hide Source;

import 'auth_service.dart';
import 'firebase_bootstrap.dart';
import 'nepnha_archive_service.dart';

/// Tài liệu mô tả một bản sao lưu (architecture §6.2), ghi SAU CÙNG.
final class BackupInfo {
  const BackupInfo({
    required this.id,
    required this.createdAt,
    required this.appVersion,
    required this.schemaVersion,
    required this.chunkCount,
    required this.sizeBytes,
    required this.sha256,
  });

  final String id;
  final DateTime createdAt;
  final String appVersion;
  final int schemaVersion;
  final int chunkCount;
  final int sizeBytes;
  final String sha256;

  Map<String, Object> toMap() => {
    'createdAt': createdAt.toUtc().toIso8601String(),
    'appVersion': appVersion,
    'schemaVersion': schemaVersion,
    'chunkCount': chunkCount,
    'sizeBytes': sizeBytes,
    'sha256': sha256,
  };

  static BackupInfo fromMap(String id, Map<String, dynamic> m) => BackupInfo(
    id: id,
    createdAt: DateTime.parse(m['createdAt'] as String),
    appVersion: m['appVersion'] as String,
    schemaVersion: m['schemaVersion'] as int,
    chunkCount: m['chunkCount'] as int,
    sizeBytes: m['sizeBytes'] as int,
    sha256: m['sha256'] as String,
  );
}

/// Đọc, ghi `users/{uid}/backups/...`. Mỗi lệnh có thể ném lỗi mạng; [BackupService] bắt.
abstract interface class BackupStore {
  /// Hỏi máy chủ (không dùng bộ nhớ đệm) để biết có mạng thật.
  Future<void> ping(String uid);

  /// `users/{uid}`: họ tên, ngày tạo, các bản đang ghi dở.
  Future<void> markPending(String uid, String id, {required String name});
  Future<void> clearPending(String uid, String id);
  Future<List<String>> pending(String uid);

  Future<void> writeChunk(String uid, String id, int i, Uint8List data);
  Future<void> writeManifest(String uid, BackupInfo info);

  /// Chỉ bản đã có tài liệu mô tả, mới nhất trước.
  Future<List<BackupInfo>> list(String uid);
  Future<Uint8List?> readChunk(String uid, String id, int i);

  /// Id mọi tài liệu backups/*, không phân tích nội dung (kể cả manifest hỏng).
  Future<List<String>> rawBackupIds(String uid);

  /// Xóa các phần rồi tới tài liệu mô tả.
  Future<void> deleteBackup(String uid, String id);
  Future<void> deleteUser(String uid);
}

/// Sao lưu, khôi phục qua Firestore (story 9.1, BR-11).
class BackupService {
  static NepNhaFailure _storeFailure(Object error) {
    if (error is FirebaseException && error.code == 'permission-denied') {
      return const Unknown('firestore-permission-denied');
    }
    return const NetworkUnavailable();
  }

  BackupService(
    this._store,
    this._auth, {
    this.timeout = const Duration(seconds: 20),
    this.keep = 2,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final BackupStore _store;
  final AuthService _auth;
  final Duration timeout;
  final int keep;
  final DateTime Function() _now;

  static const appVersion = '1.0.0';

  /// Mỗi phần < 900 KiB (giới hạn tài liệu Firestore 1 MiB).
  static const chunkBytes = 900 * 1024 - 1;

  Future<T> _t<T>(Future<T> f) => f.timeout(timeout);

  Future<Result<AuthUser>> _ready() async {
    final u = _auth.currentUser;
    if (u == null) return const Err(Unknown(AuthProblem.notSignedIn));
    if (!u.emailVerified) {
      // Người dùng có thể vừa bấm liên kết xác minh: đọc lại từ máy chủ.
      final r = await _auth.reload();
      if (r case Ok(value: final fresh) when fresh.emailVerified) {
        return _online(fresh);
      }
      if (r case Err(failure: NetworkUnavailable())) return r;
      return const Err(EmailNotVerified());
    }
    return _online(u);
  }

  Future<Result<AuthUser>> _online(AuthUser u) async {
    try {
      await _t(_store.ping(u.uid));
      return Ok(u);
    } catch (error) {
      return Err(_storeFailure(error));
    }
  }

  /// Các lệnh backup() chạy lần lượt (không chọn trùng slot).
  Future<void> _tail = Future<void>.value();

  /// AC2: JSON → gzip → các phần → tài liệu mô tả → giữ [keep] bản mới nhất.
  Future<Result<BackupInfo>> backup(FamilySnapshot s) {
    final run = _tail.then((_) => _backup(s));
    _tail = run.then<void>((_) {}, onError: (_) {});
    return run;
  }

  Future<Result<BackupInfo>> _backup(FamilySnapshot s) async {
    final ready = await _ready();
    if (ready case Err(:final failure)) return Err(failure);
    final uid = (ready as Ok<AuthUser>).value.uid;
    final created = _now();
    final packed = Uint8List.fromList(
      gzip.encode(
        utf8.encode(
          jsonEncode({
            'schemaVersion': NepnhaArchiveService.schemaVersion,
            'family': snapshotToJson(s),
          }),
        ),
      ),
    );
    final chunkCount = (packed.length + chunkBytes - 1) ~/ chunkBytes;
    // Luật Firestore chỉ cho 12 phần: từ chối trước khi ghi bất cứ gì.
    if (chunkCount > maxChunks) return const Err(BackupIncomplete());
    // Dọn TRƯỚC khi ghi để luôn còn slot trống (hạn mức 3 slot, luật Firestore).
    final String id;
    try {
      id = await _freeSlot(uid);
    } catch (error) {
      return Err(_storeFailure(error));
    }
    final info = BackupInfo(
      id: id,
      createdAt: created,
      appVersion: appVersion,
      schemaVersion: NepnhaArchiveService.schemaVersion,
      chunkCount: chunkCount,
      sizeBytes: packed.length,
      sha256: sha256.convert(packed).toString(),
    );
    try {
      await _t(
        _store.markPending(uid, id, name: _auth.currentUser!.displayName),
      );
      for (var i = 0; i < info.chunkCount; i++) {
        final end = ((i + 1) * chunkBytes).clamp(0, packed.length);
        await _t(
          _store.writeChunk(uid, id, i, packed.sublist(i * chunkBytes, end)),
        );
      }
      await _t(_store.writeManifest(uid, info));
    } catch (error) {
      // AC3: không có tài liệu mô tả nên bản dở không hiện; bản trước còn nguyên.
      return Err(_storeFailure(error));
    }
    try {
      await _t(_store.clearPending(uid, id));
      await _cleanup(uid, id);
    } catch (_) {
      // Bản mới đã đủ; dọn bản cũ để lần sau.
    }
    return Ok(info);
  }

  static const maxChunks = 12;
  static const _slots = ['s0', 's1', 's2'];

  /// Chọn slot ghi mà KHÔNG xóa bản hợp lệ thuộc [keep] bản mới nhất.
  /// Trước khi ghi chỉ xóa: slot được chọn (nếu có dữ liệu/phần mồ côi) và
  /// pending dở không thuộc bản tốt. Bản cũ/manifest hỏng dọn ở [_cleanup] sau khi ghi.
  /// Lỗi mạng (kể cả list) lan ra cho người gọi bắt, trước mọi lệnh xóa/ghi.
  Future<String> _freeSlot(String uid) async {
    final raw = await _t(_store.rawBackupIds(uid));
    final good = await _t(_store.list(uid));
    final n = keep.clamp(0, _slots.length - 1);
    final kept = <String>{for (final b in good.take(n)) b.id};
    var chosen = _slots.firstWhere((s) => !raw.contains(s), orElse: () => '');
    if (chosen.isEmpty) {
      chosen = _slots.firstWhere((s) => !kept.contains(s));
    }
    final doomed = <String>{};
    if (raw.contains(chosen) || await _hasChunks(uid, chosen)) {
      doomed.add(chosen);
    }
    for (final id in await _t(_store.pending(uid))) {
      if (!isSafeBackupId(id)) continue;
      if (!kept.contains(id)) doomed.add(id);
      await _t(_store.clearPending(uid, id));
    }
    for (final id in doomed) {
      await _t(_store.deleteBackup(uid, id));
    }
    return chosen;
  }

  Future<bool> _hasChunks(String uid, String id) async {
    for (var i = 0; i < maxChunks; i++) {
      if (await _t(_store.readChunk(uid, id, i)) != null) return true;
    }
    return false;
  }

  /// Sau khi ghi xong: xóa bản cũ hơn [keep], manifest hỏng và bản ghi dở.
  /// Bản vừa ghi [justWrittenId] LUÔN được giữ (đồng hồ lùi / createdAt trùng
  /// không được đẩy nó ra); tổng bản giữ lại ≤ [keep] khi keep ≥ 1.
  Future<void> _cleanup(String uid, String justWrittenId) async {
    final all = await _t(_store.list(uid));
    final raw = await _t(_store.rawBackupIds(uid));
    final goodIds = {for (final b in all) b.id};
    final kept = <String>{
      justWrittenId,
      ...[
        for (final b in all)
          if (b.id != justWrittenId) b.id,
      ].take((keep - 1).clamp(0, all.length)),
    };
    final doomed = <String>{
      for (final b in all)
        if (!kept.contains(b.id)) b.id,
      for (final id in raw)
        if (!goodIds.contains(id) && id != justWrittenId) id,
    };
    for (final id in doomed) {
      if (isSafeBackupId(id)) await _t(_store.deleteBackup(uid, id));
    }
    for (final id in await _t(_store.pending(uid))) {
      if (!isSafeBackupId(id) || goodIds.contains(id) || id == justWrittenId) {
        continue;
      }
      await _t(_store.deleteBackup(uid, id));
      await _t(_store.clearPending(uid, id));
    }
  }

  Future<Result<List<BackupInfo>>> list() async {
    final ready = await _ready();
    if (ready case Err(:final failure)) return Err(failure);
    try {
      return Ok(await _t(_store.list((ready as Ok<AuthUser>).value.uid)));
    } catch (error) {
      return Err(_storeFailure(error));
    }
  }

  /// AC4: đọc đủ phần, kiểm sha256 và schemaVersion, trả dữ liệu để thay.
  Future<Result<FamilySnapshot>> restore(BackupInfo info) async {
    final ready = await _ready();
    if (ready case Err(:final failure)) return Err(failure);
    final uid = (ready as Ok<AuthUser>).value.uid;
    if (info.schemaVersion > NepnhaArchiveService.schemaVersion) {
      return const Err(SchemaTooNew());
    }
    final b = BytesBuilder(copy: false);
    try {
      for (var i = 0; i < info.chunkCount; i++) {
        final part = await _t(_store.readChunk(uid, info.id, i));
        if (part == null) return const Err(BackupIncomplete());
        b.add(part);
      }
    } catch (error) {
      return Err(_storeFailure(error));
    }
    final packed = b.takeBytes();
    if (packed.length != info.sizeBytes ||
        sha256.convert(packed).toString() != info.sha256) {
      return const Err(BackupIncomplete());
    }
    try {
      final j =
          jsonDecode(utf8.decode(gzip.decode(packed))) as Map<String, dynamic>;
      final v = j['schemaVersion'] as int;
      if (v > NepnhaArchiveService.schemaVersion) {
        return const Err(SchemaTooNew());
      }
      return Ok(snapshotFromJson(j['family'] as Map<String, dynamic>));
    } catch (_) {
      return const Err(BackupIncomplete());
    }
  }

  /// 9.3 AC2: các phần → tài liệu mô tả → users/{uid}. Công khai cho xóa tài khoản.
  /// Không phụ thuộc phân tích manifest: quét cả id thô, bản ghi dở và 3 slot.
  Future<Result<void>> deleteAllBackups(String uid) async {
    try {
      final ids = <String>{
        ...await _t(_store.rawBackupIds(uid)),
        for (final p in await _t(_store.pending(uid)))
          if (isSafeBackupId(p)) p,
        ..._slots,
      };
      for (final id in ids) {
        await _t(_store.deleteBackup(uid, id));
      }
      await _t(_store.deleteUser(uid));
      return const Ok(null);
    } catch (error) {
      return Err(_storeFailure(error));
    }
  }
}

/// Id bản sao lưu an toàn để dùng làm tên tài liệu Firestore.
bool isSafeBackupId(String id) =>
    id.isNotEmpty &&
    id.length <= 1500 &&
    !id.contains('/') &&
    id != '.' &&
    id != '..' &&
    !RegExp(r'^__.*__$').hasMatch(id);

/// Bản Firestore của [BackupStore].
class FirestoreBackupStore implements BackupStore {
  FirebaseFirestore get _db {
    if (!firebaseReady) throw StateError('firebase-chua-san-sang');
    return FirebaseFirestore.instance;
  }

  DocumentReference<Map<String, dynamic>> _user(String uid) =>
      _db.collection('users').doc(uid);
  CollectionReference<Map<String, dynamic>> _backups(String uid) =>
      _user(uid).collection('backups');
  CollectionReference<Map<String, dynamic>> _chunks(String uid, String id) =>
      _backups(uid).doc(id).collection('chunks');

  static const _server = GetOptions(source: Source.server);

  @override
  Future<void> ping(String uid) => _user(uid).get(_server);

  @override
  Future<void> markPending(
    String uid,
    String id, {
    required String name,
  }) async {
    final exists = (await _user(uid).get(_server)).exists;
    await _user(uid).set({
      'displayName': name,
      if (!exists) 'createdAt': FieldValue.serverTimestamp(),
      'pending': FieldValue.arrayUnion([id]),
    }, SetOptions(merge: true));
  }

  @override
  Future<void> clearPending(String uid, String id) => _user(uid).set({
    'pending': FieldValue.arrayRemove([id]),
  }, SetOptions(merge: true));

  @override
  Future<List<String>> pending(String uid) async {
    final d = await _user(uid).get(_server);
    final l = d.data()?['pending'];
    return [
      if (l is List)
        for (final e in l)
          if (e is String && isSafeBackupId(e)) e,
    ];
  }

  @override
  Future<void> writeChunk(String uid, String id, int i, Uint8List data) =>
      _chunks(uid, id).doc('$i').set({'data': Blob(data)});

  @override
  Future<void> writeManifest(String uid, BackupInfo info) =>
      _backups(uid).doc(info.id).set(info.toMap());

  @override
  Future<List<BackupInfo>> list(String uid) async {
    final q = await _backups(uid)
        .orderBy('createdAt', descending: true)
        .get(_server);
    final out = <BackupInfo>[];
    for (final d in q.docs) {
      try {
        out.add(BackupInfo.fromMap(d.id, d.data()));
      } catch (_) {
        // Manifest hỏng: bỏ qua, không làm hỏng cả danh sách.
      }
    }
    return out;
  }

  @override
  Future<List<String>> rawBackupIds(String uid) async => [
    for (final d in (await _backups(uid).get(_server)).docs) d.id,
  ];

  @override
  Future<Uint8List?> readChunk(String uid, String id, int i) async {
    final d = await _chunks(uid, id).doc('$i').get(_server);
    return (d.data()?['data'] as Blob?)?.bytes;
  }

  @override
  Future<void> deleteBackup(String uid, String id) async {
    for (final d in (await _chunks(uid, id).get(_server)).docs) {
      await d.reference.delete();
    }
    await _backups(uid).doc(id).delete();
  }

  @override
  Future<void> deleteUser(String uid) => _user(uid).delete();
}
