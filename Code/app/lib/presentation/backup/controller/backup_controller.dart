import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/presentation/auth/controller/auth_providers.dart';
import 'package:nepnha/services/backup_service.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'backup_controller.g.dart';

/// Firestore thật; test thay bằng kho giả.
@Riverpod(keepAlive: true)
BackupStore backupStore(Ref ref) => FirestoreBackupStore();

@riverpod
BackupService backupService(Ref ref) => BackupService(
  ref.watch(backupStoreProvider),
  ref.watch(authServiceProvider),
);

typedef BackupState = ({
  bool busy,
  List<BackupInfo>? backups,
  NepNhaFailure? error,
  String? notice,
});

/// Màn Sao lưu (story 9.1): danh sách bản trên máy chủ, sao lưu, khôi phục.
@riverpod
class BackupController extends _$BackupController {
  @override
  BackupState build() {
    Future.microtask(refresh);
    return (busy: true, backups: null, error: null, notice: null);
  }

  BackupService get _s => ref.read(backupServiceProvider);

  Future<void> refresh() async {
    state = (busy: true, backups: state.backups, error: null, notice: null);
    final r = await _s.list();
    if (!ref.mounted) return;
    state = switch (r) {
      Ok(:final value) => (
        busy: false,
        backups: value,
        error: null,
        notice: null,
      ),
      Err(:final failure) => (
        busy: false,
        backups: null,
        error: failure,
        notice: null,
      ),
    };
  }

  Future<void> backupNow(String doneNotice) async {
    state = (busy: true, backups: state.backups, error: null, notice: null);
    final s = await ref.read(familyRepositoryProvider).exportSnapshot();
    final r = await _s.backup(s);
    if (!ref.mounted) return;
    if (r case Err(:final failure)) {
      state = (
        busy: false,
        backups: state.backups,
        error: failure,
        notice: null,
      );
      return;
    }
    await refresh();
    if (!ref.mounted) return;
    state = (
      busy: false,
      backups: state.backups,
      error: state.error,
      notice: doneNotice,
    );
  }

  /// Người dùng đã xác nhận: đọc bản, kiểm rồi thay toàn bộ dữ liệu trên máy.
  Future<void> restore(BackupInfo b, String doneNotice) async {
    state = (busy: true, backups: state.backups, error: null, notice: null);
    final r = await _s.restore(b);
    final saved = switch (r) {
      Ok(:final value) =>
        await ref.read(familyRepositoryProvider).replaceAll(value),
      Err(:final failure) => Err<void>(failure),
    };
    if (!ref.mounted) return;
    state = switch (saved) {
      Ok() => (
        busy: false,
        backups: state.backups,
        error: null,
        notice: doneNotice,
      ),
      Err(:final failure) => (
        busy: false,
        backups: state.backups,
        error: failure,
        notice: null,
      ),
    };
  }
}
