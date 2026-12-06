import 'dart:io' show Directory;

import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/app/dependency_injection/media_storage_providers.dart';
import 'package:nepnha/data/models/family_state.dart';
import 'package:nepnha/data/stores/persistent_family_store.dart';
import 'package:nepnha/infrastructure/database/family_dao.dart';
import 'package:nepnha/infrastructure/database/family_database.dart';
import 'package:nepnha/infrastructure/database/migrations/family_migrations.dart';
import 'package:nepnha/infrastructure/storage/file_media_storage.dart';
import 'package:nepnha/data/stores/restore_grace.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart' show Override;

/// Composition root (ADR-003): mở `<dataDirectory>/family.db`, nạp
/// [PersistentFamilyStore] và dựng [FileMediaStorage] dưới [dataDirectory].
///
/// Trả về hai override cho kho gia phả và kho media. Đóng container sẽ đóng DB.
///
/// - [demoSeed] != null (chỉ debug): seed khi DB trống hẳn.
/// - [demoSeed] == null (release): seed mặc định cho gia đình mới (household
///   [newUuid](), tên rỗng, miền Bắc, giờ nhắc 7, không người nào).
/// - DB đã có dữ liệu: không seed lại.
///
/// Lỗi: `FamilySchemaTooNew` → `Err(SchemaTooNew())`; mọi lỗi khác (kể cả
/// [newUuid] ném) → `Err(Unknown)`. Khi lỗi, DB đã mở được đóng, không tạo
/// `media/`, không ghi đè `family.db` đang có.
Future<Result<List<Override>>> bootstrap({
  required Directory dataDirectory,
  required String Function() newUuid,
  FamilyState? demoSeed,
  RestoreGrace? restoreGrace,
  DateTime Function()? now,
}) async {
  FamilyDao? dao;
  try {
    final seed = demoSeed ?? _defaultSeed(newUuid());
    dao = FamilyDao(openFamilyDatabase(dataDirectory));
    final seeded = await PersistentFamilyStore.seedIfEmpty(dao, seed);
    if (seeded is Err<void>) return await _fail(dao, seeded.failure);
    final opened = await PersistentFamilyStore.open(dao);
    if (opened is Err<PersistentFamilyStore>) {
      return await _fail(dao, opened.failure);
    }
    final store = (opened as Ok<PersistentFamilyStore>).value;
    final media = FileMediaStorage(dataDirectory);

    // Q3 (P1): bootstrap chạy trước runApp nên không có thao tác UI nào đang lưu
    // dở. Quét tệp thường dưới media/, rồi dùng snapshot đã nạp để xóa mồ côi.
    // Nếu scan/xóa lỗi, giữ app hoạt động và thử lại ở lần khởi động sau.
    final mediaFiles = await media.listStoredMediaPaths();
    if (mediaFiles is Ok<List<String>>) {
      // Lỗi scan/xóa không ngăn app khởi động; lần bootstrap sau sẽ quét lại.
      // Giữ mọi tệp nếu máy đã từng khôi phục.
      await cleanUpMediaUnlessGrace(
        store: store,
        media: media,
        isProtected: () =>
            restoreGrace?.active((now ?? DateTime.now)()) ??
            containsRestoreMarker(
              dataDirectory.list(followLinks: false).map((entry) => entry.uri),
            ),
        candidates: mediaFiles.value,
      );
    }

    return Ok(<Override>[
      familyStoreProvider.overrideWith((ref) {
        ref.onDispose(store.dispose);
        return store;
      }),
      mediaStorageProvider.overrideWithValue(media),
    ]);
  } catch (e) {
    return _fail(dao, Unknown(e));
  }
}

/// Đóng [dao] (nếu đã mở) rồi trả lỗi đã phân loại.
Future<Err<List<Override>>> _fail(FamilyDao? dao, NepNhaFailure failure) async {
  try {
    await dao?.close();
  } catch (_) {
    // Đóng lỗi không còn gì để khôi phục; vẫn trả lỗi gốc.
  }
  return Err(_isSchemaTooNew(failure) ? const SchemaTooNew() : failure);
}

/// `family.db` do bản app mới hơn tạo. Nền chạy trên isolate nên drift bọc lỗi
/// trong `DriftRemoteException` (không import được ở DI) và chỉ giữ `toString()`
/// của lỗi gốc, nên nhận diện cả dạng đã bọc.
bool _isSchemaTooNew(NepNhaFailure failure) {
  if (failure is! Unknown) return false;
  final cause = failure.cause;
  return cause is FamilySchemaTooNew ||
      (cause != null && cause.toString().startsWith('FamilySchemaTooNew('));
}

/// Dữ liệu mặc định của gia đình mới (release).
FamilyState _defaultSeed(String id) => FamilyState(
  FamilySnapshot(
    household: Household(id: id, name: '', regionDefault: Region.north),
    persons: const [],
    marriages: const [],
    deathDates: const [],
    dateSources: const [],
    recordings: const [],
    familyRules: FamilyRules(
      householdId: id,
      tienThuongEnabled: false,
      reminderHour: 7,
      holidaysEnabled: const [],
    ),
    customRules: const [],
  ),
  const [],
);
