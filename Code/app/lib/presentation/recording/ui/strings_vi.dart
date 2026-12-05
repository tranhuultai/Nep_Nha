/// Chuỗi ghi âm lời kể (story 5.2, ADR-007).
abstract final class RecordingStrings {
  static const title = 'Ghi lời kể';
  static const teller = 'Người kể (còn sống)';
  static const subject = 'Kể về ai';
  static const pickBoth =
      'Chọn người kể và người được kể để xem câu hỏi gợi ý.';
  static const noTeller = 'Chưa có ai còn sống trong gia phả để kể.';
  static const noPrompts =
      'Người kể còn nhỏ nên không có câu hỏi gợi ý. Hãy chọn người kể khác.';
  static const missing = 'Nhà còn thiếu';
  static const record = 'Ghi';
  static const stop = 'Dừng và lưu';
  static const recordingNow = 'Đang ghi… Bấm "Dừng và lưu" khi kể xong.';
  static const consentTitle = 'Xin lời đồng ý';
  static const consentOk = 'Bắt đầu ghi';
  static const cancel = 'Hủy';
  static const micDenied =
      'Ứng dụng chưa được dùng micro. Hãy cho phép micro trong Cài đặt của máy rồi bấm Ghi lại.';
  static const nothingRecorded = 'Không ghi được gì. Hãy bấm Ghi lại.';
  static const notSaved =
      'Chưa lưu được lời kể vừa ghi. Bản ghi vẫn được giữ: mở màn Ghi lời kể, bấm "Lưu lại".';
  static const stopFailed =
      'Micro không dừng được nên lời kể vừa ghi không lưu được. Hãy bấm Ghi để ghi lại.';
  static const unsaved = 'Có một lời kể đã ghi nhưng chưa lưu được.';
  static const retry = 'Lưu lại';
  static const discard = 'Bỏ bản ghi';
  static const discardTitle = 'Bỏ lời kể chưa lưu?';
  static const discardBody =
      'Bản ghi này sẽ bị xóa khỏi máy và không lấy lại được.';
  static const interrupted =
      'Ghi âm dừng vì bị gián đoạn (ví dụ có cuộc gọi). Phần đã ghi được lưu.';
  static const saved = 'Đã lưu lời kể';
  static const recorded = 'Lời kể đã ghi';
  static const noneRecorded = 'Chưa có lời kể nào.';
  static const play = 'Nghe lại';
  static const withConsent = 'có lời đồng ý';
  static const fileMissing = 'Không tìm thấy tệp ghi âm này trên máy.';

  static String consentBody(String teller) =>
      'Trước khi kể, mời $teller nói ở đầu bản ghi: "Tôi là $teller, '
      'tôi đồng ý ghi âm lời kể này để con cháu giữ lại." '
      'Bản ghi chỉ lưu trên máy, không tải lên mạng.';

  static String recordedTimes(int n) => 'Đã ghi $n lần';

  static String tile(String teller, String subject) =>
      teller == subject ? '$teller tự kể' : '$teller kể về $subject';

  static String details(DateTime createdAt, int seconds, bool consent) {
    final d = createdAt.toLocal();
    final s = seconds % 60;
    return '${d.day}/${d.month}/${d.year} · ${seconds ~/ 60}:${s < 10 ? '0$s' : s}'
        '${consent ? ' · $withConsent' : ''}';
  }
}
