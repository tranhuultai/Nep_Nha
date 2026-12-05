// Firestore giả trong bộ nhớ cho sao lưu (đường dẫn như architecture §6.2).
import 'dart:typed_data';

import 'package:nepnha/services/backup_service.dart';

class FakeBackupStore implements BackupStore {
  /// Đường dẫn tài liệu → dữ liệu, ví dụ `users/u1/backups/9/chunks/0`.
  final docs = <String, Object>{};
  bool offline = false;

  /// Mất mạng sau khi ghi được bấy nhiêu phần (TC04).
  int? failAfterChunks;
  int _written = 0;

  void _net() {
    if (offline) throw StateError('mat-mang');
  }

  String _u(String uid) => 'users/$uid';
  String _b(String uid, String id) => '${_u(uid)}/backups/$id';

  @override
  Future<void> ping(String uid) async => _net();

  @override
  Future<void> markPending(
    String uid,
    String id, {
    required String name,
  }) async {
    _net();
    final m = (docs[_u(uid)] as Map<String, Object>?) ?? {'createdAt': 'now'};
    docs[_u(uid)] = {
      ...m,
      'displayName': name,
      'pending': [...?(m['pending'] as List<String>?), id],
    };
  }

  @override
  Future<void> clearPending(String uid, String id) async {
    _net();
    final m = docs[_u(uid)] as Map<String, Object>?;
    if (m == null) return;
    docs[_u(uid)] = {
      ...m,
      'pending': [...(m['pending'] as List<String>)..remove(id)],
    };
  }

  @override
  Future<List<String>> pending(String uid) async {
    _net();
    final m = docs[_u(uid)] as Map<String, Object>?;
    return [...?(m?['pending'] as List<String>?)];
  }

  @override
  Future<void> writeChunk(String uid, String id, int i, Uint8List data) async {
    _net();
    if (failAfterChunks != null && _written >= failAfterChunks!) {
      offline = true;
      _net();
    }
    _written++;
    docs['${_b(uid, id)}/chunks/$i'] = Uint8List.fromList(data);
  }

  @override
  Future<void> writeManifest(String uid, BackupInfo info) async {
    _net();
    docs[_b(uid, info.id)] = info.toMap();
  }

  @override
  Future<List<BackupInfo>> list(String uid) async {
    _net();
    final prefix = '${_u(uid)}/backups/';
    return [
      for (final MapEntry(:key, :value) in docs.entries)
        if (key.startsWith(prefix) &&
            !key.substring(prefix.length).contains('/'))
          BackupInfo.fromMap(
            key.substring(prefix.length),
            value as Map<String, dynamic>,
          ),
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  @override
  Future<Uint8List?> readChunk(String uid, String id, int i) async {
    _net();
    return docs['${_b(uid, id)}/chunks/$i'] as Uint8List?;
  }

  @override
  Future<void> deleteBackup(String uid, String id) async {
    _net();
    docs.removeWhere((k, _) => k.startsWith('${_b(uid, id)}/chunks/'));
    docs.remove(_b(uid, id));
  }

  @override
  Future<void> deleteUser(String uid) async {
    _net();
    docs.remove(_u(uid));
  }

  /// Mọi tài liệu dưới `users/{uid}` (TC06).
  Iterable<String> under(String uid) =>
      docs.keys.where((k) => k == _u(uid) || k.startsWith('${_u(uid)}/'));
}
