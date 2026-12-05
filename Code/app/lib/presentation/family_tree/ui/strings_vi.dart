/// Chuỗi màn Gia phả (story 2.6, ADR-007).
abstract final class FamilyTreeStrings {
  static const title = 'Gia phả';
  static const byGeneration = 'Theo đời';
  static const byBranch = 'Theo nhánh';
  static const needsInfo = 'cần bổ sung';
  static const unknownName = 'Chưa rõ tên';
  static const addMember = 'Thêm thành viên';
  static const loading = 'Đang tải gia phả…';
  static const empty =
      'Chưa có ai trong gia phả. Bấm "Thêm thành viên" để bắt đầu.';
  static const unknownGeneration = 'Chưa rõ đời';
  static const self = 'Tôi';
  static const spouse = 'Vợ/chồng';
  static const parents = 'Con của';
  static String generation(int g) => g == 0
      ? 'Đời của tôi'
      : g > 0
      ? 'Đời +$g (bề trên)'
      : 'Đời $g (con cháu)';
  static String branch(String b) => 'Nhánh $b';
}
