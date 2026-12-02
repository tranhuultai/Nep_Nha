// Story 1.3 · M1 Domain Extraction (RED) · luật phụ thuộc kiến trúc (quét tĩnh lib/).
//
// Nguồn luật: team-rules §4a, CLEAN-ARCHITECTURE-MVVM-PLAN §6, §11, §16 (M1),
// §26.2, §27.1 và active-story.json (Story 1.3, M1).
//
// Cách làm: bộ quét là hàm thuần nhận `Map<đường dẫn lib, nội dung>` nên có thể
// (1) tự kiểm bằng dữ liệu ảo (nhóm "bộ quét tự kiểm") để chứng minh nó THỰC SỰ
// bắt vi phạm và báo tên file, rồi (2) chạy trên lib/ thật (cwd = Code/app).
//
// RED hợp lệ ở baseline 0138369 (contract chưa tách):
//   - lib/domain/ chưa có 10 file hợp đồng M1;
//   - 13 symbol cần dời vẫn khai báo ở data/ (không ở domain/);
//   - còn `_mediaPrefix`/`_mediaPathsOf` private (chưa một nguồn luật);
//   - còn chu trình import data/family_repository ↔ data/reminder_repository (F5).
// Các nhóm tự kiểm và các luật "không file ngoài data/ import shim", "import nội
// bộ phân giải được" PASS ngay ở baseline (không giả lập thất bại).
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Bộ quét thuần (không đụng hệ thống tệp)
// ─────────────────────────────────────────────────────────────────────────────

/// Một directive `import`/`export`/`part` trong file lib.
final class _Directive {
  const _Directive(this.kind, this.uris, this.line);

  /// `import`, `export` hoặc `part` (gồm `part of`).
  final String kind;

  /// Mọi URI chuỗi trong directive (gồm cả nhánh `if (dart.library...)`).
  final List<String> uris;

  /// Dòng bắt đầu (tính từ 1).
  final int line;
}

final _blockComment = RegExp(r'/\*[\s\S]*?\*/');
final _lineComment = RegExp(r'//.*$', multiLine: true);
final _directivePattern = RegExp(
  r'^[ \t]*(import|export|part)\s+([^;]*);',
  multiLine: true,
);
final _quoted = RegExp(r'''(["'])(.*?)\1''');

/// Bỏ comment nhưng giữ nguyên số dòng.
String _stripComments(String text) {
  final noBlock = text.replaceAllMapped(
    _blockComment,
    (m) => '\n' * '\n'.allMatches(m[0]!).length,
  );
  return noBlock.replaceAll(_lineComment, '');
}

List<_Directive> _directives(String strippedText) {
  final out = <_Directive>[];
  for (final m in _directivePattern.allMatches(strippedText)) {
    final kind = m[1]!;
    final body = m[2]!.trimLeft();
    final isUriDirective = body.startsWith('"') || body.startsWith("'");
    final isPartOf = kind == 'part' && body.startsWith('of ');
    if (kind == 'part' ? !(isUriDirective || isPartOf) : !isUriDirective) {
      continue;
    }
    final line = '\n'.allMatches(strippedText.substring(0, m.start)).length + 1;
    out.add(
      _Directive(kind, [for (final q in _quoted.allMatches(body)) q[2]!], line),
    );
  }
  return out;
}

/// Phân giải [uri] (trong file [from], đường dẫn tương đối `lib/`) về đường dẫn
/// tương đối `lib/` nếu là file của app; `null` nếu là dart:/package khác.
String? _resolveInternal(String from, String uri) {
  const self = 'package:nepnha/';
  if (uri.startsWith(self)) return uri.substring(self.length);
  if (uri.contains(':')) return null;
  return Uri.parse('file:///$from').resolve(uri).path.substring(1);
}

bool _isGenerated(String path) =>
    path.endsWith('.g.dart') || path.endsWith('.freezed.dart');

const _forbiddenDartLibraries = <String>{
  'io',
  'ui',
  'html',
  'ffi',
  'isolate',
  'mirrors',
  'js',
  'js_interop',
  'js_interop_unsafe',
  'js_util',
  'web_gl',
  'web_audio',
  'web_sql',
  'indexed_db',
  'svg',
};

const _packageHints = <String, String>{
  'package:flutter': 'Flutter',
  'package:riverpod': 'Riverpod',
  'package:flutter_riverpod': 'Riverpod',
  'package:drift': 'drift',
  'package:sqlite': 'sqlite',
  'package:sqflite': 'sqlite',
  'package:firebase': 'Firebase',
  'package:cloud_firestore': 'Firebase',
  'package:path_provider': 'path_provider',
  'package:uuid': 'uuid (Domain M1 không cần)',
};

/// Lý do vi phạm của [uri] trong file domain [from], hoặc `null` nếu hợp lệ.
String? _domainUriProblem(String from, String uri) {
  if (uri.startsWith('dart:')) {
    final lib = uri.substring('dart:'.length);
    return _forbiddenDartLibraries.contains(lib)
        ? 'dart:$lib bị cấm trong Domain (nền tảng/IO)'
        : null;
  }
  if (uri == 'package:nepnha_core/nepnha_core.dart') return null;
  if (uri.startsWith('package:nepnha_core/')) {
    return 'chỉ được import package:nepnha_core/nepnha_core.dart '
        '(cấm nepnha_core/testing và nepnha_core/src)';
  }
  final internal = _resolveInternal(from, uri);
  if (internal != null) {
    return internal.startsWith('domain/')
        ? null
        : 'Domain không được phụ thuộc lib/$internal (ngoài domain/)';
  }
  for (final entry in _packageHints.entries) {
    if (uri.startsWith(entry.key)) return '${entry.value} bị cấm trong Domain';
  }
  return 'phụ thuộc ngoài whitelist (Domain chỉ dart:* an toàn, '
      'package:nepnha_core/nepnha_core.dart và file trong domain/)';
}

final _riverpodAnnotation = RegExp(r'@(?:Riverpod|riverpod|ProviderFor)\b');

/// Vi phạm trực tiếp trong lib/domain: import/export/part, URI, file sinh mã,
/// annotation Riverpod. Mỗi dòng có tên file (và số dòng).
List<String> domainViolations(Map<String, String> libFiles) {
  final out = <String>[];
  for (final entry in libFiles.entries) {
    final path = entry.key;
    if (!path.startsWith('domain/')) continue;
    final where = 'lib/$path';
    if (_isGenerated(path)) {
      out.add('$where: file sinh mã không được có trong Domain');
      continue;
    }
    final text = _stripComments(entry.value);
    for (final d in _directives(text)) {
      if (d.kind == 'part') {
        out.add('$where:${d.line}: part/part of bị cấm trong Domain');
        continue;
      }
      for (final uri in d.uris) {
        final problem = _domainUriProblem(path, uri);
        if (problem != null) out.add("$where:${d.line}: $problem ('$uri')");
      }
    }
    for (final m in _riverpodAnnotation.allMatches(text)) {
      final line = '\n'.allMatches(text.substring(0, m.start)).length + 1;
      out.add('$where:$line: annotation Riverpod (${m[0]}) bị cấm trong Domain');
    }
  }
  return out;
}

/// Đồ thị import/export giữa các file app (bỏ `part`, bỏ file sinh mã).
Map<String, Set<String>> importGraph(Map<String, String> libFiles) {
  final graph = <String, Set<String>>{};
  for (final entry in libFiles.entries) {
    if (_isGenerated(entry.key)) continue;
    final edges = graph.putIfAbsent(entry.key, () => <String>{});
    for (final d in _directives(_stripComments(entry.value))) {
      if (d.kind == 'part') continue;
      for (final uri in d.uris) {
        final target = _resolveInternal(entry.key, uri);
        if (target != null && libFiles.containsKey(target)) edges.add(target);
      }
    }
  }
  return graph;
}

/// Bao đóng: mọi file ngoài domain/ mà một file domain tới được qua chuỗi
/// import/export (kèm chuỗi đường đi).
List<String> domainClosureViolations(Map<String, String> libFiles) {
  final graph = importGraph(libFiles);
  final out = <String>[];
  for (final start in graph.keys.where((p) => p.startsWith('domain/'))) {
    final parent = <String, String>{};
    final queue = <String>[start];
    final seen = <String>{start};
    while (queue.isNotEmpty) {
      final current = queue.removeAt(0);
      for (final next in graph[current] ?? const <String>{}) {
        if (!seen.add(next)) continue;
        parent[next] = current;
        queue.add(next);
        if (!next.startsWith('domain/')) {
          final chain = <String>[next];
          for (var p = parent[next]; p != null; p = parent[p]) {
            chain.insert(0, p);
          }
          out.add(
            'lib/$start phụ thuộc gián tiếp vào lib/$next qua '
            '${chain.map((e) => 'lib/$e').join(' -> ')}',
          );
        }
      }
    }
  }
  return out;
}

/// Các thành phần liên thông mạnh có chu trình (Tarjan), mỗi thành phần là danh
/// sách file đã sắp xếp.
List<List<String>> importCycles(Map<String, String> libFiles) {
  final graph = importGraph(libFiles);
  var counter = 0;
  final index = <String, int>{};
  final low = <String, int>{};
  final onStack = <String>{};
  final stack = <String>[];
  final cycles = <List<String>>[];

  void visit(String v) {
    index[v] = low[v] = counter++;
    stack.add(v);
    onStack.add(v);
    for (final w in graph[v] ?? const <String>{}) {
      if (!index.containsKey(w)) {
        visit(w);
        low[v] = math.min(low[v]!, low[w]!);
      } else if (onStack.contains(w)) {
        low[v] = math.min(low[v]!, index[w]!);
      }
    }
    if (low[v] == index[v]) {
      final component = <String>[];
      String w;
      do {
        w = stack.removeLast();
        onStack.remove(w);
        component.add(w);
      } while (w != v);
      final selfLoop = graph[v]?.contains(v) ?? false;
      if (component.length > 1 || selfLoop) cycles.add(component..sort());
    }
  }

  for (final v in graph.keys.toList()..sort()) {
    if (!index.containsKey(v)) visit(v);
  }
  return cycles;
}

/// Các file (không sinh mã) khai báo [name] ở mức top-level: lớp/enum/mixin/
/// typedef, hàm, hoặc hằng/biến.
List<String> declaredIn(Map<String, String> libFiles, String name) {
  final id = RegExp.escape(name);
  final patterns = <RegExp>[
    RegExp(
      '^[ \\t]*(?:(?:abstract|base|final|interface|sealed|mixin)\\s+)*'
      '(?:class|enum|mixin|typedef|extension\\s+type)\\s+$id\\b',
      multiLine: true,
    ),
    RegExp('^[A-Za-z_][\\w<>?,\\[\\] ]*\\s+$id\\s*[(<]', multiLine: true),
    RegExp(
      '^(?:const|final)\\s+(?:[\\w<>?]+\\s+)?$id\\s*=',
      multiLine: true,
    ),
  ];
  final out = <String>[];
  for (final entry in libFiles.entries) {
    if (_isGenerated(entry.key)) continue;
    final text = _stripComments(entry.value);
    if (patterns.any((p) => p.hasMatch(text))) out.add(entry.key);
  }
  return out..sort();
}

const _shimFiles = <String>{
  'data/family_repository.dart',
  'data/person_repository.dart',
  'data/death_date_repository.dart',
  'data/recording_repository.dart',
  'data/family_rules_repository.dart',
  'data/reminder_repository.dart',
  'data/media_storage.dart',
};

/// File NGOÀI lib/data/ import hoặc export một trong 7 file shim.
List<String> shimConsumerViolations(Map<String, String> libFiles) {
  final out = <String>[];
  for (final entry in libFiles.entries) {
    if (entry.key.startsWith('data/') || _isGenerated(entry.key)) continue;
    for (final d in _directives(_stripComments(entry.value))) {
      if (d.kind == 'part') continue;
      for (final uri in d.uris) {
        final target = _resolveInternal(entry.key, uri);
        if (target != null && _shimFiles.contains(target)) {
          out.add(
            'lib/${entry.key}:${d.line}: ${d.kind} compat shim lib/$target '
            "('$uri')",
          );
        }
      }
    }
  }
  return out;
}

/// Directive nội bộ trỏ tới file không tồn tại (kiểm chính bộ phân giải).
List<String> unresolvedInternalImports(Map<String, String> libFiles) {
  final out = <String>[];
  for (final entry in libFiles.entries) {
    for (final d in _directives(_stripComments(entry.value))) {
      for (final uri in d.uris) {
        final target = _resolveInternal(entry.key, uri);
        if (target != null && !libFiles.containsKey(target)) {
          out.add('lib/${entry.key}:${d.line}: ${d.kind} tới lib/$target không có');
        }
      }
    }
  }
  return out;
}

Map<String, String> _loadLib() {
  final lib = Directory('lib');
  if (!lib.existsSync()) {
    fail(
      'Không thấy thư mục lib/ (cwd = ${Directory.current.path}); '
      'chạy `flutter test` từ Code/app.',
    );
  }
  final files = <String, String>{};
  for (final e in lib.listSync(recursive: true, followLinks: false)) {
    if (e is File && e.path.endsWith('.dart')) {
      final rel = e.path.replaceAll(r'\', '/');
      final key = rel.substring(rel.indexOf('lib/') + 'lib/'.length);
      files[key] = e.readAsStringSync();
    }
  }
  return files;
}

/// 10 file hợp đồng M1 (active-story.json, assignments.tv2-data-backend).
const _m1DomainFiles = <String>[
  'domain/repositories/family_repository.dart',
  'domain/repositories/person_repository.dart',
  'domain/repositories/death_date_repository.dart',
  'domain/repositories/recording_repository.dart',
  'domain/repositories/family_rules_repository.dart',
  'domain/repositories/reminder_repository.dart',
  'domain/repositories/media_storage.dart',
  'domain/entities/stored_reminder.dart',
  'domain/entities/media_cleanup_incomplete.dart',
  'domain/services/media_path_rules.dart',
];

/// Symbol dời về domain → file canonical duy nhất được khai báo.
const _movedSymbols = <String, String>{
  'FamilyRepository': 'domain/repositories/family_repository.dart',
  'PersonRepository': 'domain/repositories/person_repository.dart',
  'DeathDateRepository': 'domain/repositories/death_date_repository.dart',
  'RecordingRepository': 'domain/repositories/recording_repository.dart',
  'FamilyRulesRepository': 'domain/repositories/family_rules_repository.dart',
  'ReminderRepository': 'domain/repositories/reminder_repository.dart',
  'MediaStorage': 'domain/repositories/media_storage.dart',
  'ReminderKind': 'domain/entities/stored_reminder.dart',
  'StoredReminder': 'domain/entities/stored_reminder.dart',
  'MediaCleanupIncomplete': 'domain/entities/media_cleanup_incomplete.dart',
  'mediaPrefix': 'domain/services/media_path_rules.dart',
  'isValidMediaPath': 'domain/services/media_path_rules.dart',
  'mediaPathsOf': 'domain/services/media_path_rules.dart',
};

void main() {
  // ───────────────────────────────────────────────────────────────────────────
  // Bộ quét tự kiểm: dữ liệu ảo → phải bắt vi phạm và nêu tên file.
  // (PASS ngay ở baseline vì kiểm công cụ quét, không kiểm production.)
  // ───────────────────────────────────────────────────────────────────────────
  group('M1 bộ quét tự kiểm (lib ảo)', () {
    const file = 'domain/repositories/x_repository.dart';

    List<String> scan(String source) => domainViolations({file: source});

    test('M1 Domain sạch (dart:async + nepnha_core + file trong domain) → 0 vi phạm',
        () {
      final problems = domainViolations({
        file: '''
import 'dart:async';
import 'dart:collection';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha/domain/entities/stored_reminder.dart';
import '../services/media_path_rules.dart';
export 'package:nepnha/domain/services/media_path_rules.dart';
''',
        'domain/entities/stored_reminder.dart': '',
        'domain/services/media_path_rules.dart': '',
      });

      expect(problems, isEmpty);
    });

    test('M1 bắt import Flutter/Riverpod/drift/Firebase/path_provider/uuid kèm tên file',
        () {
      for (final uri in const [
        'package:flutter/material.dart',
        'package:flutter_riverpod/flutter_riverpod.dart',
        'package:riverpod_annotation/riverpod_annotation.dart',
        'package:drift/drift.dart',
        'package:sqlite3/sqlite3.dart',
        'package:firebase_auth/firebase_auth.dart',
        'package:cloud_firestore/cloud_firestore.dart',
        'package:path_provider/path_provider.dart',
        'package:uuid/uuid.dart',
        'package:equatable/equatable.dart',
      ]) {
        final problems = scan("import '$uri';\n");

        expect(problems, hasLength(1), reason: uri);
        expect(problems.single, contains('lib/$file:1'), reason: uri);
        expect(problems.single, contains(uri), reason: uri);
      }
    });

    test('M1 bắt dart:io, dart:ui, dart:html, dart:ffi, dart:isolate', () {
      for (final lib in const ['io', 'ui', 'html', 'ffi', 'isolate']) {
        final problems = scan("import 'dart:$lib';\n");

        expect(problems, hasLength(1), reason: lib);
        expect(problems.single, contains('dart:$lib'), reason: lib);
      }
    });

    test('M1 bắt nepnha_core/testing và nepnha_core/src, cho phép nepnha_core.dart',
        () {
      expect(scan("import 'package:nepnha_core/nepnha_core.dart';"), isEmpty);
      expect(
        scan("import 'package:nepnha_core/testing/sample_family.dart';"),
        hasLength(1),
      );
      expect(
        scan("import 'package:nepnha_core/src/models/family.dart';"),
        hasLength(1),
      );
    });

    test('M1 bắt import data/infrastructure/presentation/app (canonical và tương đối)',
        () {
      for (final uri in const [
        'package:nepnha/data/family_repository.dart',
        'package:nepnha/infrastructure/storage/x.dart',
        'package:nepnha/presentation/person/routes.dart',
        'package:nepnha/app/router.dart',
        '../../data/family_repository.dart',
        '../../features/person/routes.dart',
      ]) {
        final problems = scan("import '$uri';\n");

        expect(problems, hasLength(1), reason: uri);
        expect(problems.single, contains('lib/$file:1'), reason: uri);
      }
    });

    test('M1 bắt export cũng như import, và URI trong nhánh `if (dart.library...)`',
        () {
      expect(scan("export 'package:flutter/widgets.dart';"), hasLength(1));
      expect(
        scan(
          "import 'stub.dart' if (dart.library.io) 'package:flutter/io.dart';",
        ),
        isNotEmpty,
      );
    });

    test('M1 bắt part, part of, file .g.dart và annotation Riverpod', () {
      expect(scan("part 'x_repository.g.dart';"), hasLength(1));
      expect(scan("part of 'x_repository.dart';"), hasLength(1));
      expect(
        domainViolations({'domain/repositories/x.g.dart': ''}),
        [contains('lib/domain/repositories/x.g.dart')],
      );
      expect(
        scan('@Riverpod(keepAlive: true)\nint x(Ref ref) => 1;'),
        [contains('lib/$file:1')],
      );
      expect(scan('@riverpod\nint y() => 1;'), hasLength(1));
    });

    test('M1 bỏ qua import nằm trong comment', () {
      final problems = scan('''
// import 'package:flutter/material.dart';
/* import 'package:drift/drift.dart';
   import 'package:firebase_core/firebase_core.dart'; */
/// @Riverpod(keepAlive: true)
import 'package:nepnha_core/nepnha_core.dart';
''');

      expect(problems, isEmpty);
    });

    test('M1 chỉ xét file trong domain/', () {
      final problems = domainViolations({
        'data/family_repository.dart': "import 'package:flutter/material.dart';",
      });

      expect(problems, isEmpty);
    });

    test('M1 bao đóng bắt phụ thuộc gián tiếp ra ngoài domain và nêu chuỗi', () {
      final problems = domainClosureViolations({
        'domain/a.dart': "import 'b.dart';",
        'domain/b.dart': "export '../data/c.dart';",
        'data/c.dart': "import 'package:nepnha/app/d.dart';",
        'app/d.dart': '',
      });

      expect(
        problems,
        contains(
          'lib/domain/a.dart phụ thuộc gián tiếp vào lib/data/c.dart qua '
          'lib/domain/a.dart -> lib/domain/b.dart -> lib/data/c.dart',
        ),
      );
    });

    test('M1 bao đóng của domain khép kín → 0 vi phạm', () {
      final problems = domainClosureViolations({
        'domain/a.dart': "import 'b.dart';",
        'domain/b.dart': '',
        'data/c.dart': "import 'package:nepnha/domain/a.dart';",
      });

      expect(problems, isEmpty);
    });

    test('M1 phát hiện chu trình import/export (kiểu F5) và nêu cả hai file', () {
      final cycles = importCycles({
        'data/family_repository.dart': "import 'reminder_repository.dart';",
        'data/reminder_repository.dart': "import 'family_repository.dart';",
        'data/other.dart': "import 'family_repository.dart';",
      });

      expect(cycles, [
        ['data/family_repository.dart', 'data/reminder_repository.dart'],
      ]);
    });

    test('M1 phát hiện tự import và chu trình 3 file; đồ thị không vòng → rỗng',
        () {
      expect(
        importCycles({'a.dart': "import 'a.dart';"}),
        [
          ['a.dart'],
        ],
      );
      expect(
        importCycles({
          'a.dart': "import 'b.dart';",
          'b.dart': "export 'c.dart';",
          'c.dart': "import 'a.dart';",
        }),
        [
          ['a.dart', 'b.dart', 'c.dart'],
        ],
      );
      expect(
        importCycles({
          'a.dart': "import 'b.dart';",
          'b.dart': "import 'c.dart';",
          'c.dart': '',
        }),
        isEmpty,
      );
    });

    test('M1 declaredIn nhận lớp/interface/enum/hàm/hằng, bỏ qua .g.dart, '
        'lời gọi và comment', () {
      final files = {
        'a.dart': '''
abstract interface class Foo implements Bar {}
enum Kind { a }
bool isOk(String s) => true;
const prefix = 'x/';
final class Baz {}
''',
        'b.dart': '''
// class Foo {}
void use() {
  final r = isOk('x');
  const prefix = 'y';
}
''',
        'c.g.dart': 'class Foo {}',
      };

      expect(declaredIn(files, 'Foo'), ['a.dart']);
      expect(declaredIn(files, 'Kind'), ['a.dart']);
      expect(declaredIn(files, 'isOk'), ['a.dart']);
      expect(declaredIn(files, 'prefix'), ['a.dart']);
      expect(declaredIn(files, 'Baz'), ['a.dart']);
      expect(declaredIn(files, 'Missing'), isEmpty);
    });

    test('M1 declaredIn thấy khai báo trùng ở hai nơi (lớp public 2 nơi)', () {
      final files = {
        'domain/x.dart': 'abstract interface class FamilyRepository {}',
        'data/x.dart': 'abstract interface class FamilyRepository {}',
      };

      expect(declaredIn(files, 'FamilyRepository'), ['data/x.dart', 'domain/x.dart']);
    });

    test('M1 shimConsumerViolations bắt file ngoài data/ import hoặc export shim',
        () {
      final problems = shimConsumerViolations({
        'app/x.dart': "import 'package:nepnha/data/family_repository.dart';",
        'features/y.dart': "export '../data/media_storage.dart';",
        'data/z.dart': "import 'family_repository.dart';",
        'domain/ok.dart': "import 'package:nepnha_core/nepnha_core.dart';",
        'data/family_repository.dart': '',
        'data/media_storage.dart': '',
      });

      expect(problems, hasLength(2));
      expect(problems[0], contains('lib/app/x.dart:1'));
      expect(problems[1], contains('lib/features/y.dart:1'));
    });

    test('M1 unresolvedInternalImports bắt import nội bộ trỏ tới file không có', () {
      final problems = unresolvedInternalImports({
        'a.dart': "import 'package:nepnha/missing.dart';\nimport 'b.dart';",
        'b.dart': '',
      });

      expect(problems, ['lib/a.dart:1: import tới lib/missing.dart không có']);
    });
  });

  // ───────────────────────────────────────────────────────────────────────────
  // lib/ thật
  // ───────────────────────────────────────────────────────────────────────────
  group('M1 lib/ thật · phạm vi quét', () {
    test('M1 mọi import/export/part nội bộ trong lib phân giải về file tồn tại '
        '(bộ phân giải đáng tin; nền cho các luật bên dưới)', () {
      expect(unresolvedInternalImports(_loadLib()), isEmpty);
    });

    test('M1 lib/domain có đủ 10 file hợp đồng M1 (chống pass rỗng khi chưa tách)',
        () {
      final files = _loadLib();

      final missing = [
        for (final f in _m1DomainFiles)
          if (!files.containsKey(f)) 'lib/$f',
      ];

      expect(
        missing,
        isEmpty,
        reason: 'M1 chưa tách đủ hợp đồng về domain/: thiếu các file trên',
      );
    });
  });

  group('M1 Domain thuần', () {
    test('M1 domain chỉ import/export dart:* an toàn, '
        'package:nepnha_core/nepnha_core.dart và file trong domain/', () {
      expect(domainViolations(_loadLib()), isEmpty);
    });

    test('M1 bao đóng import/export của mỗi file domain không rời domain/', () {
      expect(domainClosureViolations(_loadLib()), isEmpty);
    });

    test('M1 domain không chứa file sinh mã, part hay annotation Riverpod', () {
      // Đã nằm trong domainViolations; tách riêng để lỗi dễ đọc: lọc theo loại.
      final problems = domainViolations(_loadLib())
          .where(
            (p) =>
                p.contains('file sinh mã') ||
                p.contains('part/part of') ||
                p.contains('annotation Riverpod'),
          )
          .toList();

      expect(problems, isEmpty);
    });
  });

  group('M1 hết vòng import F5', () {
    test('M1 lib/ không có chu trình import/export '
        '(đặc biệt data/family_repository ↔ data/reminder_repository)', () {
      final cycles = importCycles(_loadLib());

      expect(
        cycles.map((c) => c.map((f) => 'lib/$f').join(' <-> ')).toList(),
        isEmpty,
        reason: 'chu trình import/export còn tồn tại',
      );
    });
  });

  group('M1 một nguồn khai báo cho symbol đã dời', () {
    _movedSymbols.forEach((symbol, home) {
      test('M1 $symbol khai báo đúng một lần, tại $home', () {
        expect(
          declaredIn(_loadLib(), symbol),
          [home],
          reason: '$symbol phải chỉ được khai báo ở $home (không lớp/hàm public '
              'ở hai nơi, không còn bản gốc ở data/)',
        );
      });
    });

    test('M1 không còn bản private nhân bản luật media '
        '(_mediaPrefix, _mediaPathsOf)', () {
      final files = _loadLib();

      final leftovers = [
        for (final name in const ['_mediaPrefix', '_mediaPathsOf'])
          for (final file in declaredIn(files, name)) '$name còn ở lib/$file',
      ];

      expect(leftovers, isEmpty);
    });
  });

  group('M1 compat shim', () {
    test('M1 không file lib/ nào ngoài data/ import hoặc export 7 file shim', () {
      expect(shimConsumerViolations(_loadLib()), isEmpty);
    });
  });
}
