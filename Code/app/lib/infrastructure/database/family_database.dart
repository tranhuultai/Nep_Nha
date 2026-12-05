import 'dart:io';

import 'package:drift/drift.dart' hide EnumNameConverter;
import 'package:drift/native.dart';
import 'package:nepnha/domain/entities/stored_reminder.dart' show ReminderKind;
import 'package:nepnha/infrastructure/database/migrations/family_migrations.dart';
import 'package:nepnha/infrastructure/database/tables/converters.dart';
import 'package:nepnha/infrastructure/database/tables/family_tables.dart';
import 'package:nepnha_core/nepnha_core.dart'
    show CalendarTz, DateSourceKind, DateStatus, Day30Rule, Gender, LeapMonthRule, Region, SolarDate;

part 'family_database.g.dart';

/// Tên tệp cơ sở dữ liệu gia đình trong thư mục dữ liệu riêng của app (ADR-003).
const String familyDatabaseFileName = 'family.db';

/// CSDL `family.db` của gia đình (architecture §5), `schemaVersion = 1`.
///
/// Test dùng `FamilyDatabase(NativeDatabase.memory())`; app dùng [openFamilyDatabase].
@DriftDatabase(
  tables: [
    Households,
    Persons,
    Marriages,
    DeathDates,
    DateSources,
    Recordings,
    FamilyRulesTable,
    CustomRules,
    Reminders,
    Metas,
  ],
)
class FamilyDatabase extends _$FamilyDatabase {
  FamilyDatabase(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => buildFamilyMigration(this);
}

/// Mở `family.db` trong [directory] (tạo tệp nếu chưa có) trên isolate nền.
///
/// Thư mục gốc là tham số: app truyền `getApplicationSupportDirectory()`, test truyền thư mục tạm.
/// Thư mục phải tồn tại sẵn.
FamilyDatabase openFamilyDatabase(Directory directory) => FamilyDatabase(
  NativeDatabase.createInBackground(
    File('${directory.path}${Platform.pathSeparator}$familyDatabaseFileName'),
  ),
);
