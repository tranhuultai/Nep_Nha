import '../kinship/path_finder.dart';
import '../models/family.dart';

/// Danh xưng văn khấn theo thuyết minh §4.6.5: chỉ cha mẹ, ông bà nội, cụ nội.
/// Trả null khi không thuộc các cặp đó hoặc giới tính chưa rõ (không đoán, BR-09).
/// Đối chiếu sách bậc B (story 7.1 AC2, 06/12/2026), mã nguồn trong content/sources.yaml:
/// - Hiển khảo, Hiển tỷ (cha, mẹ): ptcc-vhtt-2006 tr. 172; xuanay-82-2000 tr. 25–26; ncph-7-2024.
/// - Hiển tổ khảo, Hiển tổ tỷ (ông, bà nội): xuanay-82-2000 tr. 25–26; ncph-7-2024.
/// - Hiển tằng tổ khảo, Hiển tằng tổ tỷ (cụ ông, cụ bà): xuanay-82-2000 tr. 25–26; ncph-7-2024 ("hiển Tằng tổ (cố hay cụ)").
///   ptcc-vhtt-2006 tr. 172 khớp thứ bậc (tổ = ông, tằng tổ = cụ) nhưng không ghi chữ "Hiển" trước tổ, tằng tổ.
String? honorificFor(List<KinshipStep> steps, Gender deceasedGender) {
  final up = steps.every(
    (s) => s == KinshipStep.father || s == KinshipStep.mother,
  );
  // Bên nội: bước đầu phải là cha khi từ ông bà trở lên.
  if (!up ||
      steps.isEmpty ||
      steps.length > 3 ||
      (steps.length > 1 && steps.first != KinshipStep.father)) {
    return null;
  }
  final prefix = const ['Hiển', 'Hiển tổ', 'Hiển tằng tổ'][steps.length - 1];
  return switch (deceasedGender) {
    Gender.male => '$prefix khảo',
    Gender.female => '$prefix tỷ',
    _ => null,
  };
}
