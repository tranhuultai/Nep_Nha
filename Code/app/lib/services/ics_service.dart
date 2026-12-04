import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:share_plus/share_plus.dart';

/// Tệp `.ics` (RFC 5545) một sự kiện cả ngày cho ngày giỗ (story 3.3 AC4).
String buildGioIcs({
  required String uid,
  required SolarDate date,
  required String summary,
  String? description,
  String? location,
  required DateTime stampUtc,
}) {
  String two(int n) => n.toString().padLeft(2, '0');
  String ymd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}${two(d.month)}${two(d.day)}';
  final start = DateTime.utc(date.year, date.month, date.day);
  final s = stampUtc.toUtc();
  final lines = [
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    'PRODID:-//Nep Nha//Lich gio//VI',
    'CALSCALE:GREGORIAN',
    'METHOD:PUBLISH',
    'BEGIN:VEVENT',
    'UID:${_escape(uid)}',
    'DTSTAMP:${ymd(s)}T${two(s.hour)}${two(s.minute)}${two(s.second)}Z',
    'DTSTART;VALUE=DATE:${ymd(start)}',
    'DTEND;VALUE=DATE:${ymd(start.add(const Duration(days: 1)))}',
    'SUMMARY:${_escape(summary)}',
    if (description != null && description.isNotEmpty)
      'DESCRIPTION:${_escape(description)}',
    if (location != null && location.trim().isNotEmpty)
      'LOCATION:${_escape(location.trim())}',
    'END:VEVENT',
    'END:VCALENDAR',
  ];
  return lines.map(_fold).join();
}

String _escape(String v) => v
    .replaceAll(r'\', r'\\')
    .replaceAll(';', r'\;')
    .replaceAll(',', r'\,')
    .replaceAll(RegExp(r'\r\n|\r|\n'), r'\n');

/// Gập dòng 75 octet (RFC 5545 §3.1), không cắt giữa một ký tự; kết thúc CRLF.
String _fold(String line) {
  final out = StringBuffer();
  var used = 0;
  for (final rune in line.runes) {
    final ch = String.fromCharCode(rune);
    final n = utf8.encode(ch).length;
    if (used + n > 75) {
      out.write('\r\n ');
      used = 1;
    }
    out.write(ch);
    used += n;
  }
  out.write('\r\n');
  return out.toString();
}

/// Mở tệp `.ics` bằng ứng dụng lịch; test thay seam này.
typedef IcsSharer = Future<void> Function(Uint8List bytes, String fileName);

const _openFile = MethodChannel('vn.nepnha.app/open_file');

/// Mở bằng ứng dụng lịch (ACTION_VIEW, Google Calendar nhận theo cách này);
/// máy không có ứng dụng nào mở được thì mới đưa ra bảng chia sẻ.
Future<void> shareIcsWithSystem(Uint8List bytes, String fileName) async {
  try {
    final opened = await _openFile.invokeMethod<bool>('view', {
      'bytes': bytes,
      'name': fileName,
      'mime': 'text/calendar',
    });
    if (opened ?? false) return;
  } on MissingPluginException {
    // Nền tảng chưa có kênh này: dùng bảng chia sẻ.
  }
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile.fromData(bytes, mimeType: 'text/calendar', name: fileName)],
      fileNameOverrides: [fileName],
    ),
  );
}

/// Gửi lời mời dạng chữ qua bảng chia sẻ (Zalo, tin nhắn...).
typedef TextSharer = Future<void> Function(String text);

Future<void> shareTextWithSystem(String text) async {
  await SharePlus.instance.share(ShareParams(text: text));
}
