/// Chuỗi giao diện tiếng Việt của tính năng Phong tục (ADR-007).
abstract final class CustomsStrings {
  static const title = 'Phong tục Việt Nam';
  static const searchHint = 'Tìm phong tục, có dấu hoặc không dấu';
  static const allTopics = 'Tất cả';

  /// slug (cột card.topic) -> nhãn.
  static const topics = {
    'tho-cung-to-tien': 'Thờ cúng tổ tiên',
    'van-khan': 'Văn khấn',
    'xung-ho': 'Cách xưng hô',
    'le-vat': 'Lễ vật',
    'ban-tho': 'Bàn thờ',
    'le-tet': 'Lễ tết',
  };

  /// Nhãn chủ đề, gồm cả thẻ ranh giới (không có chip lọc riêng).
  static String topicLabel(String slug) =>
      topics[slug] ?? (slug == 'ranh-gioi' ? 'Giới hạn nội dung' : slug);

  static const qaEntryTitle = 'Hỏi đáp phong tục';
  static const qaEntrySubtitle = 'Câu trả lời đều kèm nguồn kiểm chứng';

  static const loading = 'Đang tải nội dung…';
  static const emptyAll =
      'Chưa có nội dung phong tục nào. Nội dung đang được biên soạn và kiểm chứng.';
  static const emptyNoMatch = 'Không tìm thấy phong tục phù hợp.';

  static String sourceTier(String tier) => 'Nguồn bậc $tier';

  // Chi tiết thẻ
  static const detailTitle = 'Chi tiết phong tục';
  static const sourcesHeading = 'Nguồn kiểm chứng';
  static const regionalHeading = 'Khác biệt theo vùng miền';
  static const revisionsHeading = 'Lịch sử chỉnh sửa';
  static String revisionBy(String by) => 'bởi $by';

  // Hỏi đáp
  static const qaTitle = 'Hỏi đáp phong tục';
  static const qaInputHint = 'Nhập câu hỏi về phong tục';
  static const qaSubmit = 'Hỏi';
  static const qaWithSource = 'Trả lời kèm nguồn';
  static const qaSuggestionsHeading = 'Có phải bạn muốn hỏi:';
  static const qaOpenBoundaryCard = 'Xem giới hạn nội dung của Nếp Nhà';
}
