import 'package:drift/drift.dart';

/// Bước nâng cấp bổ sung (lớp con/test cung cấp); ở v1 production không dùng.
typedef FamilyUpgradeStep = Future<void> Function(Migrator m, int from, int to);

/// Ném khi tệp CSDL do bản app mới hơn tạo (`user_version` [from] > `schemaVersion` [to] của app).
final class FamilySchemaTooNew implements Exception {
  const FamilySchemaTooNew({required this.from, required this.to});

  final int from;
  final int to;

  @override
  String toString() => 'FamilySchemaTooNew(from: $from, to: $to)';
}

/// Chiến lược migration của `family.db` (ADR-003); [db].schemaVersion là phiên bản đích.
///
/// - onCreate: tạo mọi bảng rồi chèn đúng một hàng `meta(schema_version)`.
/// - onUpgrade: `from > to` → ném [FamilySchemaTooNew] trước mọi việc khác (drift gọi
///   onUpgrade cả khi hạ cấp); nếu không chạy các bậc nâng cấp, [onUpgradeStep],
///   rồi cập nhật `meta.schema_version`. Bước nào ném thì ném lại (`user_version` không đổi).
/// - beforeOpen: bật khóa ngoại mỗi lần mở kết nối.
MigrationStrategy buildFamilyMigration(
  GeneratedDatabase db, {
  FamilyUpgradeStep? onUpgradeStep,
}) => MigrationStrategy(
  onCreate: (m) async {
    await m.createAll();
    await db.customStatement(
      'INSERT INTO meta (schema_version) VALUES (?)',
      [db.schemaVersion],
    );
  },
  onUpgrade: (m, from, to) async {
    if (from > to) throw FamilySchemaTooNew(from: from, to: to);
    // Các bậc nâng cấp theo phiên bản (`if (from < 2) ...`) thêm ở đây; v1: chưa có.
    if (onUpgradeStep != null) await onUpgradeStep(m, from, to);
    await db.customStatement('UPDATE meta SET schema_version = ?', [to]);
  },
  beforeOpen: (details) async {
    // SQLite tắt khóa ngoại theo mặc định; bật mỗi lần mở kết nối (ADR-003).
    await db.customStatement('PRAGMA foreign_keys = ON');
  },
);
