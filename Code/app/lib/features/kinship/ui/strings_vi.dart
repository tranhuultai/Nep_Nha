/// Chuỗi giao diện tiếng Việt của tính năng Xưng hô (ADR-007).
abstract final class KinshipStrings {
  static const title = 'Cách xưng hô';
  static const loading = 'Đang tải gia phả…';
  static const empty =
      'Gia phả chưa có ai. Hãy thêm người vào gia phả trước khi xem cách xưng hô.';
  static const fromLabel = 'Người gọi';
  static const toLabel = 'Người được gọi';
  static const pick = 'Chọn người';
  static const swap = 'Đổi chiều';
  static const regionLabel = 'Theo miền';
  static const north = 'Miền Bắc';
  static const south = 'Miền Nam';
  static const pickBoth = 'Chọn đủ hai người để xem cách gọi.';
  static const samePerson =
      'Hai ô đang chọn cùng một người. Hãy chọn hai người khác nhau.';
  static const unsupported =
      'Ứng dụng chưa hỗ trợ cách xưng hô cho mối quan hệ này.';
  // Bắc: đối chiếu NN&ĐS 183+184 (2011) và 228 (2014), story 7.1 AC2.
  // Nam: gọi kèm thứ (thím Năm, dượng Tư, mợ Út, dượng Út) đối chiếu Ngôn ngữ số 8 (2012), TCKH ĐH Đồng Tháp số 27 (2017)
  // và Từ điển Từ ngữ Nam Bộ (NXB KHXH 2007), 06/12.
  static const noteNorth =
      'Một số cách gọi miền Bắc (cha mẹ, ông bà, cụ, bác, chú, cô, cậu, dì, thím, mợ, anh chị họ, '
      'con dâu, cháu) đã đối chiếu với bài nghiên cứu về xưng hô; các cách gọi khác chưa đối chiếu. '
      'Mỗi nhà, mỗi vùng có thể gọi khác; nên hỏi người lớn trong họ.';
  static const noteSouth =
      'Cách gọi miền Nam kèm thứ (thím Năm, dượng Tư, mợ Út, dượng Út) đã đối chiếu với nghiên cứu và từ điển '
      'từ ngữ Nam Bộ; các cách gọi khác chưa đối chiếu. '
      'Mỗi nhà, mỗi vùng có thể gọi khác; nên hỏi người lớn trong họ.';
  static const unknownName = '(chưa rõ tên)';
  static String calls(String a, String b, String term) => '$a gọi $b là: $term';
  static String relation(String b, String a, String text) =>
      '$b là $text của $a.';
}
