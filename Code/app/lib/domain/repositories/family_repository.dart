import 'package:nepnha_core/nepnha_core.dart';

/// Kho dữ liệu gia đình: cài port [FamilyReader] của lõi và thao tác toàn bộ.
abstract interface class FamilyRepository implements FamilyReader {
  /// Snapshot hiện tại.
  @override
  FamilySnapshot snapshot();

  /// Phát snapshot hiện tại ngay khi nghe, rồi mỗi lần đổi.
  @override
  Stream<FamilySnapshot> watch();

  /// Snapshot để sao lưu/xuất tệp.
  Future<FamilySnapshot> exportSnapshot();

  /// Thay toàn bộ dữ liệu; vi phạm toàn vẹn → `Err`, dữ liệu cũ giữ nguyên.
  Future<Result<void>> replaceAll(FamilySnapshot s);
}
