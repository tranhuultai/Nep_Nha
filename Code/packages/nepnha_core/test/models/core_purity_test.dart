import 'dart:io';

import 'package:test/test.dart';

// AC#4 / ADR-002: lõi không import Flutter, Firebase, drift, dart:io. CI còn chạy `dart pub deps --no-dev`.
void main() {
  test('AC#4 lib/ không import thư viện bị cấm', () {
    final forbidden = RegExp(
      r'''import\s+['"](package:(flutter|firebase_[a-z_]+|cloud_firestore|drift)[/:]|dart:io)''',
    );
    final offenders = <String>[];
    for (final f
        in Directory('lib')
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart'))) {
      if (forbidden.hasMatch(f.readAsStringSync())) offenders.add(f.path);
    }
    expect(offenders, isEmpty);
  });
}
