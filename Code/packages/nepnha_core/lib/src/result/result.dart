import 'package:equatable/equatable.dart';

import 'failures.dart';

/// Kết quả của lõi: không ném exception qua ranh giới lớp (ADR-006).
sealed class Result<T> extends Equatable {
  const Result();
}

final class Ok<T> extends Result<T> {
  const Ok(this.value);

  final T value;

  @override
  List<Object?> get props => [value];
}

final class Err<T> extends Result<T> {
  const Err(this.failure);

  final NepNhaFailure failure;

  @override
  List<Object?> get props => [failure];
}
