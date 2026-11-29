import 'package:equatable/equatable.dart';

import '../models/dates.dart';

/// Lỗi nghiệp vụ theo đúng danh sách ADR-006. Thêm loại mới phải sửa cả ADR-006 và failure_messages.dart (TV2).
sealed class NepNhaFailure extends Equatable {
  const NepNhaFailure();

  @override
  List<Object?> get props => const [];
}

enum InvalidLunarDateReason {
  leapMonthNotInYear,
  dayNotInMonth,
  outOfSupportedRange,
}

final class InvalidLunarDate extends NepNhaFailure {
  const InvalidLunarDate(this.reason);

  final InvalidLunarDateReason reason;

  @override
  List<Object?> get props => [reason];
}

/// Các lịch cho kết quả khác nhau: trả mọi phương án để gia đình chọn, không tự chọn (BR-02).
final class AmbiguousConversion extends NepNhaFailure {
  const AmbiguousConversion(this.options);

  final List<ConversionOption> options;

  @override
  List<Object?> get props => [options];
}

final class OutOfScopeKinship extends NepNhaFailure {
  const OutOfScopeKinship();
}

final class NoSourcedAnswer extends NepNhaFailure {
  const NoSourcedAnswer();
}

final class RefusedTopic extends NepNhaFailure {
  const RefusedTopic();
}

final class NetworkUnavailable extends NepNhaFailure {
  const NetworkUnavailable();
}

final class EmailNotVerified extends NepNhaFailure {
  const EmailNotVerified();
}

final class BackupIncomplete extends NepNhaFailure {
  const BackupIncomplete();
}

final class SchemaTooNew extends NepNhaFailure {
  const SchemaTooNew();
}

final class WrongPassword extends NepNhaFailure {
  const WrongPassword();
}

final class Unknown extends NepNhaFailure {
  const Unknown(this.cause);

  final Object? cause;

  @override
  List<Object?> get props => [cause];
}
