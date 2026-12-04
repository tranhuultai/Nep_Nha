// Story 3.3 AC4 · tệp .ics (RFC 5545) cho ngày giỗ.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/services/ics_service.dart';
import 'package:nepnha_core/nepnha_core.dart';

String _ics({String summary = 'Giỗ Trần Văn Khang', String? location}) =>
    buildGioIcs(
      uid: 'gio-khang-2027@nepnha',
      date: const SolarDate(2027, 11, 22),
      summary: summary,
      description: 'Ngày 25/10 âm lịch',
      location: location,
      stampUtc: DateTime.utc(2027, 1, 10, 3, 4, 5),
    );

void main() {
  test('AC4 khung VCALENDAR/VEVENT, cả ngày, CRLF', () {
    final s = _ics();
    expect(s, startsWith('BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:'));
    expect(s, endsWith('END:VCALENDAR\r\n'));
    expect(s.replaceAll('\r\n', ''), isNot(contains('\n')));
    for (final line in [
      'BEGIN:VEVENT',
      'UID:gio-khang-2027@nepnha',
      'DTSTAMP:20270110T030405Z',
      'DTSTART;VALUE=DATE:20271122',
      'DTEND;VALUE=DATE:20271123',
      'SUMMARY:Giỗ Trần Văn Khang',
      'DESCRIPTION:Ngày 25/10 âm lịch',
      'END:VEVENT',
    ]) {
      expect(s.split('\r\n'), contains(line));
    }
    expect(s, isNot(contains('LOCATION')));
  });

  test('DTEND sang tháng/năm mới đúng', () {
    final s = buildGioIcs(
      uid: 'u',
      date: const SolarDate(2027, 12, 31),
      summary: 'x',
      stampUtc: DateTime.utc(2027),
    );
    expect(s.split('\r\n'), contains('DTEND;VALUE=DATE:20280101'));
  });

  test('Thoát ký tự đặc biệt: dấu phẩy, chấm phẩy, gạch chéo, xuống dòng', () {
    final s = _ics(location: 'Nhà thờ họ, xóm 3; thôn A\\B\nNam Định');
    expect(
      s.replaceAll('\r\n ', ''),
      contains(r'LOCATION:Nhà thờ họ\, xóm 3\; thôn A\\B\nNam Định'),
    );
  });

  test('Gập dòng dài ≤ 75 octet, không cắt giữa ký tự UTF-8', () {
    final s = _ics(summary: 'Giỗ ${'Nguyễn Thị Hòa ' * 12}');
    for (final line in s.split('\r\n')) {
      expect(utf8.encode(line).length, lessThanOrEqualTo(75), reason: line);
    }
    expect(
      s.replaceAll('\r\n ', ''),
      contains('SUMMARY:Giỗ ${'Nguyễn Thị Hòa ' * 12}'.trimRight()),
    );
  });
}
