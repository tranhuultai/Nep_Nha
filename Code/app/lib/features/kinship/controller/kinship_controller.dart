import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'kinship_controller.g.dart';

/// Gia phả hiện tại, cập nhật khi dữ liệu đổi (hợp đồng CP1 của TV2: watch() phát giá trị hiện có ngay).
@riverpod
Stream<FamilySnapshot> kinshipFamily(Ref ref) =>
    ref.watch(familyReaderProvider).watch();

/// Kết quả xưng hô giữa hai người; null khi chưa chọn đủ hoặc id không có trong gia phả.
/// [region] null: theo miền mặc định của gia đình.
@riverpod
Result<KinshipAddress>? kinshipResult(
  Ref ref, {
  String? fromId,
  String? toId,
  Region? region,
}) {
  final snapshot = ref.watch(kinshipFamilyProvider).value;
  if (snapshot == null || fromId == null || toId == null) return null;
  if (snapshot.personById(fromId) == null ||
      snapshot.personById(toId) == null) {
    return null;
  }
  return KinshipService(snapshot)
      .address(fromId, toId, region ?? snapshot.household.regionDefault);
}
