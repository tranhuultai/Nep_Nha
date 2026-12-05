// Kho gia đình giả lập lỗi cho test (story 9.3 fix PR #58): bọc kho thật,
// có công tắc làm replaceAll trả Err / ném lỗi, exportSnapshot ném lỗi, và đếm
// số lần gọi replaceAll. Chỉ được import từ test.
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/data/repositories/store_family_repository.dart';
import 'package:nepnha/domain/repositories/family_repository.dart';
import 'package:nepnha_core/nepnha_core.dart';

/// Cách [FailingFamilyRepository.replaceAll] cư xử.
enum ReplaceAllMode {
  /// Chuyển thẳng cho kho thật.
  passThrough,

  /// Trả `Err(Unknown(...))`, KHÔNG đụng dữ liệu.
  returnsErr,

  /// Ném `StateError`, KHÔNG đụng dữ liệu.
  throwsError,
}

class FailingFamilyRepository implements FamilyRepository {
  FailingFamilyRepository({
    this.replaceAllMode = ReplaceAllMode.passThrough,
    this.exportThrows = false,
  });

  ReplaceAllMode replaceAllMode;

  /// `true`: [exportSnapshot] ném `StateError`.
  bool exportThrows;

  /// Số lần [replaceAll] được gọi (kể cả khi giả lập lỗi).
  int replaceAllCalls = 0;

  /// Kho thật, được gán khi provider được dựng; đọc dữ liệu máy qua đây
  /// (không qua [exportSnapshot], vì có thể đang bị cho ném).
  late FamilyRepository inner;

  /// Thay `familyRepositoryProvider` bằng bản bọc này (đặt trong `overrides`).
  Override get providerOverride => familyRepositoryProvider.overrideWith((ref) {
    inner = StoreFamilyRepository(ref.watch(familyStoreProvider));
    return this;
  });

  @override
  FamilySnapshot snapshot() => inner.snapshot();

  @override
  Stream<FamilySnapshot> watch() => inner.watch();

  @override
  Future<FamilySnapshot> exportSnapshot() async {
    if (exportThrows) throw StateError('export-nem-loi');
    return inner.exportSnapshot();
  }

  @override
  Future<Result<void>> replaceAll(FamilySnapshot s) async {
    replaceAllCalls++;
    switch (replaceAllMode) {
      case ReplaceAllMode.passThrough:
        return inner.replaceAll(s);
      case ReplaceAllMode.returnsErr:
        return const Err<void>(Unknown('replaceAll-tra-loi'));
      case ReplaceAllMode.throwsError:
        throw StateError('replaceAll-nem-loi');
    }
  }
}
