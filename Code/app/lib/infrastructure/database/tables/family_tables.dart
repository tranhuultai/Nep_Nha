// Schema drift `family.db` v1: đúng 10 bảng của architecture §5 (PKG-D1-CP2 §5.1).
//
// Quy ước (ADR-003, ADR-007): bảng/cột snake_case số ít; id TEXT (UUID v4); enum TEXT theo
// `name`; ngày dương TEXT `YYYY-MM-DD`; thời điểm TEXT ISO-8601 UTC; list TEXT JSON;
// bool INTEGER 0/1. Không cột sức khỏe hay nguyên nhân mất. Đường dẫn media luôn tương đối
// `media/...` (CHECK). Ghi đè bản ghi chỉ bằng UPDATE/upsert theo khóa
// (cấm kiểu thay thế xóa-rồi-chèn: đổi rowid và kích hoạt CASCADE).
// drift cũng có `EnumNameConverter`; dùng bản của dự án (ném FormatException, bền theo name).
import 'package:drift/drift.dart' hide EnumNameConverter;
import 'package:nepnha/domain/entities/stored_reminder.dart' show ReminderKind;
import 'package:nepnha/infrastructure/database/tables/converters.dart';
import 'package:nepnha_core/nepnha_core.dart'
    show CalendarTz, DateSourceKind, DateStatus, Day30Rule, Gender, LeapMonthRule, Region;

// Ràng buộc đường dẫn media dùng GLOB 'media/*' (phân biệt hoa thường, khác LIKE). drift chép
// nguyên biểu thức vào mã sinh nên phải là literal, không nội suy hằng.

@DataClassName('HouseholdRow')
class Households extends Table {
  @override
  String get tableName => 'household';

  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get regionDefault => text().named('region_default').map(EnumNameConverter<Region>(Region.values))();
  TextColumn get createdAt => text().named('created_at').map(UtcDateTimeConverter())();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('PersonRow')
@TableIndex(name: 'idx_person_father_id', columns: {#fatherId})
@TableIndex(name: 'idx_person_mother_id', columns: {#motherId})
class Persons extends Table {
  @override
  String get tableName => 'person';

  TextColumn get id => text()();
  TextColumn get fullName => text().named('full_name')();
  IntColumn get isUnknownName => integer().named('is_unknown_name')();
  TextColumn get gender => text().map(EnumNameConverter<Gender>(Gender.values))();
  TextColumn get fatherId =>
      text().named('father_id').nullable().references(Persons, #id, onDelete: KeyAction.setNull)();
  TextColumn get motherId =>
      text().named('mother_id').nullable().references(Persons, #id, onDelete: KeyAction.setNull)();
  IntColumn get birthOrder => integer().named('birth_order').nullable()();
  IntColumn get birthYear => integer().named('birth_year').nullable()();
  TextColumn get hometown => text().nullable()();
  TextColumn get burialPlace => text().named('burial_place').nullable()();
  TextColumn get biography => text().nullable()();
  TextColumn get photoPath => text()
      .named('photo_path')
      .nullable()
      .check(const CustomExpression<bool>("photo_path IS NULL OR photo_path GLOB 'media/*'"))();
  IntColumn get isLiving => integer().named('is_living')();
  IntColumn get isSelf => integer().named('is_self')();
  IntColumn get needsInfo => integer().named('needs_info')();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('MarriageRow')
@TableIndex(name: 'idx_marriage_person_a_id', columns: {#personAId})
@TableIndex(name: 'idx_marriage_person_b_id', columns: {#personBId})
class Marriages extends Table {
  @override
  String get tableName => 'marriage';

  TextColumn get id => text()();
  TextColumn get personAId =>
      text().named('person_a_id').references(Persons, #id, onDelete: KeyAction.cascade)();
  @ReferenceName('marriagesAsPersonB')
  TextColumn get personBId =>
      text().named('person_b_id').references(Persons, #id, onDelete: KeyAction.cascade)();
  IntColumn get orderIndex => integer().named('order_index')();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('DeathDateRow')
class DeathDates extends Table {
  @override
  String get tableName => 'death_date';

  TextColumn get personId =>
      text().named('person_id').references(Persons, #id, onDelete: KeyAction.cascade)();
  TextColumn get solarDate => text().named('solar_date').nullable().map(SolarDateConverter())();
  IntColumn get lunarYear => integer().named('lunar_year').nullable()();
  IntColumn get lunarMonth => integer().named('lunar_month').nullable()();
  IntColumn get lunarDay => integer().named('lunar_day').nullable()();
  IntColumn get lunarLeap => integer().named('lunar_leap').nullable()();
  IntColumn get estimatedYear => integer().named('estimated_year').nullable()();
  TextColumn get region => text().nullable().map(EnumNameConverter<Region>(Region.values))();
  TextColumn get calendarTz =>
      text().named('calendar_tz').nullable().map(EnumNameConverter<CalendarTz>(CalendarTz.values))();
  TextColumn get status => text().map(EnumNameConverter<DateStatus>(DateStatus.values))();
  IntColumn get verified => integer()();
  TextColumn get confirmedBy => text().named('confirmed_by').nullable()();
  TextColumn get confirmedAt => text().named('confirmed_at').nullable().map(UtcDateTimeConverter())();

  @override
  Set<Column<Object>> get primaryKey => {personId};

  /// 4 cột ngày âm cùng NULL hoặc cùng có giá trị.
  @override
  List<String> get customConstraints => const [
        'CHECK ((lunar_year IS NULL) = (lunar_month IS NULL) '
            'AND (lunar_month IS NULL) = (lunar_day IS NULL) '
            'AND (lunar_day IS NULL) = (lunar_leap IS NULL))',
      ];
}

@DataClassName('DateSourceRow')
@TableIndex(name: 'idx_date_source_person_id', columns: {#personId})
class DateSources extends Table {
  @override
  String get tableName => 'date_source';

  TextColumn get id => text()();
  TextColumn get personId =>
      text().named('person_id').references(Persons, #id, onDelete: KeyAction.cascade)();
  TextColumn get kind => text().map(EnumNameConverter<DateSourceKind>(DateSourceKind.values))();
  TextColumn get note => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('RecordingRow')
@TableIndex(name: 'idx_recording_teller_id', columns: {#tellerId})
@TableIndex(name: 'idx_recording_subject_id', columns: {#subjectId})
class Recordings extends Table {
  @override
  String get tableName => 'recording';

  TextColumn get id => text()();
  TextColumn get tellerId =>
      text().named('teller_id').references(Persons, #id, onDelete: KeyAction.cascade)();
  @ReferenceName('recordingsAsSubject')
  TextColumn get subjectId =>
      text().named('subject_id').references(Persons, #id, onDelete: KeyAction.cascade)();

  /// Id nội dung câu hỏi gợi ý; không phải khóa ngoại.
  TextColumn get promptId => text().named('prompt_id').nullable()();
  TextColumn get filePath =>
      text().named('file_path').check(const CustomExpression<bool>("file_path GLOB 'media/*'"))();
  IntColumn get consentRecorded => integer().named('consent_recorded')();
  IntColumn get durationS => integer().named('duration_s')();
  TextColumn get createdAt => text().named('created_at').map(UtcDateTimeConverter())();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('FamilyRulesRow')
class FamilyRulesTable extends Table {
  @override
  String get tableName => 'family_rules';

  TextColumn get householdId =>
      text().named('household_id').references(Households, #id, onDelete: KeyAction.cascade)();
  IntColumn get tienThuongEnabled => integer().named('tien_thuong_enabled')();
  TextColumn get day30Rule =>
      text().named('day30_rule').nullable().map(EnumNameConverter<Day30Rule>(Day30Rule.values))();
  TextColumn get leapMonthRule => text()
      .named('leap_month_rule')
      .nullable()
      .map(EnumNameConverter<LeapMonthRule>(LeapMonthRule.values))();
  IntColumn get reminderHour =>
      integer().named('reminder_hour').check(const CustomExpression<bool>('reminder_hour BETWEEN 0 AND 23'))();

  /// JSON array các id ngày lễ được bật.
  TextColumn get holidaysEnabled => text().named('holidays_enabled').map(StringListJsonConverter())();

  @override
  Set<Column<Object>> get primaryKey => {householdId};
}

@DataClassName('CustomRuleRow')
class CustomRules extends Table {
  @override
  String get tableName => 'custom_rule';

  TextColumn get id => text()();
  TextColumn get householdId =>
      text().named('household_id').references(Households, #id, onDelete: KeyAction.cascade)();
  TextColumn get title => text()();
  TextColumn get body => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('ReminderRow')
@TableIndex(name: 'idx_reminder_person_id', columns: {#personId})
@TableIndex(name: 'idx_reminder_solar_date', columns: {#solarDate})
class Reminders extends Table {
  @override
  String get tableName => 'reminder';

  TextColumn get id => text()();
  TextColumn get kind => text().map(EnumNameConverter<ReminderKind>(ReminderKind.values))();

  /// `NULL` với nhắc ngày lễ. Xóa người thì xóa nhắc của người đó (Q2).
  TextColumn get personId =>
      text().named('person_id').nullable().references(Persons, #id, onDelete: KeyAction.cascade)();
  TextColumn get solarDate => text().named('solar_date').map(SolarDateConverter())();
  IntColumn get offsetDays => integer().named('offset_days')();
  IntColumn get scheduled => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Một dòng duy nhất do store đảm bảo; không khai báo khóa chính (dùng rowid).
@DataClassName('MetaRow')
class Metas extends Table {
  @override
  String get tableName => 'meta';

  IntColumn get schemaVersion => integer().named('schema_version')();
  TextColumn get lastBackupAt => text().named('last_backup_at').nullable().map(UtcDateTimeConverter())();
}
