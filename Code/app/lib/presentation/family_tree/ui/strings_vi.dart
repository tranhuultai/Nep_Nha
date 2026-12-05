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
  // Cửu tộc: kỵ, cụ, ông bà, cha mẹ, tôi, con, cháu, chắt, chút, chít.
  static const _above = ['cha mẹ', 'ông bà', 'cụ', 'kỵ'];
  static const _below = ['con', 'cháu', 'chắt', 'chút', 'chít'];
  static String generation(int g) => g == 0
      ? 'Đời của tôi'
      : g > 0
      ? (g <= _above.length ? 'Đời ${_above[g - 1]}' : 'Trên tôi $g đời')
      : (-g <= _below.length ? 'Đời ${_below[-g - 1]}' : 'Dưới tôi ${-g} đời');
  static String branch(String b) => 'Nhánh $b';
}
