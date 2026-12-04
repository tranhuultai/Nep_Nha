import 'dart:convert';

import 'package:drift/drift.dart' show TypeConverter;
import 'package:nepnha_core/nepnha_core.dart' show SolarDate;

/// `SolarDate` <-> TEXT `YYYY-MM-DD` (PKG-D1-CP2 §5, ADR-007).
///
/// `fromSql` chỉ nhận đúng khuôn ASCII, tháng 1..12, ngày 1..31. Không kiểm lịch thật
/// (30/02...): việc đó thuộc bộ đổi lịch (story 2.1). Giá trị hỏng ném [FormatException].
class SolarDateConverter extends TypeConverter<SolarDate, String> {
  SolarDateConverter();

  static final RegExp _pattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

  @override
  SolarDate fromSql(String fromDb) {
    final m = _pattern.firstMatch(fromDb);
    if (m == null) {
      throw FormatException('Ngày dương lưu không đúng khuôn YYYY-MM-DD', fromDb);
    }
    final year = int.parse(m.group(1)!);
    final month = int.parse(m.group(2)!);
    final day = int.parse(m.group(3)!);
    if (month < 1 || month > 12 || day < 1 || day > 31) {
      throw FormatException('Ngày dương lưu ngoài phạm vi (tháng 1..12, ngày 1..31)', fromDb);
    }
    return SolarDate(year, month, day);
  }

  @override
  String toSql(SolarDate value) {
    // Đối xứng với fromSql: không ghi chuỗi mà fromSql sẽ từ chối (apply rollback -> Err).
    if (value.year < 0 || value.year > 9999) {
      throw FormatException('Năm dương ngoài phạm vi 0..9999, không lưu được', '${value.year}');
    }
    if (value.month < 1 || value.month > 12 || value.day < 1 || value.day > 31) {
      throw FormatException(
        'Ngày dương ngoài phạm vi (tháng 1..12, ngày 1..31), không lưu được',
        '${value.year}-${value.month}-${value.day}',
      );
    }
    return '${value.year.toString().padLeft(4, '0')}-'
        '${value.month.toString().padLeft(2, '0')}-'
        '${value.day.toString().padLeft(2, '0')}';
  }
}

/// `DateTime` <-> TEXT ISO-8601 UTC (ADR-007).
///
/// `toSql` luôn quy về UTC (kết thúc `Z`). `fromSql` trả `DateTime` UTC; chuỗi có offset
/// được quy về UTC, chuỗi không có múi giờ bị từ chối ([FormatException]).
class UtcDateTimeConverter extends TypeConverter<DateTime, String> {
  UtcDateTimeConverter();

  static final RegExp _pattern = RegExp(
    r'^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2}):(\d{2})(?:\.\d{1,6})?(?:Z|[+-](\d{2}):(\d{2}))$',
  );

  @override
  DateTime fromSql(String fromDb) {
    final m = _pattern.firstMatch(fromDb);
    if (m == null) {
      throw FormatException('Thời điểm lưu không phải ISO-8601 có múi giờ (Z hoặc ±hh:mm)', fromDb);
    }
    final year = int.parse(m.group(1)!);
    final month = int.parse(m.group(2)!);
    final day = int.parse(m.group(3)!);
    final hour = int.parse(m.group(4)!);
    final minute = int.parse(m.group(5)!);
    final second = int.parse(m.group(6)!);
    final offsetHour = m.group(7) == null ? 0 : int.parse(m.group(7)!);
    final offsetMinute = m.group(8) == null ? 0 : int.parse(m.group(8)!);

    final validDate = month >= 1 &&
        month <= 12 &&
        day >= 1 &&
        DateTime.utc(year, month, day).day == day; // ngày nằm đúng trong tháng
    if (!validDate ||
        hour > 23 ||
        minute > 59 ||
        second > 59 ||
        offsetHour > 23 ||
        offsetMinute > 59) {
      throw FormatException('Thời điểm lưu ngoài phạm vi hợp lệ', fromDb);
    }
    return DateTime.parse(fromDb).toUtc();
  }

  @override
  String toSql(DateTime value) {
    final utc = value.toUtc();
    // Năm ngoài 0..9999 sinh chuỗi có dấu (+/-) mà fromSql từ chối: chặn ngay lúc ghi.
    if (utc.year < 0 || utc.year > 9999) {
      throw FormatException('Năm UTC ngoài phạm vi 0..9999, không lưu được', '${utc.year}');
    }
    return utc.toIso8601String();
  }
}

/// `List<String>` <-> TEXT JSON array gọn. `fromSql` từ chối không phải JSON, không phải
/// array hoặc có phần tử không phải string ([FormatException]).
class StringListJsonConverter extends TypeConverter<List<String>, String> {
  StringListJsonConverter();

  @override
  List<String> fromSql(String fromDb) {
    final Object? decoded = jsonDecode(fromDb); // FormatException nếu không phải JSON
    if (decoded is! List<Object?>) {
      throw FormatException('Danh sách lưu không phải JSON array', fromDb);
    }
    final out = <String>[];
    for (final item in decoded) {
      if (item is! String) {
        throw FormatException('Danh sách lưu có phần tử không phải chuỗi', fromDb);
      }
      out.add(item);
    }
    return out;
  }

  @override
  String toSql(List<String> value) => jsonEncode(value);
}

/// Enum <-> TEXT theo `name` (bền khi đổi thứ tự enum). Khớp chính xác, phân biệt hoa thường.
class EnumNameConverter<T extends Enum> extends TypeConverter<T, String> {
  EnumNameConverter(List<T> values) : _byName = {for (final v in values) v.name: v};

  final Map<String, T> _byName;

  @override
  T fromSql(String fromDb) {
    final value = _byName[fromDb];
    if (value == null) {
      throw FormatException('Tên enum lạ: không thuộc {${_byName.keys.join(', ')}}', fromDb);
    }
    return value;
  }

  @override
  String toSql(T value) => value.name;
}
