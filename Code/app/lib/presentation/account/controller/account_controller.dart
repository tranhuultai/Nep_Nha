import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/app/dependency_injection/media_storage_providers.dart';
import 'package:nepnha/domain/repositories/media_storage.dart';
import 'package:nepnha/domain/services/media_path_rules.dart';
import 'package:nepnha/presentation/auth/controller/auth_providers.dart';
import 'package:nepnha/presentation/backup/controller/backup_controller.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'account_controller.g.dart';

/// Kết quả xóa tài khoản: deletedLocalKept = server đã xóa nhưng dữ liệu máy
/// (khi người dùng chọn xóa) chưa xóa được; deletedMediaKept = server và dữ
/// liệu gia phả trên máy đã xóa xong, chỉ còn tệp ảnh/ghi âm chưa xóa hết.
enum DeleteAccountOutcome {
  deleted,
  deletedLocalKept,
  deletedMediaKept,
  failed,
}

typedef AccountState = ({bool busy, NepNhaFailure? error, String? notice});

/// Màn Tài khoản (story 9.3): xác minh email, đăng xuất, xóa tài khoản.
@riverpod
class AccountController extends _$AccountController {
  @override
  AccountState build() => (busy: false, error: null, notice: null);

  /// Chạy [f], cập nhật state (chỉ khi controller còn sống) và trả kết quả
  /// để người gọi không phải đọc lại state sau await.
  Future<Result<void>> _run(
    Future<Result<void>> Function() f,
    String? notice,
  ) async {
    state = (busy: true, error: null, notice: null);
    final r = await f();
    if (ref.mounted) {
      state = switch (r) {
        Ok() => (busy: false, error: null, notice: notice),
        Err(:final failure) => (busy: false, error: failure, notice: null),
      };
    }
    return r;
  }

  Future<void> resend(String notice) =>
      _run(() => ref.read(authServiceProvider).sendVerification(), notice);

  /// Đọc lại trạng thái xác minh; widget cập nhật qua [authUserProvider].
  Future<void> reload() async {
    await _run(() async {
      final r = await ref.read(authServiceProvider).reload();
      return switch (r) {
        Ok() => const Ok(null),
        Err(:final failure) => Err(failure),
      };
    }, null);
    if (ref.mounted) ref.invalidate(authUserProvider);
  }

  Future<void> signOut() => ref.read(authServiceProvider).signOut();

  /// AC2: hỏi lại mật khẩu → các phần → mô tả → `users/{uid}` → tài khoản Auth.
  /// AC4: [wipeLocal] xóa luôn gia phả, ngày giỗ trên máy cùng tệp ảnh, ghi âm
  /// mà gia phả tham chiếu; bước này hỏng thì trả
  /// [DeleteAccountOutcome.deletedLocalKept] (tài khoản đã xóa, máy còn dữ liệu).
  ///
  /// Router có thể đã chuyển màn (controller bị hủy) khi xóa xong, nên mọi phụ
  /// thuộc được đọc trước await đầu tiên.
  Future<DeleteAccountOutcome> deleteAccount(
    String password, {
    required bool wipeLocal,
  }) async {
    final auth = ref.read(authServiceProvider);
    final backup = ref.read(backupServiceProvider);
    final repo = ref.read(familyRepositoryProvider);
    final media = ref.read(mediaStorageProvider);
    final r = await _run(
      () => auth.deleteAccount(password, backup.deleteAllBackups),
      null,
    );
    if (r is Err) return DeleteAccountOutcome.failed;
    if (!wipeLocal) return DeleteAccountOutcome.deleted;
    var dbWiped = false;
    try {
      final s = await repo.exportSnapshot();
      final wiped = await repo.replaceAll(
        FamilySnapshot(
          household: s.household,
          persons: const [],
          marriages: const [],
          deathDates: const [],
          dateSources: const [],
          recordings: const [],
          familyRules: s.familyRules,
          customRules: const [],
        ),
      );
      if (wiped is Err) return DeleteAccountOutcome.deletedLocalKept;
      dbWiped = true;
      // replaceAll không dọn media/ (khôi phục bản sao lưu cần giữ tệp), nên xóa ở đây.
      var filesGone = true;
      // Sau restore, kho có thể chứa cả tệp không còn được tham chiếu.
      // Chỉ quét khi người dùng đã chọn wipeLocal và DB đã xóa thành công.
      final paths = <String>{...mediaPathsOf(s)};
      try {
        if (media is MediaInventory) {
          final listed = await media.listStoredMediaPaths();
          if (listed case Ok<List<String>>(:final value)) {
            paths.addAll(value);
          } else {
            filesGone = false;
          }
        } else {
          // Không thể xác nhận đã xóa hết media mồ côi.
          filesGone = false;
        }
      } on Object {
        filesGone = false;
      }
      for (final path in paths) {
        try {
          if (await media.delete(path) is Err) filesGone = false;
        } on Object {
          filesGone = false; // một tệp lỗi vẫn xóa tiếp các tệp còn lại
        }
      }
      return filesGone
          ? DeleteAccountOutcome.deleted
          : DeleteAccountOutcome.deletedMediaKept;
    } on Object {
      // Lỗi sau khi DB đã xóa xong chỉ còn liên quan tệp media.
      return dbWiped
          ? DeleteAccountOutcome.deletedMediaKept
          : DeleteAccountOutcome.deletedLocalKept;
    }
  }
}
