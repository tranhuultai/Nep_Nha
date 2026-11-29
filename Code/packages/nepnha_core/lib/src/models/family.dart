import 'package:equatable/equatable.dart';

import 'dates.dart';

// copyWith kiểu thường: tham số null nghĩa là giữ nguyên, nên không xóa được trường tùy chọn;
// muốn xóa thì tạo đối tượng mới.

enum Gender { male, female, unknown }

final class Household extends Equatable {
  const Household({
    required this.id,
    required this.name,
    required this.regionDefault,
  });

  final String id;
  final String name;
  final Region regionDefault;

  Household copyWith({String? id, String? name, Region? regionDefault}) =>
      Household(
        id: id ?? this.id,
        name: name ?? this.name,
        regionDefault: regionDefault ?? this.regionDefault,
      );

  @override
  List<Object?> get props => [id, name, regionDefault];
}

/// Không có trường sức khỏe hay nguyên nhân mất (NFR-011).
final class Person extends Equatable {
  const Person({
    required this.id,
    required this.fullName,
    this.isUnknownName = false,
    this.gender = Gender.unknown,
    this.fatherId,
    this.motherId,
    this.birthOrder,
    this.birthYear,
    this.hometown,
    this.burialPlace,
    this.biography,
    this.photoPath,
    this.isLiving = true,
    this.isSelf = false,
    this.needsInfo = false,
  });

  final String id;
  final String fullName;
  final bool isUnknownName;
  final Gender gender;
  final String? fatherId;
  final String? motherId;
  final int? birthOrder;
  final int? birthYear;
  final String? hometown;
  final String? burialPlace;
  final String? biography;

  /// Đường dẫn tương đối `media/...`: đường dẫn tuyệt đối hỏng khi khôi phục sang máy khác.
  final String? photoPath;
  final bool isLiving;
  final bool isSelf;
  final bool needsInfo;

  Person copyWith({
    String? id,
    String? fullName,
    bool? isUnknownName,
    Gender? gender,
    String? fatherId,
    String? motherId,
    int? birthOrder,
    int? birthYear,
    String? hometown,
    String? burialPlace,
    String? biography,
    String? photoPath,
    bool? isLiving,
    bool? isSelf,
    bool? needsInfo,
  }) => Person(
    id: id ?? this.id,
    fullName: fullName ?? this.fullName,
    isUnknownName: isUnknownName ?? this.isUnknownName,
    gender: gender ?? this.gender,
    fatherId: fatherId ?? this.fatherId,
    motherId: motherId ?? this.motherId,
    birthOrder: birthOrder ?? this.birthOrder,
    birthYear: birthYear ?? this.birthYear,
    hometown: hometown ?? this.hometown,
    burialPlace: burialPlace ?? this.burialPlace,
    biography: biography ?? this.biography,
    photoPath: photoPath ?? this.photoPath,
    isLiving: isLiving ?? this.isLiving,
    isSelf: isSelf ?? this.isSelf,
    needsInfo: needsInfo ?? this.needsInfo,
  );

  @override
  List<Object?> get props => [
    id,
    fullName,
    isUnknownName,
    gender,
    fatherId,
    motherId,
    birthOrder,
    birthYear,
    hometown,
    burialPlace,
    biography,
    photoPath,
    isLiving,
    isSelf,
    needsInfo,
  ];
}

/// [orderIndex]: thứ tự vợ/chồng khi một người có nhiều hôn nhân.
final class Marriage extends Equatable {
  const Marriage({
    required this.id,
    required this.personAId,
    required this.personBId,
    required this.orderIndex,
  });

  final String id;
  final String personAId;
  final String personBId;
  final int orderIndex;

  Marriage copyWith({
    String? id,
    String? personAId,
    String? personBId,
    int? orderIndex,
  }) => Marriage(
    id: id ?? this.id,
    personAId: personAId ?? this.personAId,
    personBId: personBId ?? this.personBId,
    orderIndex: orderIndex ?? this.orderIndex,
  );

  @override
  List<Object?> get props => [id, personAId, personBId, orderIndex];
}

/// Trạng thái ngày mất theo Hình 3.4.
enum DateStatus { none, estimated, needsConfirmation, confirmed, variant }

/// Ngày mất. Chỉ sinh lịch giỗ khi [status] là confirmed (BR-03). [region] null = chưa rõ miền.
final class DeathDate extends Equatable {
  const DeathDate({
    required this.personId,
    this.solarDate,
    this.lunarDate,
    this.estimatedYear,
    this.region,
    this.calendarTz,
    this.status = DateStatus.none,
    this.verified = false,
    this.confirmedBy,
    this.confirmedAt,
  });

  final String personId;
  final SolarDate? solarDate;
  final LunarDate? lunarDate;
  final int? estimatedYear;
  final Region? region;

  /// Lịch đã dùng để đổi ngày.
  final CalendarTz? calendarTz;
  final DateStatus status;

  /// false với kết quả trước 1945 và kết quả dựa trên quy tắc nhóm trước 1976 (ADR-009).
  final bool verified;
  final String? confirmedBy;

  /// Thời điểm UTC (ADR-007).
  final DateTime? confirmedAt;

  DeathDate copyWith({
    String? personId,
    SolarDate? solarDate,
    LunarDate? lunarDate,
    int? estimatedYear,
    Region? region,
    CalendarTz? calendarTz,
    DateStatus? status,
    bool? verified,
    String? confirmedBy,
    DateTime? confirmedAt,
  }) => DeathDate(
    personId: personId ?? this.personId,
    solarDate: solarDate ?? this.solarDate,
    lunarDate: lunarDate ?? this.lunarDate,
    estimatedYear: estimatedYear ?? this.estimatedYear,
    region: region ?? this.region,
    calendarTz: calendarTz ?? this.calendarTz,
    status: status ?? this.status,
    verified: verified ?? this.verified,
    confirmedBy: confirmedBy ?? this.confirmedBy,
    confirmedAt: confirmedAt ?? this.confirmedAt,
  );

  @override
  List<Object?> get props => [
    personId,
    solarDate,
    lunarDate,
    estimatedYear,
    region,
    calendarTz,
    status,
    verified,
    confirmedBy,
    confirmedAt,
  ];
}

enum DateSourceKind { tombstone, document, oral }

final class DateSource extends Equatable {
  const DateSource({
    required this.id,
    required this.personId,
    required this.kind,
    this.note,
  });

  final String id;
  final String personId;
  final DateSourceKind kind;
  final String? note;

  DateSource copyWith({
    String? id,
    String? personId,
    DateSourceKind? kind,
    String? note,
  }) => DateSource(
    id: id ?? this.id,
    personId: personId ?? this.personId,
    kind: kind ?? this.kind,
    note: note ?? this.note,
  );

  @override
  List<Object?> get props => [id, personId, kind, note];
}

/// Ghi âm lời kể: [tellerId] là người kể, [subjectId] là người được kể (hai khóa tới Person).
final class Recording extends Equatable {
  const Recording({
    required this.id,
    required this.tellerId,
    required this.subjectId,
    this.promptId,
    required this.filePath,
    required this.consentRecorded,
    required this.durationSeconds,
    required this.createdAt,
  });

  final String id;
  final String tellerId;
  final String subjectId;
  final String? promptId;

  /// Đường dẫn tương đối `media/...`.
  final String filePath;
  final bool consentRecorded;
  final int durationSeconds;

  /// Thời điểm UTC.
  final DateTime createdAt;

  Recording copyWith({
    String? id,
    String? tellerId,
    String? subjectId,
    String? promptId,
    String? filePath,
    bool? consentRecorded,
    int? durationSeconds,
    DateTime? createdAt,
  }) => Recording(
    id: id ?? this.id,
    tellerId: tellerId ?? this.tellerId,
    subjectId: subjectId ?? this.subjectId,
    promptId: promptId ?? this.promptId,
    filePath: filePath ?? this.filePath,
    consentRecorded: consentRecorded ?? this.consentRecorded,
    durationSeconds: durationSeconds ?? this.durationSeconds,
    createdAt: createdAt ?? this.createdAt,
  );

  @override
  List<Object?> get props => [
    id,
    tellerId,
    subjectId,
    promptId,
    filePath,
    consentRecorded,
    durationSeconds,
    createdAt,
  ];
}

/// BR-05: mất ngày 30 mà năm tính giỗ tháng đó thiếu.
enum Day30Rule { lastDayOfMonth, firstDayOfNextMonth }

/// BR-06: mất trong tháng nhuận.
enum LeapMonthRule { regularMonth, leapMonthWhenPresent }

/// Nếp nhà (FR-016). [day30Rule], [leapMonthRule] null = chưa chọn, hỏi nhà ở lần gặp đầu.
final class FamilyRules extends Equatable {
  FamilyRules({
    required this.householdId,
    required this.tienThuongEnabled,
    this.day30Rule,
    this.leapMonthRule,
    required this.reminderHour,
    required List<String> holidaysEnabled,
  }) : holidaysEnabled = List.unmodifiable(holidaysEnabled);

  final String householdId;

  /// Lễ tiên thường hôm trước ngày giỗ, chỉ hiện khi nhà bật (BR-07).
  final bool tienThuongEnabled;
  final Day30Rule? day30Rule;
  final LeapMonthRule? leapMonthRule;

  /// Giờ nhắc trong ngày (0–23), giờ Việt Nam.
  final int reminderHour;
  final List<String> holidaysEnabled;

  FamilyRules copyWith({
    String? householdId,
    bool? tienThuongEnabled,
    Day30Rule? day30Rule,
    LeapMonthRule? leapMonthRule,
    int? reminderHour,
    List<String>? holidaysEnabled,
  }) => FamilyRules(
    householdId: householdId ?? this.householdId,
    tienThuongEnabled: tienThuongEnabled ?? this.tienThuongEnabled,
    day30Rule: day30Rule ?? this.day30Rule,
    leapMonthRule: leapMonthRule ?? this.leapMonthRule,
    reminderHour: reminderHour ?? this.reminderHour,
    holidaysEnabled: holidaysEnabled ?? this.holidaysEnabled,
  );

  @override
  List<Object?> get props => [
    householdId,
    tienThuongEnabled,
    day30Rule,
    leapMonthRule,
    reminderHour,
    holidaysEnabled,
  ];
}

final class CustomRule extends Equatable {
  const CustomRule({
    required this.id,
    required this.householdId,
    required this.title,
    required this.body,
  });

  final String id;
  final String householdId;
  final String title;
  final String body;

  CustomRule copyWith({
    String? id,
    String? householdId,
    String? title,
    String? body,
  }) => CustomRule(
    id: id ?? this.id,
    householdId: householdId ?? this.householdId,
    title: title ?? this.title,
    body: body ?? this.body,
  );

  @override
  List<Object?> get props => [id, householdId, title, body];
}
