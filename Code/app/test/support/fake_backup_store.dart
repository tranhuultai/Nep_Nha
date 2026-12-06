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

  /// Ghi tài liệu mô tả thất bại (mạng đứt đúng lúc ghi manifest).
  bool failManifestWrite = false;

  /// Chạy đầu mỗi `writeChunk` (sau kiểm mạng): test dùng Completer để chặn
  /// một lần ghi, dựng kịch bản đồng thời một cách xác định.
  Future<void> Function(String uid, String id, int i)? onWriteChunk;

  /// Nhật ký lệnh (kiểm thứ tự, kiểm không gọi `list`).
  int listCalls = 0;
  final writeLog = <String>[];
  final deleteCalls = <String>[];
  final clearCalls = <String>[];

  /// `list()` ném đúng một lần (mạng chập chờn), rồi hoạt động bình thường (L9).
  bool failListOnce = false;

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
    writeLog.add('markPending:$id');
    final m = (docs[_u(uid)] as Map<String, Object>?) ?? {'createdAt': 'now'};
    docs[_u(uid)] = {
      ...m,
      'displayName': name,
      'pending': <Object?>[...?(m['pending'] as List?), id],
    };
  }

  @override
  Future<void> clearPending(String uid, String id) async {
    _net();
    clearCalls.add(id);
    final m = docs[_u(uid)] as Map<String, Object>?;
    if (m == null) return;
    docs[_u(uid)] = {
      ...m,
      'pending': <Object?>[...(m['pending'] as List)..remove(id)],
    };
  }

  @override
  Future<List<String>> pending(String uid) async {
    _net();
    final m = docs[_u(uid)] as Map<String, Object>?;
    // Như kho thật sau sửa: phần tử không phải chuỗi (gieo qua SDK) bị bỏ qua, không ném.
    final l = m?['pending'];
    return [
      if (l is List)
        for (final e in l)
          if (e is String) e,
    ];
  }

  @override
  Future<void> writeChunk(String uid, String id, int i, Uint8List data) async {
    _net();
    writeLog.add('writeChunk:$id/$i');
    await onWriteChunk?.call(uid, id, i);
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
    writeLog.add('writeManifest:${info.id}');
    if (failManifestWrite) throw StateError('mat-mang-khi-ghi-manifest');
    docs[_b(uid, info.id)] = info.toMap();
  }

  /// Như `FirestoreBackupStore.list()` thật sau sửa: manifest không phân tích
  /// được (createdAt không ISO, thiếu trường, sai kiểu) bị bỏ qua, không ném.
  @override
  Future<List<BackupInfo>> list(String uid) async {
    _net();
    listCalls++;
    if (failListOnce) {
      failListOnce = false;
      throw StateError('list-chap-chon');
    }
    final prefix = '${_u(uid)}/backups/';
    final out = <BackupInfo>[];
    for (final MapEntry(:key, :value) in docs.entries) {
      if (!key.startsWith(prefix) ||
          key.substring(prefix.length).contains('/')) {
        continue;
      }
      try {
        out.add(
          BackupInfo.fromMap(
            key.substring(prefix.length),
            value as Map<String, dynamic>,
          ),
        );
      } catch (_) {
        // Manifest hỏng: bỏ qua.
      }
    }
    return out..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  /// Chỉ liệt kê id tài liệu `backups/*`, KHÔNG phân tích nội dung (như
  /// `collection.get()` trên kho thật). Phần mồ côi không có manifest không hiện ở đây.
  @override
  Future<List<String>> rawBackupIds(String uid) async {
    _net();
    final prefix = '${_u(uid)}/backups/';
    return [
      for (final k in docs.keys)
        if (k.startsWith(prefix) && !k.substring(prefix.length).contains('/'))
          k.substring(prefix.length),
    ];
  }

  @override
  Future<Uint8List?> readChunk(String uid, String id, int i) async {
    _net();
    return docs['${_b(uid, id)}/chunks/$i'] as Uint8List?;
  }

  @override
  Future<void> deleteBackup(String uid, String id) async {
    _net();
    deleteCalls.add(id);
    docs.removeWhere((k, _) => k.startsWith('${_b(uid, id)}/chunks/'));
    docs.remove(_b(uid, id));
  }

  @override
  Future<void> deleteUser(String uid) async {
    _net();
    docs.remove(_u(uid));
  }

  /// Gieo manifest tùy ý (hỏng/thiếu/sai kiểu) thẳng vào `backups/{id}`, như
  /// khi ai đó ghi qua SDK. `list()` bỏ qua loại này còn `rawBackupIds` vẫn thấy.
  void seedRawManifest(String uid, String id, Map<String, Object?> data) =>
      docs[_b(uid, id)] = <String, Object?>{...data};

  /// Gieo một phần dữ liệu (kể cả phần mồ côi không có manifest).
  void seedChunk(String uid, String id, int i, [List<int> bytes = const [7]]) =>
      docs['${_b(uid, id)}/chunks/$i'] = Uint8List.fromList(bytes);

  /// Gieo `users/{uid}` với `pending` chứa phần tử bất kỳ (không chỉ chuỗi).
  void seedPendingRaw(String uid, List<Object?> pending) =>
      docs[_u(uid)] = <String, Object>{
        'createdAt': 'now',
        'displayName': 'x',
        'pending': pending,
      };

  /// Mọi tài liệu dưới `users/{uid}` (TC06).
  Iterable<String> under(String uid) =>
      docs.keys.where((k) => k == _u(uid) || k.startsWith('${_u(uid)}/'));
}
