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

// ─────────────────────────────────────────────────────────────────────────────
// M2 Data Extraction (RED) · luật Data canonical (CHỈ THÊM; phần M1 ở trên giữ nguyên)
//
// Nguồn luật: team-rules §4a, CLEAN-ARCHITECTURE-MVVM-PLAN §6, §9.2, §11.2, §16 (M2), §26.2 và
// active-story.json (Story 1.3, M2: AC-M2-07/08/09, D3-01, D3-04, F-01).
//
// RED hợp lệ ở baseline f830187 (M1): 12 file Data canonical chưa tồn tại; symbol đã dời còn khai báo ở
// 7 shim; deleteUnreferencedMedia chưa ở data/stores/media_cleanup.dart. Nhóm "M2 bộ quét tự kiểm" và các
// luật trên lib/ hiện có (chu trình, không shim ngoài shim) PASS ngay vì kiểm công cụ quét/hiện trạng.
// ─────────────────────────────────────────────────────────────────────────────

const _dataCanonicalPrefixes = <String>[
  'data/repositories/',
  'data/stores/',
  'data/models/',
];

/// Phạm vi luật Data (`dataViolations`): thêm datasources/ (cổng nguồn dữ liệu cục bộ) và mappers/ theo
/// cấu trúc canonical của CP2-C (CLEAN-ARCHITECTURE-MVVM-PLAN :264). Chỉ đổi PHẠM VI luật Data;
/// luật DI (M4) vẫn dùng `_dataCanonicalPrefixes` (DI không được import datasources/mappers).
const _dataScopePrefixes = <String>[
  ..._dataCanonicalPrefixes,
  'data/datasources/',
  'data/mappers/',
];

/// Datasources/mappers là lớp mỏng sát Domain: chỉ được import Domain, data/models, nepnha_core,
/// dart:{async,collection,typed_data,convert} (CP2-FIX thu hẹp từ dart:*).
bool _isDataEdge(String path) =>
    path.startsWith('data/datasources/') || path.startsWith('data/mappers/');

/// 12 file Data canonical M2 (active-story.json, assignments.tv2-data-backend).
const _m2DataFiles = <String>[
  'data/models/family_state.dart',
  'data/stores/family_store.dart',
  'data/stores/in_memory_family_store.dart',
  'data/stores/family_integrity.dart',
  'data/stores/media_cleanup.dart',
  'data/repositories/list_ops.dart',
  'data/repositories/store_family_repository.dart',
  'data/repositories/store_person_repository.dart',
  'data/repositories/store_death_date_repository.dart',
  'data/repositories/store_recording_repository.dart',
  'data/repositories/store_family_rules_repository.dart',
  'data/repositories/store_reminder_repository.dart',
];

const _inMemoryStoreFile = 'data/stores/in_memory_family_store.dart';
const _sampleFamilyUri = 'package:nepnha_core/testing/sample_family.dart';

/// Như [_loadLib] nhưng thất bại ngay nếu thiếu file Data canonical (chống pass rỗng của luật thuần).
Map<String, String> _loadM2Lib() {
  final files = _loadLib();
  final missing = [
    for (final f in _m2DataFiles)
      if (!files.containsKey(f)) 'lib/$f',
  ];
  if (missing.isNotEmpty) {
    fail('M2 chưa có ${missing.length}/${_m2DataFiles.length} file Data canonical: ${missing.join(', ')}');
  }
  return files;
}

bool _isDataCanonical(String path) =>
    !_isGenerated(path) && _dataScopePrefixes.any(path.startsWith);

const _dataPackageHints = <String, String>{
  'package:flutter': 'Flutter',
  'package:riverpod': 'Riverpod',
  'package:flutter_riverpod': 'Riverpod',
  'package:riverpod_annotation': 'Riverpod',
  'package:drift': 'drift',
  'package:sqlite': 'sqlite',
  'package:sqflite': 'sqlite',
  'package:firebase': 'Firebase',
  'package:cloud_firestore': 'Firebase',
  'package:path_provider': 'path_provider',
};

/// Lý do vi phạm của [uri] trong file Data canonical [from], hoặc `null` nếu hợp lệ.
String? _dataUriProblem(String from, String uri) {
  if (uri.startsWith('dart:')) {
    final lib = uri.substring('dart:'.length);
    // CP2-FIX (THU HẸP, không nới): datasources/mappers chỉ dart:{async,collection,typed_data,convert}
    // (trước đây mọi dart:*, gồm dart:io/ui/isolate/ffi). Các thư mục Data khác vẫn chỉ async/collection.
    if (lib == 'async' || lib == 'collection') return null;
    if (_isDataEdge(from)) {
      return (lib == 'typed_data' || lib == 'convert')
          ? null
          : 'dart:$lib bị cấm trong datasources/mappers '
              '(chỉ dart:async, dart:collection, dart:typed_data, dart:convert)';
    }
    return 'dart:$lib bị cấm trong Data (chỉ dart:async và dart:collection)';
  }
  if (uri == 'package:nepnha_core/nepnha_core.dart') return null;
  if (uri == _sampleFamilyUri) {
    return from == _inMemoryStoreFile
        ? null
        : 'nepnha_core/testing chỉ được import ở lib/$_inMemoryStoreFile (ngoại lệ ghi nhận)';
  }
  if (uri.startsWith('package:nepnha_core/')) {
    return 'chỉ được import package:nepnha_core/nepnha_core.dart '
        '(cấm nepnha_core/src và nepnha_core/testing ngoài ngoại lệ)';
  }
  final internal = _resolveInternal(from, uri);
  if (internal != null) {
    if (internal.startsWith('domain/')) return null;
    if (_isDataEdge(from)) {
      // mappers/datasources: chỉ Domain + data/models (không repositories/stores/mappers/datasources khác).
      if (internal.startsWith('data/models/') && !_isGenerated(internal)) return null;
      if (_shimFiles.contains(internal)) {
        return 'Data canonical không được import compat shim lib/$internal';
      }
      return 'mappers/datasources không được phụ thuộc lib/$internal (chỉ Domain và data/models/)';
    }
    if (from.startsWith('data/models/')) {
      // models là lá của Data: không biết datasources/mappers (hướng phụ thuộc là mappers → models).
      if (_isDataCanonical(internal) && !_isDataEdge(internal)) return null;
    } else if (_isDataCanonical(internal)) {
      return null; // repositories/, stores/: được cả datasources/ và mappers/.
    }
    if (_shimFiles.contains(internal)) {
      return 'Data canonical không được import compat shim lib/$internal';
    }
    return 'Data không được phụ thuộc lib/$internal '
        '(chỉ Domain và Data canonical: repositories/, stores/, models/, datasources/, mappers/)';
  }
  for (final entry in _dataPackageHints.entries) {
    if (uri.startsWith(entry.key)) return '${entry.value} bị cấm trong Data';
  }
  return 'phụ thuộc ngoài whitelist (Data chỉ dart:async, dart:collection, '
      'package:nepnha_core/nepnha_core.dart, Domain và Data canonical)';
}

/// Vi phạm trực tiếp trong lib/data/{repositories,stores,models}/ (mỗi dòng có tên file và số dòng).
List<String> dataViolations(Map<String, String> libFiles) {
  final out = <String>[];
  for (final entry in libFiles.entries) {
    final path = entry.key;
    if (!_dataScopePrefixes.any(path.startsWith)) continue;
    final where = 'lib/$path';
    if (_isGenerated(path)) {
      out.add('$where: file sinh mã không được có trong Data canonical');
      continue;
    }
    final text = _stripComments(entry.value);
    for (final d in _directives(text)) {
      if (d.kind == 'part') {
        out.add('$where:${d.line}: part/part of bị cấm trong Data canonical');
        continue;
      }
      for (final uri in d.uris) {
        final problem = _dataUriProblem(path, uri);
        if (problem != null) out.add("$where:${d.line}: $problem ('$uri')");
      }
    }
    for (final m in _riverpodAnnotation.allMatches(text)) {
      final line = '\n'.allMatches(text.substring(0, m.start)).length + 1;
      out.add('$where:$line: annotation Riverpod (${m[0]}) bị cấm trong Data canonical');
    }
  }
  return out;
}

/// Cổng `FamilyStore`, model và 6 `Store*Repository` không được biết cài đặt in-memory
/// (`Store*Repository(FamilyStore)` — D3-01).
List<String> dataCouplingViolations(Map<String, String> libFiles) {
  final out = <String>[];
  for (final entry in libFiles.entries) {
    final path = entry.key;
    final mustNotKnowImplementation = path.startsWith('data/repositories/') ||
        path.startsWith('data/models/') ||
        path == 'data/stores/family_store.dart';
    if (!mustNotKnowImplementation || _isGenerated(path)) continue;
    for (final d in _directives(_stripComments(entry.value))) {
      if (d.kind == 'part') continue;
      for (final uri in d.uris) {
        if (_resolveInternal(path, uri) == _inMemoryStoreFile) {
          out.add('lib/$path:${d.line}: ${d.kind} cài đặt in-memory lib/$_inMemoryStoreFile '
              "('$uri') — chỉ được phụ thuộc cổng FamilyStore");
        }
      }
    }
  }
  return out;
}

/// File KHÔNG phải một trong 7 shim mà import/export một shim (gồm cả data/{repositories,stores,models}/).
List<String> shimImportersOutsideShims(Map<String, String> libFiles) {
  final out = <String>[];
  for (final entry in libFiles.entries) {
    if (_shimFiles.contains(entry.key) || _isGenerated(entry.key)) continue;
    for (final d in _directives(_stripComments(entry.value))) {
      if (d.kind == 'part') continue;
      for (final uri in d.uris) {
        final target = _resolveInternal(entry.key, uri);
        if (target != null && _shimFiles.contains(target)) {
          out.add('lib/${entry.key}:${d.line}: ${d.kind} compat shim lib/$target ' "('$uri')");
        }
      }
    }
  }
  return out;
}

final _exportPattern = RegExp(
  r'''^[ \t]*export\s+(["'])([^"']*)\1([^;]*);''',
  multiLine: true,
);

/// Các directive `export` (đã bỏ comment) với bộ lọc `show`/`hide` và danh sách tên.
List<({String uri, String? combinator, List<String> names})> exportsOf(String strippedText) {
  final out = <({String uri, String? combinator, List<String> names})>[];
  for (final m in _exportPattern.allMatches(strippedText)) {
    final rest = m[3]!.trim();
    String? combinator;
    var names = <String>[];
    final c = RegExp(r'^(show|hide)\s+([\s\S]*)$').firstMatch(rest);
    if (c != null) {
      combinator = c[1];
      names = [
        for (final n in c[2]!.split(','))
          if (n.trim().isNotEmpty) n.trim(),
      ];
    }
    out.add((uri: m[2]!, combinator: combinator, names: names));
  }
  return out;
}

/// Symbol public CP1 mà mỗi shim phải còn export (bằng `show`); phần còn lại trong 31 symbol là 9 provider
/// (M4: shim export thêm biến provider + lớp provider sinh từ DI, xem `_legacyProviderSymbols`).
/// Không có FamilyStore/FamilyState/FamilyChange/Store* (D3-04).
const _shimExportedSymbols = <String, Set<String>>{
  'data/family_repository.dart': {
    'FamilyRepository',
    'InMemoryFamilyStore',
    'integrityProblem',
    'upsertBy',
    'InMemoryFamilyRepository',
  },
  'data/person_repository.dart': {'PersonRepository', 'InMemoryPersonRepository'},
  'data/death_date_repository.dart': {
    'DeathDateRepository',
    'InMemoryDeathDateRepository',
  },
  'data/recording_repository.dart': {
    'RecordingRepository',
    'InMemoryRecordingRepository',
  },
  'data/family_rules_repository.dart': {
    'FamilyRulesRepository',
    'InMemoryFamilyRulesRepository',
  },
  'data/reminder_repository.dart': {
    'ReminderKind',
    'StoredReminder',
    'ReminderRepository',
    'InMemoryReminderRepository',
  },
  'data/media_storage.dart': {
    'MediaStorage',
    'isValidMediaPath',
    'MediaCleanupIncomplete',
    'deleteUnreferencedMedia',
    // M3: InMemoryMediaStorage dời sang infrastructure/storage/, shim export lại bằng `show`.
    'InMemoryMediaStorage',
  },
};

/// Hàm provider (@Riverpod(keepAlive: true)) mà mỗi shim TỪNG khai báo ở CP1. M2/M3: còn khai báo tại chỗ;
/// M4: khai báo ở app/dependency_injection/ (xem `_shimToDi`), shim chỉ export lại biến + lớp provider sinh.
const _shimProviderFunctions = <String, List<String>>{
  'data/family_repository.dart': ['inMemoryFamilyStore', 'familyRepository', 'familyReader'],
  'data/person_repository.dart': ['personRepository'],
  'data/death_date_repository.dart': ['deathDateRepository'],
  'data/recording_repository.dart': ['recordingRepository'],
  'data/family_rules_repository.dart': ['familyRulesRepository'],
  'data/reminder_repository.dart': ['reminderRepository'],
  'data/media_storage.dart': ['mediaStorage'],
};

/// Symbol Data M2 → file canonical DUY NHẤT được khai báo (D3-01, plan §6).
const _m2Symbols = <String, String>{
  'InMemoryFamilyStore': 'data/stores/in_memory_family_store.dart',
  'FamilyStore': 'data/stores/family_store.dart',
  'FamilyState': 'data/models/family_state.dart',
  'FamilyChange': 'data/models/family_state.dart',
  'integrityProblem': 'data/stores/family_integrity.dart',
  'upsertBy': 'data/repositories/list_ops.dart',
  'deleteUnreferencedMedia': 'data/stores/media_cleanup.dart',
  'StoreFamilyRepository': 'data/repositories/store_family_repository.dart',
  'StorePersonRepository': 'data/repositories/store_person_repository.dart',
  'StoreDeathDateRepository': 'data/repositories/store_death_date_repository.dart',
  'StoreRecordingRepository': 'data/repositories/store_recording_repository.dart',
  'StoreFamilyRulesRepository': 'data/repositories/store_family_rules_repository.dart',
  'StoreReminderRepository': 'data/repositories/store_reminder_repository.dart',
  'InMemoryFamilyRepository': 'data/repositories/store_family_repository.dart',
  'InMemoryPersonRepository': 'data/repositories/store_person_repository.dart',
  'InMemoryDeathDateRepository': 'data/repositories/store_death_date_repository.dart',
  'InMemoryRecordingRepository': 'data/repositories/store_recording_repository.dart',
  'InMemoryFamilyRulesRepository': 'data/repositories/store_family_rules_repository.dart',
  'InMemoryReminderRepository': 'data/repositories/store_reminder_repository.dart',
};

/// `typedef InMemoryXRepository = StoreXRepository` — alias, KHÔNG phải lớp thứ hai.
const _typedefAliases = <String, String>{
  'InMemoryFamilyRepository': 'StoreFamilyRepository',
  'InMemoryPersonRepository': 'StorePersonRepository',
  'InMemoryDeathDateRepository': 'StoreDeathDateRepository',
  'InMemoryRecordingRepository': 'StoreRecordingRepository',
  'InMemoryFamilyRulesRepository': 'StoreFamilyRulesRepository',
  'InMemoryReminderRepository': 'StoreReminderRepository',
};

// ─────────────────────────────────────────────────────────────────────────────
// M3 Infrastructure boundaries (RED) · luật Infrastructure (CHỈ THÊM; phần M1/M2 giữ nguyên,
// trừ ĐÚNG 2 chỗ trạng thái-M2 về vị trí InMemoryMediaStorage đã được active-story M3 cho phép:
// `_shimExportedSymbols['data/media_storage.dart']` và test đối soát 31 symbol).
//
// Nguồn luật: team-rules §4a, CLEAN-ARCHITECTURE-MVVM-PLAN §4/§9.1/§11.2/§16 (M3),
// `.claude/tv2/work/1.3-M3.plan.md` (AC-M3-1…5).
//
// RED hợp lệ ở baseline f66f69c: lib/infrastructure/storage/in_memory_media_storage.dart chưa tồn tại;
// InMemoryMediaStorage còn khai báo ở shim data/media_storage.dart; shim chưa export symbol này từ
// infrastructure. Nhóm "M3 bộ quét tự kiểm" (lib ảo) PASS ngay vì kiểm công cụ quét.
// ─────────────────────────────────────────────────────────────────────────────

const _infraPrefix = 'infrastructure/';
const _infraMediaFile = 'infrastructure/storage/in_memory_media_storage.dart';

/// Thư mục Data mà Infrastructure được phép import (cổng/mô hình dữ liệu, không phải cài đặt Data).
const _infraAllowedDataDirs = <String>['data/datasources/', 'data/models/'];

/// Lý do vi phạm của [uri] trong file Infrastructure [from], hoặc `null` nếu hợp lệ.
String? _infraUriProblem(String from, String uri) {
  if (uri.startsWith('dart:')) return null;
  if (uri == 'package:nepnha_core/nepnha_core.dart') return null;
  if (uri.startsWith('package:nepnha_core/')) {
    return 'chỉ được import package:nepnha_core/nepnha_core.dart '
        '(cấm nepnha_core/src và nepnha_core/testing)';
  }
  final internal = _resolveInternal(from, uri);
  if (internal != null) {
    if (internal.startsWith('domain/') || internal.startsWith(_infraPrefix)) {
      return null;
    }
    if (_infraAllowedDataDirs.any(internal.startsWith)) return null;
    if (_shimFiles.contains(internal)) {
      return 'Infrastructure không được import compat shim lib/$internal';
    }
    if (internal.startsWith('data/repositories/') ||
        internal.startsWith('data/stores/') ||
        internal.startsWith('data/mappers/')) {
      return 'Infrastructure không được import Data lib/$internal '
          '(chỉ data/datasources/ và data/models/)';
    }
    if (internal.startsWith('app/')) {
      return 'Infrastructure không được import app/DI lib/$internal';
    }
    if (internal.startsWith('presentation/')) {
      return 'Infrastructure không được import Presentation lib/$internal';
    }
    if (internal.startsWith('features/')) {
      return 'Infrastructure không được import features lib/$internal';
    }
    return 'Infrastructure không được phụ thuộc lib/$internal '
        '(chỉ Domain, Infrastructure, data/datasources/, data/models/)';
  }
  if (uri.startsWith('package:') && uri.contains('riverpod')) {
    return 'Riverpod bị cấm trong Infrastructure (provider chỉ ở app/dependency_injection/)';
  }
  if (uri == 'package:flutter/foundation.dart') return null;
  if (uri.startsWith('package:flutter/') || uri.startsWith('package:flutter_')) {
    return 'Flutter bị cấm trong Infrastructure (chỉ package:flutter/foundation.dart)';
  }
  return null; // package bên thứ ba khác (uuid, path, drift, path_provider, firebase...) được phép.
}

/// Vi phạm trực tiếp trong lib/infrastructure/**: import/export URI, annotation Riverpod.
/// `part` được phép (drift ở CP2); file sinh mã (.g.dart) là artifact build nên không quét.
List<String> infrastructureViolations(Map<String, String> libFiles) {
  final out = <String>[];
  for (final entry in libFiles.entries) {
    final path = entry.key;
    if (!path.startsWith(_infraPrefix) || _isGenerated(path)) continue;
    final where = 'lib/$path';
    final text = _stripComments(entry.value);
    for (final d in _directives(text)) {
      if (d.kind == 'part') continue;
      for (final uri in d.uris) {
        final problem = _infraUriProblem(path, uri);
        if (problem != null) out.add("$where:${d.line}: $problem ('$uri')");
      }
    }
    for (final m in _riverpodAnnotation.allMatches(text)) {
      final line = '\n'.allMatches(text.substring(0, m.start)).length + 1;
      out.add('$where:$line: annotation Riverpod (${m[0]}) bị cấm trong Infrastructure');
    }
  }
  return out;
}

/// Nơi được phép import/export `infrastructure/**`: chính Infrastructure, 7 shim (data/*.dart), và DI (từ M4).
bool _mayImportInfrastructure(String path) =>
    path.startsWith(_infraPrefix) ||
    _shimFiles.contains(path) ||
    path.startsWith('app/dependency_injection/');

/// File NGOÀI (Infrastructure ∪ 7 shim ∪ app/dependency_injection/) import hoặc export `infrastructure/**`.
List<String> infrastructureImportersOutsideAllowed(Map<String, String> libFiles) {
  final out = <String>[];
  for (final entry in libFiles.entries) {
    if (_mayImportInfrastructure(entry.key) || _isGenerated(entry.key)) continue;
    for (final d in _directives(_stripComments(entry.value))) {
      if (d.kind == 'part') continue;
      for (final uri in d.uris) {
        final target = _resolveInternal(entry.key, uri);
        if (target != null && target.startsWith(_infraPrefix)) {
          out.add('lib/${entry.key}:${d.line}: ${d.kind} Infrastructure lib/$target ' "('$uri')");
        }
      }
    }
  }
  return out;
}

/// Như [_loadLib] nhưng thất bại ngay nếu thiếu file Infrastructure canonical (chống pass rỗng).
Map<String, String> _loadM3Lib() {
  final files = _loadLib();
  if (!files.containsKey(_infraMediaFile)) {
    fail('M3 chưa có lib/$_infraMediaFile (InMemoryMediaStorage chưa dời sang Infrastructure)');
  }
  return files;
}

// ─────────────────────────────────────────────────────────────────────────────
// M4 Dependency Injection (RED) · luật DI + shim export-only (CHỈ THÊM bộ quét; xem nhóm M4 cuối file)
//
// Nguồn luật: team-rules §4a, CLEAN-ARCHITECTURE-MVVM-PLAN §3.1/§4/§5.1/§8/§11.2–11.5/§16 (M4),
// `.claude/tv2/work/1.3-M4.plan.md` (AC-M4-1…8).
//
// RED hợp lệ ở baseline 3dc8caa: lib/app/dependency_injection/ chưa tồn tại; 7 shim còn import/part/provider.
// Nhóm "M4 bộ quét tự kiểm" (lib ảo) PASS ngay vì kiểm công cụ quét.
// ─────────────────────────────────────────────────────────────────────────────

const _diPrefix = 'app/dependency_injection/';
const _diFamilyData = '${_diPrefix}family_data_providers.dart';

/// CP2-E: composition root (mở family.db/thư mục, dựng overrides). KHÔNG khai báo provider, không `part`.
const _diBootstrap = '${_diPrefix}bootstrap.dart';

/// 7 file DI → các hàm provider (`@Riverpod(keepAlive: true)`) khai báo DUY NHẤT trong file đó (10 provider).
const _diProviders = <String, List<String>>{
  _diFamilyData: ['inMemoryFamilyStore', 'familyStore', 'familyRepository', 'familyReader'],
  '${_diPrefix}person_providers.dart': ['personRepository'],
  '${_diPrefix}death_date_providers.dart': ['deathDateRepository'],
  '${_diPrefix}recording_providers.dart': ['recordingRepository'],
  '${_diPrefix}family_rules_providers.dart': ['familyRulesRepository'],
  '${_diPrefix}reminder_providers.dart': ['reminderRepository'],
  '${_diPrefix}media_storage_providers.dart': ['mediaStorage'],
};

/// Kiểu trả về khai báo của từng hàm provider (interface Domain, trừ `inMemoryFamilyStore`).
const _diReturnTypes = <String, String>{
  'inMemoryFamilyStore': 'InMemoryFamilyStore',
  'familyStore': 'FamilyStore',
  'familyRepository': 'FamilyRepository',
  'familyReader': 'FamilyReader',
  'personRepository': 'PersonRepository',
  'deathDateRepository': 'DeathDateRepository',
  'recordingRepository': 'RecordingRepository',
  'familyRulesRepository': 'FamilyRulesRepository',
  'reminderRepository': 'ReminderRepository',
  'mediaStorage': 'MediaStorage',
};

/// Shim → file DI mà shim export lại provider (biến + lớp sinh).
const _shimToDi = <String, String>{
  'data/family_repository.dart': _diFamilyData,
  'data/person_repository.dart': '${_diPrefix}person_providers.dart',
  'data/death_date_repository.dart': '${_diPrefix}death_date_providers.dart',
  'data/recording_repository.dart': '${_diPrefix}recording_providers.dart',
  'data/family_rules_repository.dart': '${_diPrefix}family_rules_providers.dart',
  'data/reminder_repository.dart': '${_diPrefix}reminder_providers.dart',
  'data/media_storage.dart': '${_diPrefix}media_storage_providers.dart',
};

String _capitalized(String s) => s[0].toUpperCase() + s.substring(1);

/// Biến provider + lớp provider sinh của đúng các provider [shim] từng khai báo ở CP1
/// (`familyStore` MỚI ở M4 không nằm trong tập này — D3-04).
Set<String> _legacyProviderSymbols(String shim) => {
  for (final p in _shimProviderFunctions[shim]!) ...['${p}Provider', '${_capitalized(p)}Provider'],
};

bool _sameSet(Set<String> a, Set<String> b) => a.length == b.length && a.containsAll(b);

/// Lý do vi phạm của [uri] trong file DI [from], hoặc `null` nếu hợp lệ.
String? _diUriProblem(String from, String uri) {
  if (uri.startsWith('dart:')) {
    // CP2-E: ĐỔI PHẠM VI (không nới): ma trận plan :257/:264 ⁵ cho `bootstrap.dart` mở DB/thư mục (dart:io);
    // mọi file DI khác và mọi `dart:*` khác (kể cả dart:async/ui) vẫn bị cấm.
    if (uri == 'dart:io' && from == _diBootstrap) return null;
    return '$uri không nằm trong tập cho phép của DI (Domain, Data canonical, Infrastructure, nepnha_core, '
        'riverpod_annotation, DI khác)';
  }
  if (uri == 'package:nepnha_core/nepnha_core.dart') return null;
  if (uri == _sampleFamilyUri) {
    return from == _diFamilyData
        ? null
        : 'nepnha_core/testing/sample_family.dart chỉ được import ở lib/$_diFamilyData (giữ seed CP1)';
  }
  if (uri.startsWith('package:nepnha_core/')) {
    return 'chỉ được import package:nepnha_core/nepnha_core.dart '
        '(cấm nepnha_core/src và nepnha_core/testing ngoài sample_family ở $_diFamilyData)';
  }
  if (uri == 'package:riverpod_annotation/riverpod_annotation.dart') return null;
  final internal = _resolveInternal(from, uri);
  if (internal != null) {
    if (internal.startsWith('domain/') ||
        internal.startsWith(_infraPrefix) ||
        internal.startsWith(_diPrefix) ||
        _dataCanonicalPrefixes.any(internal.startsWith)) {
      return null;
    }
    if (_shimFiles.contains(internal)) return 'DI không được import compat shim lib/$internal';
    if (internal.startsWith('features/')) return 'DI không được import features lib/$internal';
    if (internal.startsWith('presentation/')) return 'DI không được import Presentation lib/$internal';
    if (internal.startsWith('app/') || internal == 'main.dart') {
      return 'DI không được import app shell lib/$internal';
    }
    return 'DI không được phụ thuộc lib/$internal '
        '(chỉ Domain, data/{repositories,stores,models}/, Infrastructure, DI khác)';
  }
  if (uri.startsWith('package:flutter')) return 'Flutter bị cấm trong DI';
  return 'phụ thuộc ngoài whitelist của DI (nepnha_core.dart, riverpod_annotation, Domain, Data canonical, '
      'Infrastructure, DI khác)';
}

/// Vi phạm trực tiếp trong lib/app/dependency_injection/ (file nguồn, không .g.dart): URI cấm, `export`
/// (không barrel), `part` không phải `part '<tên>.g.dart'` của chính file.
List<String> diViolations(Map<String, String> libFiles) {
  final out = <String>[];
  for (final entry in libFiles.entries) {
    final path = entry.key;
    if (!path.startsWith(_diPrefix) || _isGenerated(path)) continue;
    final where = 'lib/$path';
    final base = path.substring(path.lastIndexOf('/') + 1, path.length - '.dart'.length);
    for (final d in _directives(_stripComments(entry.value))) {
      if (d.kind == 'part') {
        if (!(d.uris.length == 1 && d.uris.single == '$base.g.dart')) {
          out.add("$where:${d.line}: part chỉ được là part '$base.g.dart' của chính file");
        }
        continue;
      }
      if (d.kind == 'export') {
        out.add('$where:${d.line}: DI không được export (không barrel)');
        continue;
      }
      for (final uri in d.uris) {
        final problem = _diUriProblem(path, uri);
        if (problem != null) out.add("$where:${d.line}: $problem ('$uri')");
      }
    }
  }
  return out;
}

/// File trong Domain, Infrastructure hoặc Data (KHÔNG phải 1 trong 7 shim) import/export DI.
List<String> diImporterViolations(Map<String, String> libFiles) {
  final out = <String>[];
  for (final entry in libFiles.entries) {
    final path = entry.key;
    final inLowerLayer = path.startsWith('domain/') ||
        path.startsWith(_infraPrefix) ||
        (path.startsWith('data/') && !_shimFiles.contains(path));
    if (!inLowerLayer || _isGenerated(path)) continue;
    for (final d in _directives(_stripComments(entry.value))) {
      if (d.kind == 'part') continue;
      for (final uri in d.uris) {
        final target = _resolveInternal(path, uri);
        if (target != null && target.startsWith(_diPrefix)) {
          out.add("lib/$path:${d.line}: ${d.kind} DI lib/$target ('$uri') — lớp dưới không được phụ thuộc DI");
        }
      }
    }
  }
  return out;
}

/// Các file (không sinh mã) trong lib/data/ có import/export DI, đã sắp xếp.
List<String> dataFilesImportingDi(Map<String, String> libFiles) {
  final out = <String>{};
  for (final entry in libFiles.entries) {
    if (!entry.key.startsWith('data/') || _isGenerated(entry.key)) continue;
    for (final d in _directives(_stripComments(entry.value))) {
      if (d.kind == 'part') continue;
      for (final uri in d.uris) {
        final target = _resolveInternal(entry.key, uri);
        if (target != null && target.startsWith(_diPrefix)) out.add(entry.key);
      }
    }
  }
  return out.toList()..sort();
}

/// features/ và presentation/ import/export Data canonical (mọi `data/…` không phải 7 shim) hoặc Infrastructure.
/// Import shim thuộc luật shim M1/M2 (`shimConsumerViolations`) nên không đếm hai lần ở đây.
List<String> consumerLayerViolations(Map<String, String> libFiles) {
  final out = <String>[];
  for (final entry in libFiles.entries) {
    final path = entry.key;
    if (!(path.startsWith('features/') || path.startsWith('presentation/')) || _isGenerated(path)) continue;
    for (final d in _directives(_stripComments(entry.value))) {
      if (d.kind == 'part') continue;
      for (final uri in d.uris) {
        final target = _resolveInternal(path, uri);
        if (target == null) continue;
        final isData = target.startsWith('data/') && !_shimFiles.contains(target);
        if (isData || target.startsWith(_infraPrefix)) {
          out.add("lib/$path:${d.line}: ${d.kind} lib/$target ('$uri') — chỉ được lấy provider qua DI, "
              'không Data/Infrastructure');
        }
      }
    }
  }
  return out;
}

/// Vi phạm "shim chỉ export" của [shim] (nội dung [source]); mỗi dòng nêu tên shim.
List<String> shimExportOnlyProblems(String shim, String source) {
  final out = <String>[];
  final where = 'lib/$shim';
  final text = _stripComments(source);
  for (final d in _directives(text)) {
    if (d.kind == 'import') out.add('$where:${d.line}: import bị cấm (shim chỉ export)');
    if (d.kind == 'part') out.add('$where:${d.line}: part/part of bị cấm (shim không có file sinh mã)');
  }
  for (final m in _riverpodAnnotation.allMatches(text)) {
    final line = '\n'.allMatches(text.substring(0, m.start)).length + 1;
    out.add('$where:$line: annotation Riverpod (${m[0]}) bị cấm trong shim');
  }
  final residual = text
      .replaceAll(RegExp(r'^[ \t]*(?:import|export|part)\s+[^;]*;', multiLine: true), '')
      .trim();
  if (residual.isNotEmpty) {
    out.add('$where: có mã ngoài `export ... show` (khai báo tại chỗ): ${residual.split('\n').first}');
  }

  final diTarget = _shimToDi[shim]!;
  final shown = <String>{};
  final diShown = <String>{};
  var diExports = 0;
  for (final e in exportsOf(text)) {
    if (e.combinator != 'show') {
      out.add('$where: export ${e.uri} phải có `show` (${e.combinator ?? 'không bộ lọc'})');
    }
    shown.addAll(e.names);
    final target = _resolveInternal(shim, e.uri);
    if (target != null && target.startsWith(_diPrefix)) {
      diExports++;
      diShown.addAll(e.names);
      if (target != diTarget) out.add('$where: export DI từ lib/$target, mong lib/$diTarget');
    }
  }
  if (diExports == 0) out.add('$where: thiếu export provider từ lib/$diTarget');
  final expectedDi = _legacyProviderSymbols(shim);
  if (!_sameSet(diShown, expectedDi)) {
    out.add('$where: show từ DI ${(diShown.toList()..sort())} ≠ mong đợi ${(expectedDi.toList()..sort())}');
  }
  final expectedAll = {..._shimExportedSymbols[shim]!, ...expectedDi};
  if (!_sameSet(shown, expectedAll)) {
    out.add('$where: hợp show thừa ${(shown.difference(expectedAll).toList()..sort())} '
        'thiếu ${(expectedAll.difference(shown).toList()..sort())}');
  }
  return out;
}

/// `.g.dart` mồ côi: không có file nguồn cùng tên, hoặc nguồn không khai báo `part` trỏ tới nó.
List<String> orphanGeneratedViolations(Map<String, String> libFiles) {
  final out = <String>[];
  for (final path in libFiles.keys.where((p) => p.endsWith('.g.dart'))) {
    final source = '${path.substring(0, path.length - '.g.dart'.length)}.dart';
    final generatedName = path.substring(path.lastIndexOf('/') + 1);
    final sourceText = libFiles[source];
    if (sourceText == null) {
      out.add('lib/$path: không có file nguồn lib/$source (mồ côi)');
    } else if (!_directives(_stripComments(sourceText))
        .any((d) => d.kind == 'part' && d.uris.contains(generatedName))) {
      out.add("lib/$path: lib/$source không khai báo part '$generatedName' (mồ côi)");
    }
  }
  return out;
}

/// Các file SINH MÃ (.g.dart) khai báo biến top-level [variable] (`final xProvider = …`), đã sắp xếp.
List<String> generatedProviderDeclarations(Map<String, String> libFiles, String variable) {
  final pattern = RegExp('^final\\s+${RegExp.escape(variable)}\\s*=', multiLine: true);
  return [
    for (final e in libFiles.entries)
      if (e.key.endsWith('.g.dart') && pattern.hasMatch(e.value)) e.key,
  ]..sort();
}

/// Mô phỏng TV1 đổi import: trong features/ và presentation/, `package:nepnha/data/<shim>.dart` →
/// `package:nepnha/app/dependency_injection/<file DI>.dart`. Chỉ tạo bản sao trong bộ nhớ (không ghi đĩa).
Map<String, String> withConsumersOnDi(Map<String, String> libFiles) {
  final rewrite = <String, String>{
    for (final e in _shimToDi.entries) 'package:nepnha/${e.key}': 'package:nepnha/${e.value}',
  };
  return {
    for (final e in libFiles.entries)
      e.key: (e.key.startsWith('features/') || e.key.startsWith('presentation/'))
          ? rewrite.entries.fold<String>(e.value, (text, r) => text.replaceAll(r.key, r.value))
          : e.value,
  };
}

/// Như [_loadLib] nhưng thất bại ngay nếu thiếu file DI (chống pass rỗng của luật thuần).
Map<String, String> _loadM4Lib() {
  final files = _loadLib();
  final missing = [
    for (final f in _diProviders.keys)
      if (!files.containsKey(f)) 'lib/$f',
  ];
  if (missing.isNotEmpty) {
    fail('M4 chưa có ${missing.length}/${_diProviders.length} file DI: ${missing.join(', ')}');
  }
  return files;
}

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

  // ═══════════════════════════════════════════════════════════════════════════
  // M2 Data Extraction
  // ═══════════════════════════════════════════════════════════════════════════

  // Bộ quét tự kiểm M2 (lib ảo): PASS ngay ở baseline vì kiểm công cụ quét, không kiểm production.
  group('M2 bộ quét tự kiểm (lib ảo)', () {
    const repo = 'data/repositories/store_x_repository.dart';

    List<String> scan(String source, {String file = repo}) =>
        dataViolations({file: source});

    test('M2 Data sạch (dart:async/collection, nepnha_core, Domain, Data canonical) → 0 vi phạm', () {
      final problems = dataViolations({
        _inMemoryStoreFile: '''
import 'dart:async';
import 'dart:collection';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';
import 'package:nepnha/domain/entities/stored_reminder.dart';
import 'package:nepnha/data/models/family_state.dart';
import '../repositories/list_ops.dart';
export 'family_store.dart' show FamilyStore;
''',
        'data/models/family_state.dart': '',
        'data/repositories/list_ops.dart': '',
        'data/stores/family_store.dart': '',
      });

      expect(problems, isEmpty);
    });

    test('M2 bắt Flutter/Riverpod/drift/sqlite/Firebase/path_provider kèm tên file và số dòng', () {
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
      ]) {
        final problems = scan("import '$uri';\n");

        expect(problems, hasLength(1), reason: uri);
        expect(problems.single, contains('lib/$repo:1'), reason: uri);
        expect(problems.single, contains(uri), reason: uri);
      }
    });

    test('M2 bắt dart:io, dart:ui, dart:isolate, dart:math (chỉ cho async/collection)', () {
      for (final lib in const ['io', 'ui', 'isolate', 'math', 'ffi']) {
        final problems = scan("import 'dart:$lib';\n");

        expect(problems, hasLength(1), reason: lib);
        expect(problems.single, contains('dart:$lib'), reason: lib);
      }
      expect(scan("import 'dart:async';\nimport 'dart:collection';\n"), isEmpty);
    });

    test('M2 bắt Infrastructure, DI/app, Presentation, features (canonical và tương đối)', () {
      for (final uri in const [
        'package:nepnha/infrastructure/storage/in_memory_media_storage.dart',
        'package:nepnha/app/dependency_injection/family_data_providers.dart',
        'package:nepnha/app/router.dart',
        'package:nepnha/presentation/person/routes.dart',
        'package:nepnha/features/person/routes.dart',
        '../../infrastructure/x.dart',
        '../../app/router.dart',
      ]) {
        final problems = scan("import '$uri';\n");

        expect(problems, hasLength(1), reason: uri);
        expect(problems.single, contains('lib/$repo:1'), reason: uri);
      }
    });

    test('M2 bắt import 7 shim cũ (canonical và tương đối) từ Data canonical', () {
      expect(scan("import 'package:nepnha/data/family_repository.dart';"), hasLength(1));
      expect(scan("import '../family_repository.dart';"), hasLength(1));
      expect(scan("export '../media_storage.dart';"), hasLength(1));
    });

    test('M2 nepnha_core/testing chỉ được ở in_memory_family_store.dart; nepnha_core/src bị cấm ở mọi nơi', () {
      const uri = "import 'package:nepnha_core/testing/sample_family.dart';";

      expect(scan(uri), hasLength(1));
      expect(scan(uri, file: _inMemoryStoreFile), isEmpty);
      expect(
        scan("import 'package:nepnha_core/src/models/family.dart';", file: _inMemoryStoreFile),
        hasLength(1),
      );
    });

    test('M2 bắt part, part of, file .g.dart và annotation Riverpod; bỏ qua comment', () {
      expect(scan("part 'x.g.dart';"), hasLength(1));
      expect(scan("part of 'x.dart';"), hasLength(1));
      expect(dataViolations({'data/stores/x.g.dart': ''}), [contains('lib/data/stores/x.g.dart')]);
      expect(scan('@Riverpod(keepAlive: true)\nint x(Ref ref) => 1;'), hasLength(1));
      expect(scan("// import 'package:flutter/material.dart';\n/* @riverpod */\n"), isEmpty);
    });

    test('M2 chỉ xét data/{repositories,stores,models}/: shim và domain không bị quét luật Data', () {
      final problems = dataViolations({
        'data/family_repository.dart': "import 'package:flutter_riverpod/flutter_riverpod.dart';",
        'domain/x.dart': "import 'package:flutter/material.dart';",
      });

      expect(problems, isEmpty);
    });

    test('CP2-C datasources/mappers: chỉ Domain, data/models, nepnha_core, dart:*; stores import được cả hai', () {
      const ds = 'data/datasources/local/x_data_source.dart';
      const mp = 'data/mappers/x_mapper.dart';
      const clean = '''
import 'dart:typed_data';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha/domain/entities/stored_reminder.dart';
import 'package:nepnha/data/models/family_state.dart';
''';

      expect(dataViolations({ds: clean, mp: clean}), isEmpty);
      expect(
        dataViolations({
          'data/stores/x_store.dart': '''
import 'package:nepnha/data/datasources/local/x_data_source.dart';
import 'package:nepnha/data/mappers/x_mapper.dart';
''',
          'data/repositories/x_repo.dart': "import '../mappers/x_mapper.dart';",
        }),
        isEmpty,
      );
    });

    test('CP2-FIX datasources/mappers: chỉ dart:{async,collection,typed_data,convert}; '
        'cấm dart:io/ui/isolate/ffi/math/html; typed_data/convert vẫn cấm ở stores/repositories', () {
      for (final file in const ['data/datasources/local/x.dart', 'data/mappers/x.dart']) {
        for (final lib in const ['async', 'collection', 'typed_data', 'convert']) {
          expect(dataViolations({file: "import 'dart:$lib';\n"}), isEmpty, reason: '$file dart:$lib');
        }
        for (final lib in const ['io', 'ui', 'isolate', 'ffi', 'math', 'html', 'developer']) {
          final problems = dataViolations({file: "import 'dart:$lib';\n"});

          expect(problems, hasLength(1), reason: '$file dart:$lib');
          expect(problems.single, contains('lib/$file:1'), reason: lib);
          expect(problems.single, contains('dart:$lib'), reason: lib);
        }
      }
      for (final file in const ['data/stores/x.dart', 'data/repositories/x.dart', 'data/models/x.dart']) {
        for (final lib in const ['typed_data', 'convert', 'io']) {
          expect(dataViolations({file: "import 'dart:$lib';\n"}), hasLength(1), reason: '$file dart:$lib');
        }
      }
    });

    test('CP2-C bắt datasources/mappers import repositories/stores, Infrastructure, drift, shim, nepnha_core/src', () {
      for (final file in const ['data/datasources/local/x.dart', 'data/mappers/x.dart']) {
        for (final uri in const [
          'package:nepnha/data/stores/family_store.dart',
          'package:nepnha/data/repositories/list_ops.dart',
          'package:nepnha/infrastructure/database/family_dao.dart',
          'package:nepnha/app/router.dart',
          'package:nepnha/data/family_repository.dart',
          'package:drift/drift.dart',
          'package:flutter/material.dart',
          'package:nepnha_core/src/models/family.dart',
        ]) {
          final problems = dataViolations({file: "import '$uri';\n"});

          expect(problems, hasLength(1), reason: '$file -> $uri');
          expect(problems.single, contains('lib/$file:1'), reason: uri);
        }
      }
      expect(
        dataViolations({'data/mappers/x.dart': "import '../datasources/local/y.dart';"}),
        hasLength(1),
        reason: 'mappers không import datasources (chỉ Domain và data/models)',
      );
    });

    test('CP2-C models (lá của Data) không import datasources/mappers; part và file sinh mã bị cấm ở datasources/mappers', () {
      expect(
        dataViolations({
          'data/models/m.dart': "import '../mappers/x_mapper.dart';\nimport '../datasources/local/y.dart';",
        }),
        hasLength(2),
      );
      expect(dataViolations({'data/mappers/x.dart': "part 'x.g.dart';"}), hasLength(1));
      expect(
        dataViolations({'data/datasources/local/x.g.dart': ''}),
        [contains('lib/data/datasources/local/x.g.dart')],
      );
    });

    test('M2 dataCouplingViolations bắt repository/model/cổng import cài đặt in-memory', () {
      final problems = dataCouplingViolations({
        'data/repositories/store_a_repository.dart':
            "import 'package:nepnha/data/stores/in_memory_family_store.dart';",
        'data/stores/family_store.dart': "import 'in_memory_family_store.dart';",
        'data/models/family_state.dart': "import '../stores/in_memory_family_store.dart';",
        'data/stores/media_cleanup.dart': "import 'in_memory_family_store.dart';",
        'data/stores/in_memory_family_store.dart': "import 'family_store.dart';",
      });

      expect(problems, hasLength(3));
      expect(problems[0], contains('lib/data/repositories/store_a_repository.dart:1'));
      expect(problems.join('\n'), contains('lib/data/stores/family_store.dart:1'));
      expect(problems.join('\n'), contains('lib/data/models/family_state.dart:1'));
    });

    test('M2 shimImportersOutsideShims bắt file KHÔNG phải shim (kể cả trong data/) import shim', () {
      final problems = shimImportersOutsideShims({
        'data/stores/x.dart': "import '../family_repository.dart';",
        'data/repositories/y.dart': "export 'package:nepnha/data/media_storage.dart';",
        'app/z.dart': "import 'package:nepnha/data/person_repository.dart';",
        'data/person_repository.dart': "import 'family_repository.dart';",
        'data/family_repository.dart': '',
        'domain/ok.dart': "import 'package:nepnha_core/nepnha_core.dart';",
      });

      expect(problems, hasLength(3));
      expect(problems.join('\n'), contains('lib/data/stores/x.dart:1'));
      expect(problems.join('\n'), contains('lib/data/repositories/y.dart:1'));
      expect(problems.join('\n'), contains('lib/app/z.dart:1'));
    });

    test('M2 exportsOf nhận show/hide/không bộ lọc, nhiều dòng, bỏ comment', () {
      final text = _stripComments('''
export 'package:nepnha/a.dart'
    show A, B;
// export 'package:nepnha/c.dart' show C;
export 'package:nepnha/b.dart';
export 'x.dart' hide D;
''');

      final exports = exportsOf(text);

      expect(exports, hasLength(3));
      expect(exports[0].uri, 'package:nepnha/a.dart');
      expect(exports[0].combinator, 'show');
      expect(exports[0].names, ['A', 'B']);
      expect(exports[1].combinator, isNull);
      expect(exports[2].combinator, 'hide');
    });
  });

  group('M2 lib/ thật · phạm vi quét', () {
    test('M2 lib/data có đủ 12 file canonical của M2 (chống pass rỗng khi chưa tách)', () {
      final files = _loadLib();

      final missing = [
        for (final f in _m2DataFiles)
          if (!files.containsKey(f)) 'lib/$f',
      ];

      expect(missing, isEmpty, reason: 'M2 chưa tách đủ Data canonical: thiếu các file trên');
    });
  });

  group('M2 Data canonical thuần', () {
    test('M2 data/{repositories,stores,models,datasources,mappers} chỉ import Domain, nepnha_core, '
        'dart:async/collection (datasources/mappers: thêm typed_data, convert) và Data canonical; '
        'nepnha_core/testing chỉ ở in_memory_family_store.dart', () {
      expect(dataViolations(_loadM2Lib()), isEmpty);
    });

    test('M2 không có file sinh mã, part hay annotation Riverpod trong Data canonical', () {
      final problems = dataViolations(_loadM2Lib())
          .where(
            (p) =>
                p.contains('file sinh mã') ||
                p.contains('part/part of') ||
                p.contains('annotation Riverpod'),
          )
          .toList();

      expect(problems, isEmpty);
    });

    test('M2 cổng FamilyStore, model và 6 Store*Repository không import cài đặt in-memory', () {
      expect(dataCouplingViolations(_loadM2Lib()), isEmpty);
    });

    test('M2 Data canonical không import Infrastructure, DI/app, Presentation hay features '
        '(không chạm hướng phụ thuộc ngược)', () {
      final problems = dataViolations(_loadM2Lib())
          .where(
            (p) =>
                p.contains('lib/infrastructure/') ||
                p.contains('lib/app/') ||
                p.contains('lib/presentation/') ||
                p.contains('lib/features/') ||
                p.contains('lib/main.dart'),
          )
          .toList();

      expect(problems, isEmpty);
    });
  });

  group('M2 không chu trình, không import shim ngoài shim', () {
    test('M2 đồ thị import/export gồm đủ 12 file canonical và không có chu trình toàn lib', () {
      final files = _loadLib();
      final graph = importGraph(files);

      final absent = [
        for (final f in _m2DataFiles)
          if (!graph.containsKey(f)) 'lib/$f',
      ];
      final cycles = importCycles(files);

      expect(absent, isEmpty, reason: 'đồ thị phải chứa file canonical (không pass rỗng)');
      expect(
        cycles.map((c) => c.map((f) => 'lib/$f').join(' <-> ')).toList(),
        isEmpty,
        reason: 'chu trình import/export còn tồn tại',
      );
    });

    test('M2 không file lib/ nào ngoài 7 shim (kể cả data/repositories, data/stores, data/models) '
        'import hoặc export shim', () {
      expect(shimImportersOutsideShims(_loadLib()), isEmpty);
    });

    test('M2 mọi import/export/part nội bộ vẫn phân giải về file tồn tại (sau khi thêm Data canonical)', () {
      expect(unresolvedInternalImports(_loadLib()), isEmpty);
    });
  });

  group('M2 mỗi symbol đã dời chỉ KHAI BÁO một lần (D3-01)', () {
    _m2Symbols.forEach((symbol, home) {
      test('M2 $symbol khai báo đúng một lần, tại $home', () {
        expect(
          declaredIn(_loadLib(), symbol),
          [home],
          reason: '$symbol phải chỉ được khai báo ở $home (không còn bản gốc ở 7 shim, không lớp public ở hai nơi)',
        );
      });
    });

    _typedefAliases.forEach((alias, target) {
      test('M2 $alias là `typedef $alias = $target` (alias, không phải lớp thứ hai)', () {
        final home = _m2Symbols[alias]!;
        final text = _stripComments(_loadLib()[home] ?? '');

        expect(
          RegExp('typedef\\s+$alias\\s*=\\s*$target\\s*;').hasMatch(text),
          isTrue,
          reason: '$home phải có `typedef $alias = $target;`',
        );
        expect(
          RegExp('class\\s+$alias\\b').hasMatch(text),
          isFalse,
          reason: '$alias không được là lớp',
        );
      });
    });

    test('M2 mediaPathsOf/isValidMediaPath/mediaPrefix (và bản private) không được khai báo lại trong data/', () {
      final files = _loadLib();

      final leftovers = [
        for (final name in const [
          'mediaPathsOf',
          'isValidMediaPath',
          'mediaPrefix',
          '_mediaPathsOf',
          '_mediaPrefix',
        ])
          for (final file in declaredIn(files, name))
            if (file.startsWith('data/')) '$name còn ở lib/$file',
      ];

      expect(leftovers, isEmpty, reason: 'luật media chỉ có một nguồn: domain/services/media_path_rules.dart');
    });

    test('M2 F-01: media_cleanup.dart dùng mediaPathsOf của Domain, không tự dựng tập inUse '
        '(photoPath/filePath/set-literal)', () {
      final files = _loadLib();
      final text = _stripComments(files['data/stores/media_cleanup.dart'] ?? '');

      expect(text, isNotEmpty, reason: 'thiếu lib/data/stores/media_cleanup.dart');
      expect(text, contains('mediaPathsOf('));
      expect(
        text,
        contains('domain/services/media_path_rules.dart'),
        reason: 'phải import luật media của Domain',
      );
      expect(text, isNot(contains('_mediaPathsOf')));
      expect(text, isNot(contains('photoPath')), reason: 'không tự duyệt Person.photoPath');
      expect(text, isNot(contains('filePath')), reason: 'không tự duyệt Recording.filePath');
      expect(RegExp(r'inUse\s*=\s*<String>\s*\{').hasMatch(text), isFalse, reason: 'không còn set-literal inUse');
    });
  });

  // M4 CHUYỂN TRẠNG THÁI (thay, không xóa ý nghĩa; liệt kê trong ARCH-M4-qa-report.md):
  //  (a) trạng thái-M2 "shim giữ provider @Riverpod + part .g.dart + import riverpod/shim khác" →
  //      trạng thái-M4 "shim export-only; provider khai báo DUY NHẤT ở app/dependency_injection/";
  //  (b) trạng thái-M2 "hợp export `show` == tập CP1" → trạng thái-M4 "== tập CP1 ∪ biến provider + lớp provider
  //      sinh của đúng các provider shim đó từng khai báo" (tên group đổi theo).
  group('M2→M4 compat shim: export-only, `show` đúng tập CP1 + provider sinh (D3-04)', () {
    _shimProviderFunctions.forEach((shim, providers) {
      test('M4 $shim không còn provider/part/import riverpod/import shim khác; ${providers.length} provider '
          'khai báo ở ${_shimToDi[shim]} (thay trạng thái-M2 "giữ provider + part")', () {
        final files = _loadLib();
        final text = _stripComments(files[shim] ?? '');

        expect(text, isNotEmpty, reason: 'thiếu lib/$shim');
        expect(
          _directives(text).where((d) => d.kind != 'export').map((d) => '${d.kind} ${d.uris}').toList(),
          isEmpty,
          reason: 'shim chỉ được `export` (không import, không part)',
        );
        expect(_riverpodAnnotation.hasMatch(text), isFalse, reason: 'shim không còn annotation Riverpod');
        for (final provider in providers) {
          expect(
            declaredIn(files, provider),
            [_shimToDi[shim]],
            reason: 'provider $provider phải chỉ khai báo ở ${_shimToDi[shim]} (không ở $shim)',
          );
        }
      });
    });

    _shimExportedSymbols.forEach((shim, expected) {
      final legacyProviders = _legacyProviderSymbols(shim);
      test('M4 $shim: mọi `export` nội bộ đều có `show`; hợp của chúng đúng bằng tập CP1 '
          '${expected.toList()..sort()} ∪ provider sinh ${legacyProviders.toList()..sort()}', () {
        final files = _loadLib();
        final text = _stripComments(files[shim] ?? '');
        final exports = exportsOf(text);

        expect(text, isNotEmpty, reason: 'thiếu lib/$shim');
        final unfiltered = [
          for (final e in exports)
            if (e.combinator != 'show') '${e.uri} (${e.combinator ?? 'không có show'})',
        ];
        expect(unfiltered, isEmpty, reason: 'export trong shim phải có `show` (không hide, không export toàn bộ)');
        final shown = {for (final e in exports) ...e.names};
        expect(
          shown,
          {...expected, ...legacyProviders},
          reason: 'tập symbol export phải đúng bằng CP1 + provider sinh của shim này, không thừa không thiếu',
        );
      });
    });

    test('M2 D3-04: không shim nào export FamilyStore, FamilyState, FamilyChange hay Store*Repository', () {
      final files = _loadLib();
      const forbidden = {
        'FamilyStore',
        'FamilyState',
        'FamilyChange',
        'StoreFamilyRepository',
        'StorePersonRepository',
        'StoreDeathDateRepository',
        'StoreRecordingRepository',
        'StoreFamilyRulesRepository',
        'StoreReminderRepository',
      };

      final leaked = [
        for (final shim in _shimFiles)
          for (final e in exportsOf(_stripComments(files[shim] ?? '')))
            for (final n in e.names)
              if (forbidden.contains(n)) '$shim export $n',
      ];

      expect(leaked, isEmpty, reason: 'đây chỉ là public bổ sung ở đường canonical');
    });

    test('M3 31 symbol CP1 = 22 export `show` + 9 provider; InMemoryMediaStorage khai báo ở infrastructure/storage '
        '(đối soát số lượng; thay trạng thái-M2 "21 + 9 + 1, khai báo ở data/media_storage.dart")', () {
      final exported = _shimExportedSymbols.values.fold<int>(0, (n, s) => n + s.length);
      final providers = _shimProviderFunctions.values.fold<int>(0, (n, l) => n + l.length);

      expect(exported, 22);
      expect(providers, 9);
      expect(
        exported + providers,
        31,
        reason: 'M3: InMemoryMediaStorage nay nằm trong tập export `show` của shim (không còn "+1 khai báo tại chỗ")',
      );
      expect(
        declaredIn(_loadLib(), 'InMemoryMediaStorage'),
        [_infraMediaFile],
        reason: 'khai báo DUY NHẤT ở infrastructure/storage/in_memory_media_storage.dart',
      );
    });
  });

  // ═══════════════════════════════════════════════════════════════════════════
  // M3 Infrastructure boundaries
  // ═══════════════════════════════════════════════════════════════════════════

  // Bộ quét tự kiểm M3 (lib ảo): PASS ngay ở baseline vì kiểm công cụ quét, không kiểm production.
  group('M3 bộ quét tự kiểm (lib ảo)', () {
    const file = 'infrastructure/storage/x_storage.dart';

    List<String> scan(String source, {String path = file}) =>
        infrastructureViolations({path: source});

    test('M3 Infrastructure sạch (dart:*, bên thứ ba, foundation, nepnha_core, Domain, Infra, datasources/models) '
        '→ 0 vi phạm', () {
      final problems = infrastructureViolations({
        file: '''
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import 'package:path/path.dart' as p;
import 'package:drift/drift.dart';
import 'package:path_provider/path_provider.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha/domain/repositories/media_storage.dart';
import '../../domain/services/media_path_rules.dart';
import 'package:nepnha/infrastructure/database/db.dart';
import '../database/db.dart';
import 'package:nepnha/data/datasources/family_local_data_source.dart';
import '../../data/models/family_state.dart';
export 'package:nepnha/domain/repositories/media_storage.dart' show MediaStorage;
part 'x_storage.g.dart';
''',
      });

      expect(problems, isEmpty);
    });

    test('M3 bắt Flutter (trừ foundation.dart) kèm tên file và số dòng', () {
      for (final uri in const [
        'package:flutter/material.dart',
        'package:flutter/widgets.dart',
        'package:flutter/services.dart',
        'package:flutter_test/flutter_test.dart',
        'package:flutter_localizations/flutter_localizations.dart',
      ]) {
        final problems = scan("import 'dart:async';\nimport '$uri';\n");

        expect(problems, hasLength(1), reason: uri);
        expect(problems.single, contains('lib/$file:2'), reason: uri);
        expect(problems.single, contains('Flutter'), reason: uri);
        expect(problems.single, contains(uri), reason: uri);
      }
    });

    test('M3 bắt riverpod, riverpod_annotation, flutter_riverpod, hooks_riverpod kèm tên file', () {
      for (final uri in const [
        'package:riverpod/riverpod.dart',
        'package:riverpod_annotation/riverpod_annotation.dart',
        'package:flutter_riverpod/flutter_riverpod.dart',
        'package:hooks_riverpod/hooks_riverpod.dart',
      ]) {
        final problems = scan("import '$uri';\n");

        expect(problems, hasLength(1), reason: uri);
        expect(problems.single, contains('lib/$file:1'), reason: uri);
        expect(problems.single, contains('Riverpod'), reason: uri);
      }
    });

    test('M3 bắt nepnha_core/src và nepnha_core/testing, cho phép nepnha_core.dart', () {
      expect(scan("import 'package:nepnha_core/nepnha_core.dart';\n"), isEmpty);
      for (final uri in const [
        'package:nepnha_core/src/models/person.dart',
        'package:nepnha_core/testing/sample_family.dart',
        'package:nepnha_core/testing/fakes.dart',
      ]) {
        final problems = scan("import '$uri';\n");

        expect(problems, hasLength(1), reason: uri);
        expect(problems.single, contains('lib/$file:1'), reason: uri);
        expect(problems.single, contains('nepnha_core'), reason: uri);
      }
    });

    test('M3 bắt app/DI, presentation, features, 7 shim, data/{repositories,stores,mappers} (canonical)', () {
      const forbidden = <String>[
        'package:nepnha/app/dependency_injection/providers.dart',
        'package:nepnha/app/router.dart',
        'package:nepnha/main.dart',
        'package:nepnha/presentation/person/screens/person_screen.dart',
        'package:nepnha/features/kinship/ui/kinship_screen.dart',
        'package:nepnha/data/media_storage.dart',
        'package:nepnha/data/family_repository.dart',
        'package:nepnha/data/person_repository.dart',
        'package:nepnha/data/death_date_repository.dart',
        'package:nepnha/data/recording_repository.dart',
        'package:nepnha/data/family_rules_repository.dart',
        'package:nepnha/data/reminder_repository.dart',
        'package:nepnha/data/repositories/list_ops.dart',
        'package:nepnha/data/repositories/store_family_repository.dart',
        'package:nepnha/data/stores/family_store.dart',
        'package:nepnha/data/stores/in_memory_family_store.dart',
        'package:nepnha/data/mappers/person_mapper.dart',
        'package:nepnha/services/auth_service.dart',
      ];
      for (final uri in forbidden) {
        final problems = scan("import '$uri';\n");

        expect(problems, hasLength(1), reason: uri);
        expect(problems.single, contains('lib/$file:1'), reason: uri);
        expect(problems.single, contains(uri), reason: uri);
      }
    });

    test('M3 nhận cả URI tương đối (cấm và cho phép) từ infrastructure/storage/', () {
      const forbidden = <String>[
        '../../data/media_storage.dart',
        '../../data/repositories/list_ops.dart',
        '../../data/stores/media_cleanup.dart',
        '../../data/mappers/x.dart',
        '../../app/dependency_injection/providers.dart',
        '../../presentation/person/screens/x.dart',
        '../../features/kinship/routes.dart',
      ];
      for (final uri in forbidden) {
        final problems = scan("import '$uri';\n");

        expect(problems, hasLength(1), reason: uri);
        expect(problems.single, contains('lib/$file:1'), reason: uri);
      }
      for (final uri in const [
        '../../domain/repositories/media_storage.dart',
        '../database/db.dart',
        'sibling.dart',
        '../../data/datasources/family_local_data_source.dart',
        '../../data/models/family_state.dart',
      ]) {
        expect(scan("import '$uri';\n"), isEmpty, reason: uri);
      }
    });

    test('M3 bắt export cũng như import, và URI trong nhánh `if (dart.library...)`', () {
      final exportProblem = scan("export 'package:nepnha/data/stores/family_store.dart';\n");
      final conditional = scan(
        "import 'stub.dart'\n"
        "    if (dart.library.ui) 'package:flutter/material.dart';\n",
      );

      expect(exportProblem, hasLength(1));
      expect(exportProblem.single, contains('lib/$file:1'));
      expect(conditional, hasLength(1));
      expect(conditional.single, contains('package:flutter/material.dart'));
    });

    test('M3 bắt annotation Riverpod; bỏ qua import/annotation trong comment; part được phép', () {
      final annotated = scan('''
@Riverpod(keepAlive: true)
Object leak(Object ref) => ref;
''');
      final commented = scan('''
// import 'package:flutter/material.dart';
/* import 'package:nepnha/data/media_storage.dart'; @Riverpod() */
part 'x_storage.g.dart';
''');

      expect(annotated, hasLength(1));
      expect(annotated.single, contains('lib/$file:1'));
      expect(annotated.single, contains('Riverpod'));
      expect(commented, isEmpty);
    });

    test('M3 chỉ xét infrastructure/: file ở nơi khác và file sinh mã không bị quét luật Infrastructure', () {
      final problems = infrastructureViolations({
        'domain/x.dart': "import 'package:flutter/material.dart';\n",
        'data/stores/x.dart': "import 'package:riverpod/riverpod.dart';\n",
        'app/dependency_injection/di.dart': "import 'package:riverpod/riverpod.dart';\n",
        'infrastructure/storage/x.g.dart': "import 'package:riverpod/riverpod.dart';\n",
      });

      expect(problems, isEmpty);
    });

    test('M3 infrastructureImportersOutsideAllowed bắt Domain/Data canonical/features/presentation/app shell import '
        'infrastructure; cho phép Infrastructure, 7 shim và app/dependency_injection/', () {
      final violations = infrastructureImportersOutsideAllowed({
        _infraMediaFile: '',
        'domain/repositories/media_storage.dart':
            "import 'package:nepnha/infrastructure/storage/in_memory_media_storage.dart';\n",
        'data/stores/in_memory_family_store.dart':
            "import '../../infrastructure/storage/in_memory_media_storage.dart';\n",
        'data/repositories/store_x.dart':
            "export 'package:nepnha/infrastructure/storage/in_memory_media_storage.dart';\n",
        'features/kinship/ui/a.dart':
            "import 'package:nepnha/infrastructure/storage/in_memory_media_storage.dart';\n",
        'presentation/person/screens/p.dart':
            "import 'package:nepnha/infrastructure/storage/in_memory_media_storage.dart';\n",
        'app/router.dart': "import 'package:nepnha/infrastructure/storage/in_memory_media_storage.dart';\n",
        // Được phép:
        'data/media_storage.dart': "import 'package:nepnha/infrastructure/storage/in_memory_media_storage.dart';\n",
        'data/family_repository.dart':
            "export 'package:nepnha/infrastructure/storage/in_memory_media_storage.dart' show InMemoryMediaStorage;\n",
        'app/dependency_injection/media_providers.dart':
            "import 'package:nepnha/infrastructure/storage/in_memory_media_storage.dart';\n",
        'infrastructure/database/db.dart': "import '../storage/in_memory_media_storage.dart';\n",
      });

      expect(violations, hasLength(6));
      expect(violations.any((v) => v.contains('lib/domain/repositories/media_storage.dart:1')), isTrue);
      expect(violations.any((v) => v.contains('lib/data/stores/in_memory_family_store.dart:1')), isTrue);
      expect(violations.any((v) => v.contains('lib/data/repositories/store_x.dart:1')), isTrue);
      expect(violations.any((v) => v.contains('lib/features/kinship/ui/a.dart:1')), isTrue);
      expect(violations.any((v) => v.contains('lib/presentation/person/screens/p.dart:1')), isTrue);
      expect(violations.any((v) => v.contains('lib/app/router.dart:1')), isTrue);
      expect(violations.any((v) => v.contains('data/media_storage.dart')), isFalse);
      expect(violations.any((v) => v.contains('dependency_injection')), isFalse);
      expect(violations.any((v) => v.contains('lib/infrastructure/database')), isFalse);
    });
  });

  group('M3 lib/ thật · Infrastructure canonical', () {
    test('M3 lib/infrastructure/storage/in_memory_media_storage.dart tồn tại và nằm trong đồ thị import/export '
        '(chống pass rỗng khi chưa dời)', () {
      final files = _loadLib();
      final graph = importGraph(files);

      expect(files.containsKey(_infraMediaFile), isTrue, reason: 'thiếu lib/$_infraMediaFile');
      expect(graph.containsKey(_infraMediaFile), isTrue, reason: 'đồ thị phải chứa file Infrastructure');
    });

    test('M3 infrastructure/** chỉ import dart:*, bên thứ ba (không Flutter ngoài foundation, không Riverpod), '
        'nepnha_core.dart, Domain, Infrastructure, data/{datasources,models}/', () {
      expect(infrastructureViolations(_loadM3Lib()), isEmpty);
    });

    test('M3 InMemoryMediaStorage khai báo DUY NHẤT ở infrastructure/storage/in_memory_media_storage.dart', () {
      expect(declaredIn(_loadLib(), 'InMemoryMediaStorage'), [_infraMediaFile]);
    });

    test('M3 file infrastructure dùng luật media của Domain, không nhân bản literal tiền tố media/', () {
      final files = _loadM3Lib();
      final text = _stripComments(files[_infraMediaFile]!);
      final targets = {
        for (final d in _directives(text))
          if (d.kind != 'part')
            for (final uri in d.uris) _resolveInternal(_infraMediaFile, uri),
      };

      expect(targets, contains('domain/repositories/media_storage.dart'));
      expect(targets, contains('domain/services/media_path_rules.dart'));
      expect(
        RegExp(r'''["']media/''').hasMatch(text),
        isFalse,
        reason: 'luật path media có một nguồn duy nhất ở domain/services/media_path_rules.dart (mediaPrefix)',
      );
    });

    test('M3 không file lib/ nào ngoài Infrastructure, 7 shim và app/dependency_injection/ import hoặc export '
        'infrastructure/ (Domain, Data canonical, features, presentation, app shell bị cấm)', () {
      expect(infrastructureImportersOutsideAllowed(_loadM3Lib()), isEmpty);
    });

    test('M3 đồ thị không chu trình và mọi import nội bộ phân giải sau khi thêm Infrastructure', () {
      final files = _loadM3Lib();
      final graph = importGraph(files);

      expect(graph.containsKey(_infraMediaFile), isTrue);
      expect(
        importCycles(files).map((c) => c.map((f) => 'lib/$f').join(' <-> ')).toList(),
        isEmpty,
        reason: 'chu trình import/export còn tồn tại',
      );
      expect(unresolvedInternalImports(files), isEmpty);
    });
  });

  group('M3 compat shim data/media_storage.dart', () {
    const shim = 'data/media_storage.dart';

    test('M3 shim export `show InMemoryMediaStorage` từ infrastructure/storage/in_memory_media_storage.dart '
        'và không còn khai báo lớp tại chỗ', () {
      final files = _loadLib();
      final text = _stripComments(files[shim] ?? '');
      final exports = exportsOf(text);

      final fromInfra = [
        for (final e in exports)
          if (_resolveInternal(shim, e.uri) == _infraMediaFile) e,
      ];

      expect(text, isNotEmpty, reason: 'thiếu lib/$shim');
      expect(fromInfra, hasLength(1), reason: 'đúng một export từ $_infraMediaFile');
      expect(fromInfra.single.combinator, 'show');
      expect(fromInfra.single.names, ['InMemoryMediaStorage']);
      expect(declaredIn({shim: files[shim] ?? ''}, 'InMemoryMediaStorage'), isEmpty);
    });

    // M4 CHUYỂN TRẠNG THÁI: thay "M3 shim vẫn giữ provider mediaStorage + part .g.dart tới M4"
    // (hết hạn đúng như tên test: "tới M4") bằng "provider chuyển sang DI; shim export-only".
    test('M4 shim không còn provider mediaStorage/part .g.dart; mediaStorage khai báo duy nhất ở DI '
        '(thay trạng thái-M3 "giữ provider tới M4")', () {
      final files = _loadLib();
      final text = _stripComments(files[shim] ?? '');

      expect(text, isNot(contains("part 'media_storage.g.dart';")));
      expect(_riverpodAnnotation.hasMatch(text), isFalse);
      expect(declaredIn(files, 'mediaStorage'), ['${_diPrefix}media_storage_providers.dart']);
    });
  });

  // ═══════════════════════════════════════════════════════════════════════════
  // M4 Dependency Injection (CHỈ THÊM; ngoại lệ đã liệt kê: 3 test shim chuyển trạng thái-M4 ở trên)
  // ═══════════════════════════════════════════════════════════════════════════

  // Bộ quét tự kiểm M4 (lib ảo): PASS ngay vì kiểm công cụ quét, không kiểm production.
  group('M4 bộ quét tự kiểm (lib ảo)', () {
    const file = '${_diPrefix}person_providers.dart';

    List<String> scan(String source, {String path = file}) => diViolations({path: source});

    test('M4 DI sạch (Domain, Data canonical, Infrastructure, nepnha_core, riverpod_annotation, DI khác, '
        'part .g.dart của chính nó) → 0 vi phạm', () {
      final problems = scan('''
import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/data/models/family_state.dart';
import 'package:nepnha/data/repositories/store_person_repository.dart';
import 'package:nepnha/data/stores/family_store.dart';
import 'package:nepnha/domain/repositories/person_repository.dart';
import 'package:nepnha/infrastructure/storage/in_memory_media_storage.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'media_storage_providers.dart';
import '../../domain/services/media_path_rules.dart';

part 'person_providers.g.dart';
''');

      expect(problems, isEmpty);
    });

    test('M4 bắt import 7 shim (canonical và tương đối) kèm tên file và số dòng', () {
      for (final uri in const [
        'package:nepnha/data/family_repository.dart',
        'package:nepnha/data/person_repository.dart',
        'package:nepnha/data/media_storage.dart',
        '../../data/death_date_repository.dart',
      ]) {
        final problems = scan("import '$uri';\n");

        expect(problems, hasLength(1), reason: uri);
        expect(problems.single, contains('lib/$file:1'), reason: uri);
        expect(problems.single, contains('compat shim'), reason: uri);
      }
    });

    test('M4 bắt features, presentation, app shell, main.dart, services (canonical và tương đối)', () {
      for (final uri in const [
        'package:nepnha/features/kinship/routes.dart',
        'package:nepnha/presentation/person/screens/person_screen.dart',
        'package:nepnha/app/router.dart',
        'package:nepnha/app/failure_messages.dart',
        'package:nepnha/main.dart',
        'package:nepnha/services/auth_service.dart',
        '../router.dart',
        '../../features/kinship/routes.dart',
      ]) {
        final problems = scan("import '$uri';\n");

        expect(problems, hasLength(1), reason: uri);
        expect(problems.single, contains('lib/$file:1'), reason: uri);
      }
    });

    test('M4 bắt Flutter, flutter_riverpod, riverpod thuần, drift, Firebase, path_provider, uuid', () {
      for (final uri in const [
        'package:flutter/material.dart',
        'package:flutter/foundation.dart',
        'package:flutter_riverpod/flutter_riverpod.dart',
        'package:flutter_test/flutter_test.dart',
        'package:riverpod/riverpod.dart',
        'package:drift/drift.dart',
        'package:firebase_auth/firebase_auth.dart',
        'package:cloud_firestore/cloud_firestore.dart',
        'package:path_provider/path_provider.dart',
        'package:uuid/uuid.dart',
      ]) {
        final problems = scan("import '$uri';\n");

        expect(problems, hasLength(1), reason: uri);
        expect(problems.single, contains('lib/$file:1'), reason: uri);
        expect(problems.single, contains(uri), reason: uri);
      }
    });

    test('M4 bắt dart:*, nepnha_core/src, nepnha_core/testing ngoài sample_family, '
        'data/datasources và data/mappers', () {
      for (final uri in const [
        'dart:io',
        'dart:async',
        'dart:ui',
        'package:nepnha_core/src/models/family.dart',
        'package:nepnha_core/testing/fakes.dart',
        'package:nepnha/data/datasources/family_local_data_source.dart',
        'package:nepnha/data/mappers/person_mapper.dart',
      ]) {
        final problems = scan("import '$uri';\n");

        expect(problems, hasLength(1), reason: uri);
        expect(problems.single, contains('lib/$file:1'), reason: uri);
      }
    });

    // CP2-E (THÊM; không nới các test quanh nó): phạm vi `dart:io` đổi đúng cho bootstrap.dart, còn lại giữ cấm.
    test('M4 CP2-E dart:io CHỈ được ở bootstrap.dart; bootstrap vẫn bị cấm Flutter, path_provider, uuid, drift, '
        'dart:async/ui, features, app shell, datasources, sample_family; được Domain, data/{stores,models}, '
        'Infrastructure, DI khác, nepnha_core, riverpod_annotation', () {
      expect(scan("import 'dart:io';", path: _diBootstrap), isEmpty);
      expect(scan("import 'dart:io';"), hasLength(1));
      expect(scan("import 'dart:io';", path: _diFamilyData), hasLength(1));
      expect(scan("import 'dart:io';", path: '${_diPrefix}media_storage_providers.dart'), hasLength(1));

      for (final uri in const [
        'dart:async',
        'dart:ui',
        'dart:isolate',
        'package:flutter/foundation.dart',
        'package:flutter/material.dart',
        'package:flutter_riverpod/flutter_riverpod.dart',
        'package:path_provider/path_provider.dart',
        'package:uuid/uuid.dart',
        'package:drift/drift.dart',
        'package:drift/native.dart',
        'package:nepnha_core/testing/sample_family.dart',
        'package:nepnha/features/kinship/routes.dart',
        'package:nepnha/app/failure_messages.dart',
        'package:nepnha/main.dart',
        'package:nepnha/data/datasources/local/family_local_data_source.dart',
        'package:nepnha/data/family_repository.dart',
      ]) {
        final problems = scan("import '$uri';\n", path: _diBootstrap);

        expect(problems, hasLength(1), reason: uri);
        expect(problems.single, contains('lib/$_diBootstrap:1'), reason: uri);
      }
      expect(
        scan('''
import 'dart:io';
import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/app/dependency_injection/media_storage_providers.dart';
import 'package:nepnha/data/models/family_state.dart';
import 'package:nepnha/data/stores/persistent_family_store.dart';
import 'package:nepnha/infrastructure/database/family_dao.dart';
import 'package:nepnha/infrastructure/database/family_database.dart';
import 'package:nepnha/infrastructure/database/migrations/family_migrations.dart';
import 'package:nepnha/infrastructure/storage/file_media_storage.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
''', path: _diBootstrap),
        isEmpty,
      );
    });

    test('M4 nepnha_core/testing/sample_family.dart CHỈ được ở family_data_providers.dart', () {
      const uri = "import 'package:nepnha_core/testing/sample_family.dart';";

      expect(scan(uri), hasLength(1));
      expect(scan(uri, path: _diFamilyData), isEmpty);
      expect(scan(uri, path: '${_diPrefix}media_storage_providers.dart'), hasLength(1));
    });

    test('M4 part chỉ được là part của chính file; bắt part khác, part of, export (không barrel)', () {
      expect(scan("part 'person_providers.g.dart';"), isEmpty);
      expect(scan("part 'khac_providers.g.dart';"), hasLength(1));
      expect(scan("part 'person_providers.dart';"), hasLength(1));
      expect(scan("part of 'x.dart';"), hasLength(1));
      expect(scan("export 'package:nepnha/domain/repositories/person_repository.dart';"), hasLength(1));
      expect(scan("export 'package:nepnha/app/dependency_injection/family_data_providers.dart';"), hasLength(1));
    });

    test('M4 bỏ qua comment; chỉ xét app/dependency_injection/ và bỏ file sinh mã', () {
      expect(scan("// import 'package:flutter/material.dart';\n/* import 'dart:io'; */\n"), isEmpty);
      expect(
        diViolations({
          'app/router.dart': "import 'package:flutter/material.dart';",
          'domain/x.dart': "import 'package:flutter/material.dart';",
          '${_diPrefix}person_providers.g.dart': "import 'package:flutter/material.dart';",
        }),
        isEmpty,
      );
    });

    test('M4 diImporterViolations bắt Domain/Infrastructure/Data (kể cả data/{repositories,stores,models}) '
        'import hoặc export DI; cho phép 7 shim, features, presentation, app shell', () {
      const diUri = "import 'package:nepnha/app/dependency_injection/family_data_providers.dart';\n";
      final problems = diImporterViolations({
        _diFamilyData: '',
        'domain/repositories/x.dart': diUri,
        'infrastructure/storage/x.dart': diUri,
        'data/stores/x.dart': diUri,
        'data/repositories/x.dart': "export 'package:nepnha/app/dependency_injection/family_data_providers.dart';",
        'data/models/x.dart': "import '../../app/dependency_injection/family_data_providers.dart';",
        'data/mappers/x.dart': diUri,
        // Được phép:
        'data/family_repository.dart': "export '../app/dependency_injection/family_data_providers.dart' show familyReaderProvider;",
        'data/media_storage.dart': diUri,
        'features/kinship/controller/c.dart': diUri,
        'presentation/person/viewmodels/v.dart': diUri,
        'app/router.dart': diUri,
        'main.dart': diUri,
      });

      expect(problems, hasLength(6));
      for (final p in const [
        'lib/domain/repositories/x.dart:1',
        'lib/infrastructure/storage/x.dart:1',
        'lib/data/stores/x.dart:1',
        'lib/data/repositories/x.dart:1',
        'lib/data/models/x.dart:1',
        'lib/data/mappers/x.dart:1',
      ]) {
        expect(problems.any((v) => v.contains(p)), isTrue, reason: p);
      }
    });

    test('M4 dataFilesImportingDi liệt kê file trong data/ chạm DI (kể cả shim) để đối chiếu danh sách cứng', () {
      final importers = dataFilesImportingDi({
        _diFamilyData: '',
        'data/family_repository.dart': "export '../app/dependency_injection/family_data_providers.dart' show a;",
        'data/person_repository.dart': "export 'package:nepnha/domain/repositories/person_repository.dart' show P;",
        'data/stores/x.dart': "import 'package:nepnha/app/dependency_injection/family_data_providers.dart';",
        'features/a.dart': "import 'package:nepnha/app/dependency_injection/family_data_providers.dart';",
      });

      expect(importers, ['data/family_repository.dart', 'data/stores/x.dart']);
    });

    test('M4 consumerLayerViolations bắt features/presentation import Data canonical hoặc Infrastructure; '
        'cho phép DI, domain, nepnha_core, thư mục data/ cục bộ của feature; shim thuộc luật shim riêng', () {
      final problems = consumerLayerViolations({
        'features/a/c.dart': "import 'package:nepnha/data/stores/in_memory_family_store.dart';",
        'features/b/c.dart': "import '../../data/repositories/store_person_repository.dart';",
        'features/c/c.dart': "export 'package:nepnha/data/models/family_state.dart';",
        'presentation/p/viewmodels/v.dart': "import 'package:nepnha/infrastructure/storage/in_memory_media_storage.dart';",
        'presentation/p/screens/s.dart': "import 'package:nepnha/data/datasources/x.dart';",
        // Được phép:
        'features/customs/controller/ok.dart': '''
import '../data/content_repository.dart';
import 'package:nepnha/features/customs/data/content_repository.dart';
import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/domain/repositories/person_repository.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha/data/family_repository.dart';
''',
        'app/router.dart': "import 'package:nepnha/data/stores/family_store.dart';",
      });

      expect(problems, hasLength(5));
      for (final p in const [
        'lib/features/a/c.dart:1',
        'lib/features/b/c.dart:1',
        'lib/features/c/c.dart:1',
        'lib/presentation/p/viewmodels/v.dart:1',
        'lib/presentation/p/screens/s.dart:1',
      ]) {
        expect(problems.any((v) => v.contains(p)), isTrue, reason: p);
      }
    });

    const goodFamilyShim = '''
// shim
export 'package:nepnha/app/dependency_injection/family_data_providers.dart'
    show
        FamilyReaderProvider,
        FamilyRepositoryProvider,
        InMemoryFamilyStoreProvider,
        familyReaderProvider,
        familyRepositoryProvider,
        inMemoryFamilyStoreProvider;
export 'package:nepnha/data/repositories/list_ops.dart' show upsertBy;
export 'package:nepnha/data/repositories/store_family_repository.dart'
    show InMemoryFamilyRepository;
export 'package:nepnha/data/stores/family_integrity.dart' show integrityProblem;
export 'package:nepnha/data/stores/in_memory_family_store.dart'
    show InMemoryFamilyStore;
export 'package:nepnha/domain/repositories/family_repository.dart'
    show FamilyRepository;
''';
    const familyShim = 'data/family_repository.dart';

    test('M4 shimExportOnlyProblems: shim đúng thiết kế (family) → 0 vi phạm', () {
      expect(shimExportOnlyProblems(familyShim, goodFamilyShim), isEmpty);
    });

    test('M4 shimExportOnlyProblems bắt import, part, annotation, provider/lớp khai báo tại chỗ', () {
      expect(
        shimExportOnlyProblems(familyShim, "import 'package:nepnha_core/nepnha_core.dart';\n$goodFamilyShim"),
        isNotEmpty,
      );
      expect(shimExportOnlyProblems(familyShim, "$goodFamilyShim\npart 'family_repository.g.dart';"), isNotEmpty);
      expect(
        shimExportOnlyProblems(familyShim, '$goodFamilyShim\n@Riverpod(keepAlive: true)\nint x(Ref ref) => 1;'),
        isNotEmpty,
      );
      expect(shimExportOnlyProblems(familyShim, '$goodFamilyShim\nclass Extra {}'), isNotEmpty);
      expect(shimExportOnlyProblems(familyShim, '$goodFamilyShim\nconst a = 1;'), isNotEmpty);
    });

    test('M4 shimExportOnlyProblems bắt export thiếu show / hide, export thừa familyStoreProvider hoặc '
        'Store*, export thiếu provider sinh, export DI sai file', () {
      final noShow = goodFamilyShim.replaceFirst(
        "export 'package:nepnha/data/repositories/list_ops.dart' show upsertBy;",
        "export 'package:nepnha/data/repositories/list_ops.dart';",
      );
      final hide = goodFamilyShim.replaceFirst(
        "export 'package:nepnha/data/repositories/list_ops.dart' show upsertBy;",
        "export 'package:nepnha/data/repositories/list_ops.dart' hide upsertBy;",
      );
      final leakStore = goodFamilyShim.replaceFirst('familyReaderProvider,', 'familyReaderProvider, familyStoreProvider,');
      final leakClass = goodFamilyShim.replaceFirst('show InMemoryFamilyRepository;', 'show InMemoryFamilyRepository, StoreFamilyRepository;');
      final missingProvider = goodFamilyShim.replaceFirst('InMemoryFamilyStoreProvider,', '');
      final wrongDi = goodFamilyShim.replaceFirst('family_data_providers.dart', 'person_providers.dart');

      for (final bad in [noShow, hide, leakStore, leakClass, missingProvider, wrongDi]) {
        expect(shimExportOnlyProblems(familyShim, bad), isNotEmpty, reason: bad);
      }
    });

    test('M4 shimExportOnlyProblems: shim không có export DI nào → vi phạm', () {
      final noDi = goodFamilyShim.replaceRange(
        goodFamilyShim.indexOf('export'),
        goodFamilyShim.indexOf("export 'package:nepnha/data/repositories/list_ops.dart'"),
        '',
      );

      expect(shimExportOnlyProblems(familyShim, noDi), isNotEmpty);
    });

    test('M4 _legacyProviderSymbols: 9 biến + 9 lớp provider sinh, không có familyStore', () {
      final all = {for (final shim in _shimToDi.keys) ..._legacyProviderSymbols(shim)};

      expect(all, hasLength(18));
      expect(all, containsAll(['inMemoryFamilyStoreProvider', 'InMemoryFamilyStoreProvider', 'mediaStorageProvider', 'MediaStorageProvider']));
      expect(all, isNot(contains('familyStoreProvider')));
      expect(all, isNot(contains('FamilyStoreProvider')));
    });

    test('M4 orphanGeneratedViolations: .g.dart phải có file nguồn khai báo part tương ứng', () {
      final problems = orphanGeneratedViolations({
        'data/a.dart': "part 'a.g.dart';",
        'data/a.g.dart': "part of 'a.dart';",
        'data/b.g.dart': "part of 'b.dart';", // mồ côi: không có b.dart
        'data/c.dart': 'class C {}', // nguồn không khai báo part
        'data/c.g.dart': "part of 'c.dart';",
        'data/d.dart': "part 'khac.g.dart';", // part trỏ file khác
        'data/d.g.dart': "part of 'd.dart';",
        'app/dependency_injection/e.dart': "part 'e.g.dart';",
        'app/dependency_injection/e.g.dart': '',
      });

      expect(problems, hasLength(3));
      expect(problems.any((p) => p.contains('lib/data/b.g.dart')), isTrue);
      expect(problems.any((p) => p.contains('lib/data/c.g.dart')), isTrue);
      expect(problems.any((p) => p.contains('lib/data/d.g.dart')), isTrue);
    });

    test('M4 generatedProviderDeclarations chỉ đếm biến provider khai báo trong file sinh mã', () {
      final where = generatedProviderDeclarations({
        'data/a.g.dart': 'final fooProvider = FooProvider._();',
        'app/dependency_injection/a.g.dart': 'final fooProvider = FooProvider._();',
        'app/dependency_injection/a.dart': 'final fooProvider = 1;',
        'data/b.g.dart': 'final barProvider = BarProvider._();',
      }, 'fooProvider');

      expect(where, ['app/dependency_injection/a.g.dart', 'data/a.g.dart']);
    });

    test('M4 withConsumersOnDi chỉ viết lại import shim của features/presentation thành import DI '
        '(mô phỏng TV1 đổi import; không đổi file khác)', () {
      final files = {
        'features/kinship/controller/k.dart': "import 'package:nepnha/data/family_repository.dart';\nimport 'package:nepnha_core/nepnha_core.dart';",
        'presentation/p/viewmodels/v.dart': "import 'package:nepnha/data/media_storage.dart';",
        'data/person_repository.dart': "export 'x.dart';",
        'app/router.dart': "import 'package:nepnha/data/person_repository.dart';",
      };

      final migrated = withConsumersOnDi(files);

      expect(
        migrated['features/kinship/controller/k.dart'],
        "import 'package:nepnha/app/dependency_injection/family_data_providers.dart';\nimport 'package:nepnha_core/nepnha_core.dart';",
      );
      expect(
        migrated['presentation/p/viewmodels/v.dart'],
        "import 'package:nepnha/app/dependency_injection/media_storage_providers.dart';",
      );
      expect(migrated['data/person_repository.dart'], files['data/person_repository.dart']);
      expect(migrated['app/router.dart'], files['app/router.dart']);
    });

    test('M4 AC-M4-8 mô phỏng: lib ảo có 2 controller import shim → bị bắt; sau khi đổi sang DI → '
        'không còn vi phạm nào của luật shim/consumer/Data→DI/chu trình/phân giải', () {
      final files = {
        'features/kinship/controller/kinship_controller.dart':
            "import 'package:nepnha/data/family_repository.dart';",
        'features/ritual/controller/ritual_controller.dart':
            "import 'package:nepnha/data/family_repository.dart';",
        'data/family_repository.dart':
            "export 'package:nepnha/app/dependency_injection/family_data_providers.dart' show familyReaderProvider;",
        _diFamilyData: "import 'package:nepnha/domain/repositories/family_repository.dart';",
        'domain/repositories/family_repository.dart': '',
      };

      final before = shimConsumerViolations(files);
      final migrated = withConsumersOnDi(files);

      expect(before, hasLength(2));
      expect(shimConsumerViolations(migrated), isEmpty);
      expect(shimImportersOutsideShims(migrated), isEmpty);
      expect(consumerLayerViolations(migrated), isEmpty);
      expect(infrastructureImportersOutsideAllowed(migrated), isEmpty);
      expect(diImporterViolations(migrated), isEmpty);
      expect(unresolvedInternalImports(migrated), isEmpty);
      expect(importCycles(migrated), isEmpty);
    });
  });

  group('M4 lib/ thật · cấu trúc DI (AC-M4-1, AC-M4-6)', () {
    // CP2-E: ĐỔI PHẠM VI đúng một file (plan :342 liệt kê `bootstrap.dart` trong DI); mọi file thừa khác vẫn bị bắt.
    test('M4 app/dependency_injection/ có ĐÚNG 7 file provider + bootstrap.dart (CP2-E), không barrel/file thừa', () {
      final files = _loadLib();

      final actual = {
        for (final p in files.keys)
          if (p.startsWith(_diPrefix) && !_isGenerated(p)) p,
      };

      expect(actual, {..._diProviders.keys, _diBootstrap});
    });

    for (final di in _diProviders.keys) {
      final base = di.substring(_diPrefix.length, di.length - '.dart'.length);
      test('M4 $di khai báo `part $base.g.dart` và file sinh mã tồn tại (AC-M4-6, cần build_runner)', () {
        final files = _loadLib();
        final text = _stripComments(files[di] ?? '');

        expect(text, isNotEmpty, reason: 'thiếu lib/$di');
        expect(
          _directives(text).where((d) => d.kind == 'part').map((d) => d.uris.join()).toList(),
          ['$base.g.dart'],
          reason: 'đúng một part, là file sinh mã của chính nó',
        );
        expect(files.containsKey('$_diPrefix$base.g.dart'), isTrue, reason: 'chưa sinh lib/$_diPrefix$base.g.dart');
      });
    }

    _diProviders.forEach((di, providers) {
      test('M4 $di: đúng ${providers.length} provider @Riverpod(keepAlive: true) $providers, '
          'kiểu trả về đúng, không @riverpod autoDispose', () {
        final text = _stripComments(_loadLib()[di] ?? '');

        expect(text, isNotEmpty, reason: 'thiếu lib/$di');
        expect(
          RegExp(r'@Riverpod\(\s*keepAlive:\s*true\s*\)').allMatches(text),
          hasLength(providers.length),
        );
        expect(RegExp(r'@Riverpod\b').allMatches(text), hasLength(providers.length),
            reason: 'mọi @Riverpod phải là keepAlive: true (không có biến thể khác)');
        expect(RegExp(r'@riverpod\b').hasMatch(text), isFalse, reason: '@riverpod = autoDispose, trái CP1');
        for (final provider in providers) {
          final type = _diReturnTypes[provider]!;
          expect(
            RegExp('^[ \\t]*$type\\s+$provider\\s*\\(\\s*Ref\\s+\\w+\\s*\\)', multiLine: true).hasMatch(text),
            isTrue,
            reason: 'provider $provider phải trả về $type',
          );
        }
      });
    });

    test('M4 10 provider (9 CP1 + familyStore) mỗi provider khai báo DUY NHẤT ở DI (hàm nguồn)', () {
      final files = _loadLib();

      _diProviders.forEach((di, providers) {
        for (final provider in providers) {
          expect(declaredIn(files, provider), [di], reason: '$provider chỉ được khai báo ở $di');
        }
      });
      expect(_diProviders.values.expand((p) => p), hasLength(10));
    });

    test('M4 mỗi biến provider sinh ra (`xProvider`) chỉ có ở file .g.dart của DI (không bản sao ở lib/data/)', () {
      final files = _loadLib();

      _diProviders.forEach((di, providers) {
        final gen = '${di.substring(0, di.length - '.dart'.length)}.g.dart';
        for (final provider in providers) {
          expect(
            generatedProviderDeclarations(files, '${provider}Provider'),
            [gen],
            reason: '${provider}Provider phải chỉ được sinh ở lib/$gen',
          );
        }
      });
    });

    test('M4 AC-M4-6 mọi file .g.dart trong lib/ có file nguồn khai báo part tương ứng '
        '(0 .g.dart mồ côi, nhất là lib/data/*.g.dart cũ)', () {
      expect(orphanGeneratedViolations(_loadLib()), isEmpty);
    });

    test('M4 AC-M4-6 .g.dart không được git theo dõi (ADR-015)', () {
      final ProcessResult result;
      try {
        result = Process.runSync('git', ['ls-files', '--', 'lib']);
      } on ProcessException catch (e) {
        fail('CHƯA KIỂM CHỨNG: không chạy được git (${e.message})');
      }
      if (result.exitCode != 0) {
        fail('CHƯA KIỂM CHỨNG: git ls-files exit ${result.exitCode}: ${result.stderr}');
      }

      final tracked = [
        for (final line in (result.stdout as String).split('\n'))
          if (line.trim().endsWith('.g.dart') || line.trim().endsWith('.freezed.dart')) line.trim(),
      ];

      expect(tracked, isEmpty);
    });
  });

  group('M4 lib/ thật · luật phụ thuộc DI (AC-M4-5)', () {
    test('M4 DI chỉ import Domain, data/{repositories,stores,models}, Infrastructure, nepnha_core, '
        'riverpod_annotation, DI khác; sample_family chỉ ở family_data_providers.dart; '
        'không shim/features/presentation/app shell/Flutter', () {
      expect(diViolations(_loadM4Lib()), isEmpty);
    });

    // CP2-E (THÊM): composition root. RED tới khi có lib/app/dependency_injection/bootstrap.dart và main.dart gọi nó.
    test('CP2-E bootstrap.dart tồn tại, KHÔNG khai báo provider (@Riverpod) và không có part/export', () {
      final text = _stripComments(_loadM4Lib()[_diBootstrap] ?? '');

      expect(text, isNotEmpty, reason: 'thiếu lib/$_diBootstrap');
      expect(_riverpodAnnotation.hasMatch(text), isFalse);
      expect(_directives(text).where((d) => d.kind == 'part' || d.kind == 'export'), isEmpty);
    });

    test('CP2-E chỉ lib/main.dart import bootstrap.dart (features/presentation/app shell/DI khác không được gọi '
        'composition root; không ai export lại nó)', () {
      final importers = <String>{};
      final reExporters = <String>[];
      _loadM4Lib().forEach((path, source) {
        if (_isGenerated(path)) return;
        for (final d in _directives(_stripComments(source))) {
          if (d.kind == 'part') continue;
          for (final uri in d.uris) {
            if (_resolveInternal(path, uri) != _diBootstrap) continue;
            importers.add(path);
            if (d.kind == 'export') reExporters.add(path);
          }
        }
      });

      expect(importers, {'main.dart'});
      expect(reExporters, isEmpty);
    });

    test('M4 Domain, Data canonical, Infrastructure không import/export DI', () {
      expect(diImporterViolations(_loadM4Lib()), isEmpty);
    });

    test('M4 ngoại lệ Data→DI DUY NHẤT là đúng 7 shim (danh sách cứng): đủ 7, không file nào khác', () {
      final importers = dataFilesImportingDi(_loadM4Lib());

      expect(importers, _shimFiles.toList()..sort());
    });

    test('M4 mỗi shim chỉ export DI từ đúng file DI của mình ($_shimToDi)', () {
      final files = _loadM4Lib();

      final wrong = <String>[];
      _shimToDi.forEach((shim, di) {
        for (final e in exportsOf(_stripComments(files[shim] ?? ''))) {
          final target = _resolveInternal(shim, e.uri);
          if (target != null && target.startsWith(_diPrefix) && target != di) {
            wrong.add('lib/$shim export lib/$target (mong lib/$di)');
          }
        }
      });

      expect(wrong, isEmpty);
    });

    test('M4 features/ và presentation/ chỉ lấy provider qua DI: không import Data canonical hay Infrastructure '
        '(import shim vẫn thuộc luật shim M1/M2 riêng, không đếm hai lần)', () {
      final files = _loadM4Lib();

      expect(files.keys.any((p) => p.startsWith('features/')), isTrue, reason: 'phải quét features/ (không bỏ quét)');
      expect(consumerLayerViolations(files), isEmpty);
    });

    test('M4 không chu trình import/export toàn lib (shim → DI → Data/Domain/Infrastructure một chiều)', () {
      expect(
        importCycles(_loadM4Lib()).map((c) => c.map((f) => 'lib/$f').join(' <-> ')).toList(),
        isEmpty,
      );
    });

    test('M4 mọi import/export/part nội bộ vẫn phân giải về file tồn tại (sau khi thêm DI)', () {
      expect(unresolvedInternalImports(_loadM4Lib()), isEmpty);
    });

    test('M4 Infrastructure chỉ được import bởi Infrastructure, 7 shim và DI (DI thật sự import media in-memory)', () {
      final files = _loadM4Lib();

      expect(infrastructureImportersOutsideAllowed(files), isEmpty);
      final diImportsInfra = [
        for (final di in _diProviders.keys)
          for (final d in _directives(_stripComments(files[di] ?? '')))
            if (d.kind == 'import')
              for (final uri in d.uris)
                if (_resolveInternal(di, uri)?.startsWith(_infraPrefix) ?? false) di,
      ];
      expect(diImportsInfra, ['${_diPrefix}media_storage_providers.dart']);
    });
  });

  group('M4 lib/ thật · 7 compat shim export-only (AC-M4-4)', () {
    for (final shim in _shimToDi.keys) {
      test('M4 $shim: chỉ `export ... show`, không import/part/provider/annotation/mã khác; '
          'hợp show = CP1 ∪ provider sinh; export DI từ ${_shimToDi[shim]}', () {
        final text = _loadLib()[shim];

        expect(text, isNotNull, reason: 'thiếu lib/$shim');
        expect(shimExportOnlyProblems(shim, text!), isEmpty);
      });
    }

    test('M4 D3-04: không shim nào export familyStoreProvider/FamilyStoreProvider (và FamilyStore, Store*Repository) '
        '— đây chỉ là public bổ sung ở đường canonical', () {
      final files = _loadLib();
      const forbidden = {'familyStoreProvider', 'FamilyStoreProvider', 'FamilyStore'};

      final leaked = [
        for (final shim in _shimFiles)
          for (final e in exportsOf(_stripComments(files[shim] ?? '')))
            for (final n in e.names)
              if (forbidden.contains(n) || (n.startsWith('Store') && n.endsWith('Repository'))) '$shim export $n',
      ];

      expect(leaked, isEmpty);
    });

    test('M4 31 symbol CP1 = 22 export CP1 + 9 provider; mỗi provider có đủ biến + lớp sinh qua shim (18 tên)', () {
      final providerSymbols = {for (final shim in _shimToDi.keys) ..._legacyProviderSymbols(shim)};
      final files = _loadLib();
      final shown = {
        for (final shim in _shimFiles)
          for (final e in exportsOf(_stripComments(files[shim] ?? ''))) ...e.names,
      };

      expect(providerSymbols, hasLength(18));
      expect(shown, containsAll(providerSymbols));
      expect(shown, hasLength(22 + 18));
    });
  });

  group('M4 AC-M4-8 · TV1 đổi import shim → DI làm 2 FAIL xanh (lib ảo trong bộ nhớ, KHÔNG sửa file TV1)', () {
    const controllers = [
      'features/kinship/controller/kinship_controller.dart',
      'features/ritual/controller/ritual_controller.dart',
    ];

    test('M4 AC-M4-8 hai controller tồn tại; sau khi (trong bộ nhớ) đổi '
        '`package:nepnha/data/family_repository.dart` → `package:nepnha/app/dependency_injection/'
        'family_data_providers.dart` thì import của chúng phân giải và chỉ lấy provider qua DI', () {
      final files = _loadM4Lib();
      final migrated = withConsumersOnDi(files);

      for (final c in controllers) {
        expect(files.containsKey(c), isTrue, reason: 'thiếu lib/$c');
        final targets = {
          for (final d in _directives(_stripComments(migrated[c]!)))
            if (d.kind == 'import')
              for (final uri in d.uris) _resolveInternal(c, uri),
        };
        expect(targets, contains(_diFamilyData), reason: c);
        expect(targets.where((t) => t != null && _shimFiles.contains(t)), isEmpty, reason: c);
        expect(
          migrated[c]!.contains('familyReaderProvider'),
          isTrue,
          reason: '$c dùng familyReaderProvider; DI phải khai báo hàm familyReader',
        );
      }
      expect(declaredIn(migrated, 'familyReader'), [_diFamilyData]);
    });

    test('M4 AC-M4-8 trên lib ảo đã đổi: không còn vi phạm luật shim (M1/M2), consumer, Data→DI, '
        'Infrastructure, chu trình, phân giải import (nghĩa là 2 FAIL TV1 xanh, không phát sinh luật khác)', () {
      final migrated = withConsumersOnDi(_loadM4Lib());

      expect(shimConsumerViolations(migrated), isEmpty);
      expect(shimImportersOutsideShims(migrated), isEmpty);
      expect(consumerLayerViolations(migrated), isEmpty);
      expect(infrastructureImportersOutsideAllowed(migrated), isEmpty);
      expect(diImporterViolations(migrated), isEmpty);
      expect(diViolations(migrated), isEmpty);
      expect(dataFilesImportingDi(migrated), _shimFiles.toList()..sort());
      expect(unresolvedInternalImports(migrated), isEmpty);
      expect(importCycles(migrated), isEmpty);
      expect(domainClosureViolations(migrated), isEmpty);
    });
  });
}
