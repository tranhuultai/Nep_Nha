import 'package:nepnha_core/nepnha_core.dart';

/// Kho thông tin nhà (household), nếp nhà và quy ước riêng.
abstract interface class FamilyRulesRepository {
  /// Household duy nhất của dữ liệu.
  Future<Result<Household>> household();

  /// Phát household ngay khi nghe, rồi mỗi lần đổi.
  Stream<Household> watchHousehold();

  /// Lưu household; làm lệch householdId của nếp nhà/quy ước → `Err`.
  Future<Result<void>> saveHousehold(Household h);

  /// Nếp nhà hiện tại.
  Future<Result<FamilyRules>> rules();

  /// Phát nếp nhà ngay khi nghe, rồi mỗi lần đổi.
  Stream<FamilyRules> watchRules();

  /// Lưu nếp nhà; householdId khác household hiện tại → `Err`.
  Future<Result<void>> saveRules(FamilyRules r);

  /// Phát danh sách quy ước riêng ngay khi nghe, rồi mỗi lần đổi.
  Stream<List<CustomRule>> watchCustomRules();

  /// Thêm hoặc cập nhật tại chỗ; householdId khác household hiện tại → `Err`.
  Future<Result<void>> saveCustomRule(CustomRule c);

  /// Xóa quy ước theo id; không có vẫn `Ok`.
  Future<Result<void>> deleteCustomRule(String id);
}
