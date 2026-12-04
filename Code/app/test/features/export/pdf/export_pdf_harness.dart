// Story 8.4 · tiện ích dùng chung cho test xuất Sổ gia phả PDF (không phải file test, chỉ được import).
// Dữ liệu dựng từ sampleFamily() và nhân vật hư cấu; không có dữ liệu thật.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/theme.dart';
import 'package:nepnha/features/export/pdf/pdf_export_controller.dart';
import 'package:nepnha/features/export/pdf/pdf_export_screen.dart';
import 'package:nepnha/features/family_rules/controller/family_rules_controller.dart';
import 'package:nepnha/services/pdf_export_service.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/fakes.dart';
import 'package:nepnha_core/testing/sample_family.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../family_rules/family_rules_harness.dart';

/// "Hôm nay" giờ Việt Nam của [exportClock]: 17:30 UTC ngày 05/01 = 00:30 ngày 06/01 (UTC+7).
const exportToday = SolarDate(2027, 1, 6);
final exportClock = FixedClock(DateTime.utc(2027, 1, 5, 17, 30));

FamilySchedule get emptySchedule => (
  gio: <GioOccurrence>[],
  needs: <FamilyRuleNeed>[],
  holidays: <HolidayOccurrence>[],
  reminders: <PlannedReminder>[],
);

/// Hôm nay theo giờ Việt Nam của [clock].
SolarDate todayOf(Clock clock) {
  final now = clock.nowUtc().add(const Duration(hours: 7));
  return SolarDate(now.year, now.month, now.day);
}

/// Lịch thật của provider 3.4 cho [snapshot] tại [clock] (mặc định [exportClock]).
Future<FamilySchedule> scheduleFor(
  FamilySnapshot snapshot, {
  Clock? clock,
}) async {
  final c = makeFamilyContainer(
    snapshot: snapshot,
    clock: clock ?? exportClock,
  );
  c.listen(familyScheduleProvider, (_, _) {});
  await flush();
  return c.read(familyScheduleProvider.future);
}

/// Phông đọc thẳng từ tệp (cwd khi chạy test là `Code/app`).
BookFonts loadTestFonts() {
  pw.Font read(String path) =>
      pw.Font.ttf(ByteData.sublistView(File(path).readAsBytesSync()));
  return (regular: read(bookFontRegular), bold: read(bookFontBold));
}

/// Mọi chuỗi của sổ: tiêu đề, bìa, tiêu đề phần, tiêu đề mục, dòng.
List<String> allText(PdfBook b) => [
  b.title,
  ...b.cover,
  for (final s in b.sections) ...[
    s.title,
    for (final e in s.entries) ...[e.heading, ...e.lines],
  ],
];

/// Phần có tiêu đề [title]; không có thì fail rõ.
BookSection sectionOf(PdfBook b, String title) {
  for (final s in b.sections) {
    if (s.title == title) return s;
  }
  fail(
    'Không có phần "$title"; các phần: ${b.sections.map((s) => s.title).toList()}',
  );
}

/// Dòng của mục đầu tiên có tiêu đề [heading] trong phần [section]; không có thì fail rõ.
List<String> entryLines(PdfBook b, String section, String heading) {
  final s = sectionOf(b, section);
  for (final e in s.entries) {
    if (e.heading == heading) return e.lines;
  }
  fail(
    'Phần "$section" không có mục "$heading"; các mục: '
    '${s.entries.map((e) => e.heading).toList()}',
  );
}

/// Mọi dòng của phần [section].
List<String> sectionLines(PdfBook b, String section) => [
  for (final e in sectionOf(b, section).entries) ...e.lines,
];

String _name(FamilySnapshot s, String id) => s.personById(id)!.fullName;

const tc20HoaSourceId = 'c0a8e3f1-7d2b-4c6e-9f10-2b3c4d5e6f70';

/// TC20: người còn sống Hòa có đủ trường nhạy cảm (đánh dấu bằng chuỗi lạ để dò),
/// có nguồn ngày mất và ảnh; người đã mất Khang có quê quán (đối chứng phải in).
FamilySnapshot tc20Family() {
  final base = sampleFamily();
  return base.copyWith(
    persons: [
      for (final p in base.persons)
        if (p.id == hoaId)
          p.copyWith(
            birthYear: 1777,
            hometown: 'QUE-SONG-1',
            burialPlace: 'MO-SONG-1',
            biography: 'TIEUSU-SONG-1',
            birthOrder: 9,
            photoPath: 'media/anh/hoa-song.jpg',
          )
        else if (p.id == khangId)
          p.copyWith(hometown: 'QUE-MAT-1')
        else
          p,
    ],
    dateSources: [
      ...base.dateSources,
      const DateSource(
        id: tc20HoaSourceId,
        personId: hoaId,
        kind: DateSourceKind.oral,
        note: 'NGUON-SONG-1',
      ),
    ],
  );
}

String _uuid(int group, int n) =>
    '00000000-0000-4000-${group.toString().padLeft(4, '0')}-'
    '${n.toString().padLeft(12, '0')}';

const _bio =
    'Ông bà sống hiền hậu, chăm lo ruộng vườn, dạy con cháu giữ nếp nhà, '
    'thờ cúng tổ tiên chu đáo. ';

/// Gia phả hư cấu [people] người: đời đầu một cặp vợ chồng, mỗi đời sau 25 người
/// (chỉ số chẵn là con của một cặp đời trước, chỉ số lẻ là dâu/rể lấy người liền trước),
/// liên thông nên mọi người tính được đời; 200 người → 9 đời. Nửa đầu đã mất, có ngày
/// mất âm `confirmed` (ngày ≤ 28) và tiểu sử ~300 ký tự có dấu; người còn sống có năm
/// sinh, quê quán; đúng một `isSelf` ở đời cuối.
FamilySnapshot bigFamily({int people = 200}) {
  final base = sampleFamily();
  final persons = <Person>[];
  final marriages = <Marriage>[];
  final deathDates = <DeathDate>[];
  var prevCouples = <(String, String)>[];
  var lastGenStart = 0;
  for (var gen = 0; persons.length < people; gen++) {
    final size = gen == 0 ? 2 : 25;
    final couples = <(String, String)>[];
    lastGenStart = persons.length;
    for (var i = 0; i < size && persons.length < people; i++) {
      final n = persons.length;
      final id = _uuid(8000, n);
      final living = n >= people ~/ 2;
      final parents = gen > 0 && i.isEven
          ? prevCouples[(i ~/ 2) % prevCouples.length]
          : null;
      final male = i.isEven;
      persons.add(
        Person(
          id: id,
          fullName:
              '${male ? 'Trần Văn' : 'Lê Thị'} Hư Cấu Đời ${gen + 1} Số $i',
          gender: male ? Gender.male : Gender.female,
          fatherId: parents?.$1,
          motherId: parents?.$2,
          birthYear: 1800 + gen * 25 + i,
          hometown: 'Làng Hư Cấu ${n % 7}',
          biography: living ? null : (_bio * 4).substring(0, 300),
          isLiving: living,
        ),
      );
      if (!living) {
        deathDates.add(
          DeathDate(
            personId: id,
            lunarDate: LunarDate(1950 + n % 60, 1 + n % 12, 1 + n % 28),
            region: Region.north,
            calendarTz: CalendarTz.utc7,
            status: DateStatus.confirmed,
          ),
        );
      }
      if (i.isOdd) {
        final spouse = persons[n - 1].id;
        marriages.add(
          Marriage(
            id: _uuid(9000, n),
            personAId: spouse,
            personBId: id,
            orderIndex: 1,
          ),
        );
        couples.add((spouse, id));
      }
    }
    prevCouples = couples;
  }
  persons[lastGenStart] = persons[lastGenStart].copyWith(
    isSelf: true,
    isLiving: true,
  );
  return FamilySnapshot(
    household: base.household,
    persons: persons,
    marriages: marriages,
    deathDates: deathDates,
    dateSources: const [],
    recordings: const [],
    familyRules: base.familyRules,
    customRules: base.customRules,
  );
}

/// Bộ chia sẻ giả: ghi lại mỗi lần gọi; [gate] giữ việc chia sẻ chưa xong; [error] ném ra.
final class FakeSharer {
  final calls = <({Uint8List bytes, String fileName})>[];
  Completer<void>? gate;
  Object? error;

  Future<void> call(Uint8List bytes, String fileName) async {
    calls.add((bytes: bytes, fileName: fileName));
    if (error != null) throw error!;
    if (gate != null) await gate!.future;
  }
}

/// Override cho màn xuất: kho [snapshot], đồng hồ, phông từ tệp (hoặc [fonts]), bộ chia sẻ.
List<Override> exportOverrides({
  FamilySnapshot? snapshot,
  Clock? clock,
  required PdfSharer sharer,
  Future<BookFonts> Function(Ref ref)? fonts,
}) => [
  storeOverride(snapshot ?? sampleFamily()),
  familyClockProvider.overrideWithValue(clock ?? exportClock),
  bookFontsProvider.overrideWith(fonts ?? (ref) async => loadTestFonts()),
  pdfSharerProvider.overrideWithValue(sharer),
];

Widget _app(Widget home, double textScale) => MaterialApp(
  theme: buildNepNhaTheme(),
  locale: const Locale('vi'),
  supportedLocales: const [Locale('vi')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context)
        .copyWith(textScaler: TextScaler.linear(textScale)),
    child: child!,
  ),
  home: home,
);

/// Mở màn Xuất sổ; trả container để gọi controller trực tiếp.
Future<ProviderContainer> pumpPdfExport(
  WidgetTester tester, {
  FamilySnapshot? snapshot,
  Clock? clock,
  required PdfSharer sharer,
  Future<BookFonts> Function(Ref ref)? fonts,
  Size size = const Size(480, 1200),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: exportOverrides(
        snapshot: snapshot,
        clock: clock,
        sharer: sharer,
        fonts: fonts,
      ),
      child: _app(const PdfExportScreen(), textScale),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(
    tester.element(find.byType(PdfExportScreen)),
  );
}

/// Bơm (kèm thời gian thật cho việc ngoài vùng giả) tới khi [done] hoặc hết lượt; fail kèm [reason].
Future<void> pumpUntil(
  WidgetTester tester,
  bool Function() done, {
  required String reason,
  int rounds = 300,
}) async {
  for (var i = 0; i < rounds && !done(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 10));
  }
  expect(done(), isTrue, reason: reason);
}

/// Tên hiển thị của người [id] trong sampleFamily (để assert không gõ lại tên).
String sampleName(String id) => _name(sampleFamily(), id);
