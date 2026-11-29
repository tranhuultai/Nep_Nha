import '../calendar/can_chi.dart';
import '../calendar/lunar_converter.dart';
import '../kinship/path_finder.dart';
import '../models/content.dart';
import '../models/dates.dart';
import '../models/family.dart';
import '../models/family_snapshot.dart';
import '../result/failures.dart';
import '../result/result.dart';
import 'honorific_rules.dart';

/// Một chỗ trống {{key}} của mẫu văn khấn sau khi điền.
final class RitualField {
  const RitualField({
    required this.key,
    required this.value,
    required this.autoFilled,
    this.note,
  });

  final String key;
  final String value;
  final bool autoFilled;
  final String? note;
}

final class RitualFill {
  const RitualFill({required this.text, required this.fields});

  final String text;
  final Map<String, RitualField> fields;
}

/// Tự điền văn khấn (story 7.2). Ô không chắc thì để trống, không đoán (BR-09).
final class RitualService {
  RitualService(this._snapshot);

  final FamilySnapshot _snapshot;

  static const _unconfirmed = 'cần người am hiểu xác nhận';

  Result<RitualFill> fillRitual(
    RitualTemplate template,
    String worshipperId,
    String deceasedId,
    SolarDate today,
  ) {
    final byId = {for (final p in _snapshot.persons) p.id: p};
    final worshipper = byId[worshipperId], deceased = byId[deceasedId];
    if (worshipper == null || deceased == null) {
      final missing = worshipper == null ? worshipperId : deceasedId;
      return Err(Unknown('Không có người $missing'));
    }
    final LunarDate lunar;
    try {
      lunar = toLunar(today, CalendarTz.utc7);
    } on RangeError {
      return const Err(
        InvalidLunarDate(InvalidLunarDateReason.outOfSupportedRange),
      );
    }

    RitualField auto(String key, String value) =>
        RitualField(key: key, value: value, autoFilled: value != '');
    RitualField name(String key, Person p) =>
        auto(key, p.isUnknownName ? '' : p.fullName);

    final hon = switch (KinshipPathFinder(_snapshot)
        .findPath(worshipperId, deceasedId)) {
      Ok(:final value) => honorificFor(value, deceased.gender),
      Err() => null,
    };

    final month = '${lunar.month}${lunar.isLeap ? ' nhuận' : ''}';
    final fields = {
      for (final f in [
        auto('ngay_am', 'ngày ${lunar.day} tháng $month'),
        auto('can_chi', canChiOfYear(lunar.year).toString()),
        name('tin_chu', worshipper),
        auto('noi_o', ''), // Person chưa có trường nơi ở.
        hon != null
            ? auto('danh_xung', hon)
            : const RitualField(
                key: 'danh_xung',
                value: '',
                autoFilled: false,
                note: _unconfirmed,
              ),
        name('ho_ten_nguoi_duoc_cung', deceased),
      ])
        f.key: f,
    };
    final text = template.body.replaceAllMapped(
      RegExp(r'\{\{(\w+)\}\}'),
      (m) => fields[m[1]]?.value ?? m[0]!,
    );
    return Ok(RitualFill(text: text, fields: fields));
  }
}
