import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/data/repositories/store_reminder_repository.dart';
import 'package:nepnha/domain/repositories/reminder_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'reminder_providers.g.dart';

/// Kho nhắc dùng chung.
@Riverpod(keepAlive: true)
ReminderRepository reminderRepository(Ref ref) =>
    StoreReminderRepository(ref.watch(familyStoreProvider));
