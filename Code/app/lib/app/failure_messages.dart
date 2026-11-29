import 'package:nepnha_core/nepnha_core.dart';

import 'strings_common_vi.dart';

/// Thông điệp tiếng Việt cho mọi [NepNhaFailure] (ADR-006).
///
/// `switch` vét cạn, không có nhánh `_`: thêm lớp lỗi mới vào lõi thì app không
/// biên dịch cho tới khi có thông điệp. Không bao giờ hiển thị `Unknown.cause`.
String failureMessage(NepNhaFailure failure) => switch (failure) {
      InvalidLunarDate(:final reason) => switch (reason) {
          InvalidLunarDateReason.leapMonthNotInYear =>
            CommonStrings.failureLeapMonthNotInYear,
          InvalidLunarDateReason.dayNotInMonth =>
            CommonStrings.failureDayNotInMonth,
          InvalidLunarDateReason.outOfSupportedRange =>
            CommonStrings.failureOutOfSupportedRange,
        },
      AmbiguousConversion() => CommonStrings.failureAmbiguousConversion,
      OutOfScopeKinship() => CommonStrings.failureOutOfScopeKinship,
      NoSourcedAnswer() => CommonStrings.failureNoSourcedAnswer,
      RefusedTopic() => CommonStrings.failureRefusedTopic,
      NetworkUnavailable() => CommonStrings.failureNetworkUnavailable,
      EmailNotVerified() => CommonStrings.failureEmailNotVerified,
      BackupIncomplete() => CommonStrings.failureBackupIncomplete,
      SchemaTooNew() => CommonStrings.failureSchemaTooNew,
      WrongPassword() => CommonStrings.failureWrongPassword,
      Unknown() => CommonStrings.failureUnknown,
    };
