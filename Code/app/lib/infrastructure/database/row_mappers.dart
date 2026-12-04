// Row drift <-> model (nepnha_core / StoredReminder). bool <-> INTEGER 0/1 ở đây;
// enum, ngày dương, thời điểm UTC và danh sách JSON do TypeConverter của bảng lo.
import 'package:drift/drift.dart' show Value;
import 'package:nepnha/domain/entities/stored_reminder.dart';
import 'package:nepnha/infrastructure/database/family_database.dart';
import 'package:nepnha_core/nepnha_core.dart';

int _bit(bool value) => value ? 1 : 0;

/// INTEGER 0/1 -> bool; giá trị khác bị từ chối (dữ liệu hỏng, không đoán).
bool _flag(int value, String column) {
  if (value == 0) return false;
  if (value == 1) return true;
  throw FormatException('Cột $column phải là 0 hoặc 1', value);
}

// ---- household ----

Household householdFromRow(HouseholdRow r) =>
    Household(id: r.id, name: r.name, regionDefault: r.regionDefault);

/// [createdAt] chỉ dùng khi chèn; model không có trường này.
HouseholdsCompanion householdToCompanion(Household h, {DateTime? createdAt}) =>
    HouseholdsCompanion(
      id: Value(h.id),
      name: Value(h.name),
      regionDefault: Value(h.regionDefault),
      createdAt: createdAt == null ? const Value.absent() : Value(createdAt),
    );

// ---- person ----

Person personFromRow(PersonRow r) => Person(
  id: r.id,
  fullName: r.fullName,
  isUnknownName: _flag(r.isUnknownName, 'person.is_unknown_name'),
  gender: r.gender,
  fatherId: r.fatherId,
  motherId: r.motherId,
  birthOrder: r.birthOrder,
  birthYear: r.birthYear,
  hometown: r.hometown,
  burialPlace: r.burialPlace,
  biography: r.biography,
  photoPath: r.photoPath,
  isLiving: _flag(r.isLiving, 'person.is_living'),
  isSelf: _flag(r.isSelf, 'person.is_self'),
  needsInfo: _flag(r.needsInfo, 'person.needs_info'),
);

PersonsCompanion personToCompanion(Person p) => PersonsCompanion(
  id: Value(p.id),
  fullName: Value(p.fullName),
  isUnknownName: Value(_bit(p.isUnknownName)),
  gender: Value(p.gender),
  fatherId: Value(p.fatherId),
  motherId: Value(p.motherId),
  birthOrder: Value(p.birthOrder),
  birthYear: Value(p.birthYear),
  hometown: Value(p.hometown),
  burialPlace: Value(p.burialPlace),
  biography: Value(p.biography),
  photoPath: Value(p.photoPath),
  isLiving: Value(_bit(p.isLiving)),
  isSelf: Value(_bit(p.isSelf)),
  needsInfo: Value(_bit(p.needsInfo)),
);

// ---- marriage ----

Marriage marriageFromRow(MarriageRow r) => Marriage(
  id: r.id,
  personAId: r.personAId,
  personBId: r.personBId,
  orderIndex: r.orderIndex,
);

MarriagesCompanion marriageToCompanion(Marriage m) => MarriagesCompanion(
  id: Value(m.id),
  personAId: Value(m.personAId),
  personBId: Value(m.personBId),
  orderIndex: Value(m.orderIndex),
);

// ---- death_date ----

DeathDate deathDateFromRow(DeathDateRow r) {
  final year = r.lunarYear;
  final month = r.lunarMonth;
  final day = r.lunarDay;
  final leap = r.lunarLeap;
  final LunarDate? lunar;
  if (year == null && month == null && day == null && leap == null) {
    lunar = null;
  } else if (year != null && month != null && day != null && leap != null) {
    lunar = LunarDate(year, month, day, isLeap: _flag(leap, 'death_date.lunar_leap'));
  } else {
    throw const FormatException('death_date: 4 cột ngày âm phải cùng NULL hoặc cùng có giá trị');
  }
  return DeathDate(
    personId: r.personId,
    solarDate: r.solarDate,
    lunarDate: lunar,
    estimatedYear: r.estimatedYear,
    region: r.region,
    calendarTz: r.calendarTz,
    status: r.status,
    verified: _flag(r.verified, 'death_date.verified'),
    confirmedBy: r.confirmedBy,
    confirmedAt: r.confirmedAt,
  );
}

DeathDatesCompanion deathDateToCompanion(DeathDate d) {
  final lunar = d.lunarDate;
  return DeathDatesCompanion(
    personId: Value(d.personId),
    solarDate: Value(d.solarDate),
    lunarYear: Value(lunar?.year),
    lunarMonth: Value(lunar?.month),
    lunarDay: Value(lunar?.day),
    lunarLeap: Value(lunar == null ? null : _bit(lunar.isLeap)),
    estimatedYear: Value(d.estimatedYear),
    region: Value(d.region),
    calendarTz: Value(d.calendarTz),
    status: Value(d.status),
    verified: Value(_bit(d.verified)),
    confirmedBy: Value(d.confirmedBy),
    confirmedAt: Value(d.confirmedAt),
  );
}

// ---- date_source ----

DateSource dateSourceFromRow(DateSourceRow r) =>
    DateSource(id: r.id, personId: r.personId, kind: r.kind, note: r.note);

DateSourcesCompanion dateSourceToCompanion(DateSource d) => DateSourcesCompanion(
  id: Value(d.id),
  personId: Value(d.personId),
  kind: Value(d.kind),
  note: Value(d.note),
);

// ---- recording ----

Recording recordingFromRow(RecordingRow r) => Recording(
  id: r.id,
  tellerId: r.tellerId,
  subjectId: r.subjectId,
  promptId: r.promptId,
  filePath: r.filePath,
  consentRecorded: _flag(r.consentRecorded, 'recording.consent_recorded'),
  durationSeconds: r.durationS,
  createdAt: r.createdAt,
);

RecordingsCompanion recordingToCompanion(Recording r) => RecordingsCompanion(
  id: Value(r.id),
  tellerId: Value(r.tellerId),
  subjectId: Value(r.subjectId),
  promptId: Value(r.promptId),
  filePath: Value(r.filePath),
  consentRecorded: Value(_bit(r.consentRecorded)),
  durationS: Value(r.durationSeconds),
  createdAt: Value(r.createdAt),
);

// ---- family_rules ----

FamilyRules familyRulesFromRow(FamilyRulesRow r) => FamilyRules(
  householdId: r.householdId,
  tienThuongEnabled: _flag(r.tienThuongEnabled, 'family_rules.tien_thuong_enabled'),
  day30Rule: r.day30Rule,
  leapMonthRule: r.leapMonthRule,
  reminderHour: r.reminderHour,
  holidaysEnabled: r.holidaysEnabled,
);

FamilyRulesTableCompanion familyRulesToCompanion(FamilyRules r) =>
    FamilyRulesTableCompanion(
      householdId: Value(r.householdId),
      tienThuongEnabled: Value(_bit(r.tienThuongEnabled)),
      day30Rule: Value(r.day30Rule),
      leapMonthRule: Value(r.leapMonthRule),
      reminderHour: Value(r.reminderHour),
      holidaysEnabled: Value(r.holidaysEnabled),
    );

// ---- custom_rule ----

CustomRule customRuleFromRow(CustomRuleRow r) =>
    CustomRule(id: r.id, householdId: r.householdId, title: r.title, body: r.body);

CustomRulesCompanion customRuleToCompanion(CustomRule c) => CustomRulesCompanion(
  id: Value(c.id),
  householdId: Value(c.householdId),
  title: Value(c.title),
  body: Value(c.body),
);

// ---- reminder ----

StoredReminder reminderFromRow(ReminderRow r) => StoredReminder(
  id: r.id,
  kind: r.kind,
  personId: r.personId,
  solarDate: r.solarDate,
  offsetDays: r.offsetDays,
  scheduled: _flag(r.scheduled, 'reminder.scheduled'),
);

RemindersCompanion reminderToCompanion(StoredReminder r) => RemindersCompanion(
  id: Value(r.id),
  kind: Value(r.kind),
  personId: Value(r.personId),
  solarDate: Value(r.solarDate),
  offsetDays: Value(r.offsetDays),
  scheduled: Value(_bit(r.scheduled)),
);
