import '../kinship/path_finder.dart';
import '../models/family.dart';

/// Danh xưng văn khấn theo thuyết minh §4.6.5: chỉ cha mẹ, ông bà nội, cụ nội.
/// Trả null khi không thuộc các cặp đó hoặc giới tính chưa rõ (không đoán, BR-09).
/// Chưa đối chiếu sách bậc B (story 7.1).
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
