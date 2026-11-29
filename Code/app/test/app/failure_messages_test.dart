// Story 1.1 · AC#4: failure_messages.dart đủ mọi NepNhaFailure (ADR-006);
// thông điệp tiếng Việt, không lộ chi tiết kỹ thuật.
// Danh sách lớp đọc từ packages/nepnha_core/lib/src/result/failures.dart (11 lớp).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/failure_messages.dart';
import 'package:nepnha_core/nepnha_core.dart';

const _sentinel = 'SENTINEL_CAUSE_7F3A';

/// 11 lớp; InvalidLunarDate tách theo cả 3 lý do → 13 trường hợp.
final _cases = <(String, NepNhaFailure)>[
  for (final r in InvalidLunarDateReason.values)
    ('InvalidLunarDate.${r.name}', InvalidLunarDate(r)),
  ('AmbiguousConversion', const AmbiguousConversion([])),
  ('OutOfScopeKinship', const OutOfScopeKinship()),
  ('NoSourcedAnswer', const NoSourcedAnswer()),
  ('RefusedTopic', const RefusedTopic()),
  ('NetworkUnavailable', const NetworkUnavailable()),
  ('EmailNotVerified', const EmailNotVerified()),
  ('BackupIncomplete', const BackupIncomplete()),
  ('SchemaTooNew', const SchemaTooNew()),
  ('WrongPassword', const WrongPassword()),
  ('Unknown', Unknown(Exception(_sentinel))),
];

/// Chữ cái tiếng Việt có dấu (thường + hoa), kể cả đ/Đ.
final _vietnameseDiacritic = RegExp(
  '[àáảãạăằắẳẵặâầấẩẫậèéẻẽẹêềếểễệìíỉĩịòóỏõọôồốổỗộơờớởỡợùúủũụưừứửữựỳýỷỹỵđ'
  'ÀÁẢÃẠĂẰẮẲẴẶÂẦẤẨẪẬÈÉẺẼẸÊỀẾỂỄỆÌÍỈĨỊÒÓỎÕỌÔỒỐỔỖỘƠỜỚỞỠỢÙÚỦŨỤƯỪỨỬỮỰỲÝỶỸỴĐ]',
);

/// Từ kỹ thuật cấm (so không phân biệt hoa thường).
const _technicalTerms = ['exception', 'error', 'null', 'firebase', 'sqlite'];

/// Tên lớp/enum Dart cấm (so đúng hoa thường).
final _dartNames = <String>[
  'NepNhaFailure',
  'InvalidLunarDate',
  'InvalidLunarDateReason',
  for (final r in InvalidLunarDateReason.values) r.name,
  'AmbiguousConversion',
  'ConversionOption',
  'OutOfScopeKinship',
  'NoSourcedAnswer',
  'RefusedTopic',
  'NetworkUnavailable',
  'EmailNotVerified',
  'BackupIncomplete',
  'SchemaTooNew',
  'WrongPassword',
  'Unknown',
  "Instance of '",
];

void main() {
  test('AC#4 phủ đủ 11 lớp NepNhaFailure (13 trường hợp kể cả 3 lý do)', () {
    expect(InvalidLunarDateReason.values, hasLength(3));
    expect(_cases.map((c) => c.$2.runtimeType).toSet(), hasLength(11));
  });

  group('AC#4 failureMessage từng lớp', () {
    for (final (name, failure) in _cases) {
      test('AC#4 $name: tiếng Việt có dấu, không lộ chi tiết kỹ thuật', () {
        final msg = failureMessage(failure);

        expect(msg.trim(), isNotEmpty, reason: '$name rỗng');
        expect(_vietnameseDiacritic.hasMatch(msg), isTrue,
            reason: '$name không có ký tự tiếng Việt có dấu: "$msg"');

        final lower = msg.toLowerCase();
        for (final term in _technicalTerms) {
          expect(lower, isNot(contains(term)),
              reason: '$name lộ từ kỹ thuật "$term": "$msg"');
        }
        for (final dartName in _dartNames) {
          expect(msg, isNot(contains(dartName)),
              reason: '$name lộ tên Dart "$dartName": "$msg"');
        }
        expect(msg, isNot(contains(_sentinel)));
      });
    }
  });

  test('AC#4 13 thông điệp khác nhau từng đôi một', () {
    final messages = <String, String>{
      for (final (name, failure) in _cases) name: failureMessage(failure),
    };
    final seen = <String, String>{};
    final dupes = <String>[];
    messages.forEach((name, msg) {
      final prev = seen[msg];
      if (prev != null) dupes.add('$prev == $name: "$msg"');
      seen[msg] = name;
    });
    expect(dupes, isEmpty);
  });

  group('AC#4 Unknown không lộ cause', () {
    test('AC#4 Unknown(Exception(SENTINEL)) không chứa chuỗi đánh dấu', () {
      expect(failureMessage(Unknown(Exception(_sentinel))),
          isNot(contains(_sentinel)));
    });

    test('AC#4 Unknown với cause là Error/String/null cũng không lộ', () {
      for (final cause in <Object?>[
        StateError(_sentinel),
        _sentinel,
        null,
      ]) {
        final msg = failureMessage(Unknown(cause));
        expect(msg, isNot(contains(_sentinel)), reason: 'cause=$cause');
        expect(msg.trim(), isNotEmpty);
        expect(msg.toLowerCase(), isNot(contains('null')));
        expect(msg, failureMessage(Unknown(Exception(_sentinel))),
            reason: 'Unknown phải luôn cùng một thông điệp chung');
      }
    });

    testWidgets('AC#4 widget hiển thị thông điệp Unknown không có SENTINEL',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Text(
            failureMessage(Unknown(Exception(_sentinel))),
            key: const Key('failure-text'),
          ),
        ),
      ));

      expect(find.byKey(const Key('failure-text')), findsOneWidget);
      expect(find.textContaining(_sentinel), findsNothing);
      expect(find.textContaining('Exception'), findsNothing);
    });
  });
}
