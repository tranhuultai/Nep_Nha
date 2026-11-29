import 'package:nepnha_core/nepnha_core.dart';
import 'package:test/test.dart';

// switch không có nhánh mặc định: thiếu một loại failure thì trình biên dịch báo lỗi (AC#2).
String label(NepNhaFailure f) => switch (f) {
  InvalidLunarDate() => 'InvalidLunarDate',
  AmbiguousConversion() => 'AmbiguousConversion',
  OutOfScopeKinship() => 'OutOfScopeKinship',
  NoSourcedAnswer() => 'NoSourcedAnswer',
  RefusedTopic() => 'RefusedTopic',
  NetworkUnavailable() => 'NetworkUnavailable',
  EmailNotVerified() => 'EmailNotVerified',
  BackupIncomplete() => 'BackupIncomplete',
  SchemaTooNew() => 'SchemaTooNew',
  WrongPassword() => 'WrongPassword',
  Unknown() => 'Unknown',
};

String describe(Result<int> r) => switch (r) {
  Ok(:final value) => 'ok $value',
  Err(:final failure) => 'err ${label(failure)}',
};

void main() {
  final all = <NepNhaFailure>[
    const InvalidLunarDate(InvalidLunarDateReason.leapMonthNotInYear),
    const AmbiguousConversion([
      ConversionOption(CalendarTz.utc7, LunarDate(1975, 3, 1)),
      ConversionOption(CalendarTz.utc8, LunarDate(1975, 2, 30)),
    ]),
    const OutOfScopeKinship(),
    const NoSourcedAnswer(),
    const RefusedTopic(),
    const NetworkUnavailable(),
    const EmailNotVerified(),
    const BackupIncomplete(),
    const SchemaTooNew(),
    const WrongPassword(),
    const Unknown('lỗi lạ'),
  ];

  test('AC#2 NepNhaFailure có đúng 11 loại của ADR-006, switch đầy đủ', () {
    expect(all.map(label).toSet(), {
      'InvalidLunarDate',
      'AmbiguousConversion',
      'OutOfScopeKinship',
      'NoSourcedAnswer',
      'RefusedTopic',
      'NetworkUnavailable',
      'EmailNotVerified',
      'BackupIncomplete',
      'SchemaTooNew',
      'WrongPassword',
      'Unknown',
    });
  });

  test('AC#2 failure so sánh theo giá trị; khác loại thì khác nhau dù cùng không có trường', () {
    expect(
      const InvalidLunarDate(InvalidLunarDateReason.dayNotInMonth),
      const InvalidLunarDate(InvalidLunarDateReason.dayNotInMonth),
    );
    expect(
      const InvalidLunarDate(InvalidLunarDateReason.dayNotInMonth),
      isNot(const InvalidLunarDate(InvalidLunarDateReason.outOfSupportedRange)),
    );
    expect(const NoSourcedAnswer(), isNot(equals(const RefusedTopic())));
    expect(const Unknown('a'), isNot(equals(const Unknown('b'))));
    expect(InvalidLunarDateReason.values.length, 3);
  });

  test(
    'AC#2 AmbiguousConversion giữ các phương án để gia đình chọn (BR-02)',
    () {
      final f = all[1] as AmbiguousConversion;
      expect(f.options.map((o) => o.tz), [CalendarTz.utc7, CalendarTz.utc8]);
    },
  );

  test('AC#2 Result sealed: Ok mang giá trị, Err mang failure', () {
    expect(describe(const Ok(5)), 'ok 5');
    expect(describe(const Err(SchemaTooNew())), 'err SchemaTooNew');
    expect(const Ok(5), const Ok(5));
    expect(const Ok(5), isNot(const Ok(6)));
    expect(const Err<int>(WrongPassword()), const Err<int>(WrongPassword()));
  });
}
