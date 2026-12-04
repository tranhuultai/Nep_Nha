// COMPATIBILITY SHIM (chuyển tiếp; gỡ ở M7). Chỉ `export ... show`: symbol đã
// dời sang Domain/Data canonical, provider đã dời sang
// app/dependency_injection (M4). Không khai báo gì ở đây. Không file nào trong
// lib/ được import file này.
export 'package:nepnha/app/dependency_injection/reminder_providers.dart'
    show ReminderRepositoryProvider, reminderRepositoryProvider;
export 'package:nepnha/data/repositories/store_reminder_repository.dart'
    show InMemoryReminderRepository;
export 'package:nepnha/domain/entities/stored_reminder.dart'
    show ReminderKind, StoredReminder;
export 'package:nepnha/domain/repositories/reminder_repository.dart'
    show ReminderRepository;
