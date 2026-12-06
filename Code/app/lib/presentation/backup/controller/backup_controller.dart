import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/presentation/auth/controller/auth_providers.dart';
import 'package:nepnha/services/backup_service.dart';
import 'package:nepnha/app/dependency_injection/media_storage_providers.dart';
import 'package:nepnha/services/restore_grace.dart';
import 'package:nepnha/services/restore_merge.dart';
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

  void _fail(NepNhaFailure failure) {
    state = (busy: false, backups: state.backups, error: failure, notice: null);
  }

  Future<bool> _hasFileConflict(RestorePlan plan) async {
    final media = ref.read(mediaStorageProvider);
    for (final path in plan.unverifiedPaths.toSet()) {
      if (await media.exists(path)) return true;
    }
    return false;
  }

  /// Bước 1: đọc, kiểm bản sao lưu rồi lập kế hoạch giữ ghi âm/ảnh hiện có.
  /// Chưa ghi gì và chưa bật ân hạn. Lỗi (kể cả vi phạm toàn vẹn) → `error`, null.
  Future<RestorePlan?> prepareRestore(BackupInfo b) async {
    state = (busy: true, backups: state.backups, error: null, notice: null);
    try {
      final r = await _s.restore(b);
      if (!ref.mounted) return null;
      switch (r) {
        case Err(:final failure):
          _fail(failure);
          return null;
        case Ok(:final value):
          final current = ref.read(familyRepositoryProvider).snapshot();
          final plan = planRestore(current, value);
          final problem = plan.integrityProblem;
          if (problem != null) {
            _fail(Unknown(problem));
            return null;
          }
          final conflict = await _hasFileConflict(plan);
          if (!ref.mounted) return null;
          if (conflict) {
            _fail(const Unknown(RestoreFileConflict()));
            return null;
          }
          state = (
            busy: false,
            backups: state.backups,
            error: null,
            notice: null,
          );
          return plan;
      }
    } catch (e) {
      if (ref.mounted) _fail(Unknown(e));
      return null;
    }
  }

  /// Bước 2 (đã xác nhận): bật ân hạn TRƯỚC, rồi ghi bản đã gộp.
  Future<void> applyRestore(RestorePlan plan, String doneNotice) async {
    state = (busy: true, backups: state.backups, error: null, notice: null);
    final Result<void> saved;
    try {
      final repo = ref.read(familyRepositoryProvider);
      if (plan.wouldLoseLinks || plan.original != repo.snapshot()) {
        _fail(const Unknown('Kế hoạch khôi phục không còn an toàn.'));
        return;
      }
      await ref.read(restoreGraceProvider).start(DateTime.now());
      if (!ref.mounted) return;
      final conflict = await _hasFileConflict(plan);
      if (!ref.mounted) return;
      if (conflict || plan.original != repo.snapshot()) {
        _fail(const Unknown('Gia phả đã thay đổi.'));
        return;
      }
      saved = await repo.replaceAll(plan.merged);
    } catch (e) {
      if (ref.mounted) _fail(Unknown(e));
      return;
    }
    if (!ref.mounted) return;
    switch (saved) {
      case Ok():
        state = (
          busy: false,
          backups: state.backups,
          error: null,
          notice: doneNotice,
        );
      case Err(:final failure):
        _fail(failure);
    }
  }
}
