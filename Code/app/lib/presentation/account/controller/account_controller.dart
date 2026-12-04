import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/presentation/auth/controller/auth_providers.dart';
import 'package:nepnha/presentation/backup/controller/backup_controller.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'account_controller.g.dart';

typedef AccountState = ({bool busy, NepNhaFailure? error, String? notice});

/// Màn Tài khoản (story 9.3): xác minh email, đăng xuất, xóa tài khoản.
@riverpod
class AccountController extends _$AccountController {
  @override
  AccountState build() => (busy: false, error: null, notice: null);

  Future<void> _run(Future<Result<void>> Function() f, String? notice) async {
    state = (busy: true, error: null, notice: null);
    final r = await f();
    if (!ref.mounted) return;
    state = switch (r) {
      Ok() => (busy: false, error: null, notice: notice),
      Err(:final failure) => (busy: false, error: failure, notice: null),
    };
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
    ref.invalidate(authUserProvider);
  }

  Future<void> signOut() => ref.read(authServiceProvider).signOut();

  /// AC2: hỏi lại mật khẩu → các phần → mô tả → `users/{uid}` → tài khoản Auth.
  /// AC4: [wipeLocal] xóa luôn gia phả, ngày giỗ trên máy.
  Future<bool> deleteAccount(String password, {required bool wipeLocal}) async {
    final backup = ref.read(backupServiceProvider);
    final repo = ref.read(familyRepositoryProvider);
    await _run(
      () => ref
          .read(authServiceProvider)
          .deleteAccount(password, backup.deleteAllBackups),
      null,
    );
    final ok = state.error == null;
    if (ok && wipeLocal) {
      final s = await repo.exportSnapshot();
      await repo.replaceAll(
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
    }
    return ok;
  }
}
