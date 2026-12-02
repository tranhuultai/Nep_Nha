// COMPATIBILITY SHIM (chuyển tiếp; gỡ ở M7). Symbol đã dời sang Domain/Data
// canonical, file này chỉ `export ... show` lại và giữ provider `@riverpod`
// (chuyển sang DI ở M4). Không file nào trong lib/ được import file này.
import 'package:nepnha/data/repositories/store_reminder_repository.dart';
import 'package:nepnha/domain/repositories/reminder_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'family_repository.dart';

export 'package:nepnha/data/repositories/store_reminder_repository.dart'
    show InMemoryReminderRepository;
export 'package:nepnha/domain/entities/stored_reminder.dart'
    show ReminderKind, StoredReminder;
export 'package:nepnha/domain/repositories/reminder_repository.dart'
    show ReminderRepository;

part 'reminder_repository.g.dart';

/// Kho nhắc dùng chung.
@Riverpod(keepAlive: true)
ReminderRepository reminderRepository(Ref ref) =>
    StoreReminderRepository(ref.watch(inMemoryFamilyStoreProvider));
