import 'package:nepnha_core/nepnha_core.dart';

import '../controller/death_date_controller.dart';

/// Chuỗi màn Ngày mất (story 2.8, ADR-007).
abstract final class DeathDateStrings {
  static const title = 'Ngày mất';
  static const loading = 'Đang tải…';
  static const person = 'Người đã mất';
  static const noDeceased =
      'Chưa có ai được đánh dấu đã mất. Mở hồ sơ, bỏ chọn "Còn sống" rồi quay lại.';
  static const notFound = 'Không tìm thấy người này.';
  static const current = 'Hiện tại';
  static const solar = 'Dương lịch';
  static const lunar = 'Âm lịch';
  static const yearOnly = 'Chỉ biết năm';
  static const day = 'Ngày';
  static const month = 'Tháng';
  static const year = 'Năm';
  static const leap = 'Tháng nhuận';
  static const regionQuestion =
      'Ngày mất trong 1968–1975: lúc đó người mất ở miền nào?';
  static const north = 'Miền Bắc';
  static const south = 'Miền Nam';
  static const unknownRegion = 'Chưa rõ';
  static const check = 'Đổi ngày';
  static const result = 'Kết quả';
  static const unverified = 'chưa kiểm chứng';
  static const chooseOption =
      'Hai lịch cho hai ngày âm khác nhau. Hãy hỏi gia đình rồi chọn một phương án; chưa chọn thì chưa sinh lịch giỗ.';
  static const estimated =
      'Chỉ biết năm: lưu là ước lượng, chưa sinh lịch giỗ.';
  static const sourceHeading = 'Nguồn';
  static const sourceNone = '— Chưa có nguồn —';
  static const note = 'Ghi chú nguồn (không bắt buộc)';
  static const variant = 'Có dị bản (nguồn khác ghi ngày khác)';
  static const confirmer = 'Người xác nhận';
  static const statusOnSave = 'Trạng thái khi lưu';
  static const save = 'Lưu';
  static const saved = 'Đã lưu ngày mất';
  static const sources = 'Nguồn đã ghi';

  static String source(DateSourceKind k) => switch (k) {
    DateSourceKind.tombstone => 'Bia mộ',
    DateSourceKind.document => 'Giấy tờ',
    DateSourceKind.oral => 'Lời kể',
  };

  static String status(DateStatus s) => switch (s) {
    DateStatus.none => 'Chưa có',
    DateStatus.estimated => 'Ước lượng',
    DateStatus.needsConfirmation => 'Cần xác nhận',
    DateStatus.confirmed => 'Đã xác nhận',
    DateStatus.variant => 'Có dị bản',
  };

  static String calendar(CalendarTz tz) =>
      tz == CalendarTz.utc7 ? 'lịch UTC+7' : 'lịch UTC+8';

  static String lunarDate(LunarDate l) =>
      'ngày ${l.day} tháng ${l.month}${l.isLeap ? ' nhuận' : ''} năm ${canChiOfYear(l.year)} (${l.year}) âm lịch';

  static String option(int i, ConversionOption o, {required bool many}) =>
      '${many ? 'Phương án ${i + 1}: ' : ''}${lunarDate(o.lunarDate)}, ${calendar(o.tz)}';

  static String solarDate(SolarDate d) => '${d.day}/${d.month}/${d.year}';

  static String confirmedBy(String who, DateTime at) {
    final l = at.toLocal();
    return 'Xác nhận bởi $who ngày ${l.day}/${l.month}/${l.year}';
  }

  static String problem(
    DeathInputProblem p, {
    int? day,
    int? month,
    int? year,
    bool leap = false,
  }) => switch (p) {
    DeathInputProblem.missing => 'Hãy nhập đủ ngày, tháng, năm.',
    DeathInputProblem.solarMonth ||
    DeathInputProblem.lunarMonth => 'Tháng phải từ 1 đến 12.',
    DeathInputProblem.solarDay =>
      'Ngày $day/$month/$year không có trên dương lịch: tháng $month năm $year chỉ có ${DateTime.utc(year!, month! + 1, 0).day} ngày.',
    DeathInputProblem.lunarDay => 'Ngày âm lịch chỉ từ 1 đến 30.',
    DeathInputProblem.lunarDayNotInMonth =>
      'Tháng $month${leap ? ' nhuận' : ''} âm năm $year là tháng thiếu (29 ngày), không có ngày $day.',
    DeathInputProblem.leapMonthNotInYear =>
      'Năm $year âm lịch không có tháng $month nhuận.',
    DeathInputProblem.outOfRange =>
      'Ứng dụng chỉ đổi được ngày trong khoảng năm 1900–2100.',
  };
}
