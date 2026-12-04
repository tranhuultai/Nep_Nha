import 'package:nepnha/data/models/family_state.dart';
import 'package:nepnha/data/stores/family_store.dart';
import 'package:nepnha/domain/repositories/family_repository.dart';
import 'package:nepnha_core/nepnha_core.dart';

/// Tên cũ của [StoreFamilyRepository] (tương thích ngược CP1; không phải lớp thứ hai).
typedef InMemoryFamilyRepository = StoreFamilyRepository;

/// [FamilyRepository] trên [FamilyStore].
final class StoreFamilyRepository implements FamilyRepository {
  StoreFamilyRepository(this._store);

  final FamilyStore _store;

  @override
  FamilySnapshot snapshot() => _store.snapshot;

  @override
  Stream<FamilySnapshot> watch() => _store.watchSnapshot((s) => s);

  @override
  Future<FamilySnapshot> exportSnapshot() async => _store.snapshot;

  @override
  Future<Result<void>> replaceAll(FamilySnapshot s) => _store.commit(
    // Truyền lại CHÍNH snapshot hiện hành vẫn phải kiểm toàn vẹn và phát một lần
    // như CP1: store coi `identical` là không đổi nên dùng bản sao cùng giá trị.
    (c) =>
        FamilyState(identical(s, c.snapshot) ? s.copyWith() : s, c.reminders),
  );
}
