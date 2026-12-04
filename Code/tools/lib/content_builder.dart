import 'dart:convert';
import 'dart:io';

import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_tools/schema_validator.dart' as schema;
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';
import 'package:yaml/yaml.dart';

final class BuildReport {
  const BuildReport({
    required this.publish,
    this.ritualsLoaded = 0,
    this.ritualsSkipped = 0,
    this.refusalTerms = 0,
  });

  final PublishReport publish;
  final int ritualsLoaded;
  final int ritualsSkipped;
  final int refusalTerms;
}

/// Dựng content.db từ YAML (ADR-010, ADR-017). Chỉ thẻ qua [PublishGate] được ghi vào DB.
/// Mọi YAML thẻ, nguồn, mẫu văn khấn phải qua content/schema ([schemaDir], mặc định contentDir/schema);
/// có lỗi thì trả [Err] gom đủ lỗi và không đụng [outPath].
/// Không ném exception: mọi lỗi trả [Err] (ADR-006).
Result<BuildReport> buildContentDb({
  required String contentDir,
  required String outPath,
  String? schemaDir,
  StringSink? log,
  DateTime? builtAt,
  String? contentVersion,
}) {
  try {
    final dir = Directory(contentDir);
    if (!dir.existsSync())
      return Err(Unknown('Thiếu thư mục nội dung: $contentDir'));

    final refusal = <String, List<String>>{};
    final errors = _validate(
      contentDir,
      _loadSchemas(schemaDir ?? p.join(contentDir, 'schema')),
      refusal,
    );
    if (errors.isNotEmpty) return Err(Unknown(errors.join('\n')));

    final ctx = _Ctx(_loadCatalog(contentDir));
    final cards = _loadCards(contentDir, ctx);
    final report = PublishGate.partition(cards);
    final skipped = <String>[];
    final rituals = _loadRituals(contentDir, ctx, skipped);
    // Nguồn mâu thuẫn chỉ lộ ra khi đối chiếu thẻ và mẫu với danh mục: vẫn trước khi ghi DB.
    if (ctx.errors.isNotEmpty) return Err(Unknown(ctx.errors.join('\n')));

    final sink = log;
    if (sink != null) {
      if (report.rejected.isNotEmpty) {
        sink.writeln('Thẻ bị loại (${report.rejected.length}):');
        for (final r in report.rejected) {
          sink.writeln('  ${r.card.id}: ${r.reasons.map(_reason).join(', ')}');
        }
      }
      if (skipped.isNotEmpty) {
        sink.writeln('Mẫu văn khấn bị loại (${skipped.length}):');
        skipped.forEach((s) => sink.writeln('  $s'));
      }
      if (refusal.isEmpty) {
        sink.writeln(
          'Không có cụm từ chối nào: thiếu hoặc rỗng content/refusal_terms.yaml.',
        );
      }
    }

    final time = (builtAt ?? DateTime.now()).toUtc();
    _writeDb(
      outPath,
      report.published,
      rituals,
      refusal,
      ctx.catalog,
      time,
      contentVersion ?? _version(time),
    );
    return Ok(
      BuildReport(
        publish: report,
        ritualsLoaded: rituals.length,
        ritualsSkipped: skipped.length,
        refusalTerms: refusal.values.fold(0, (n, l) => n + l.length),
      ),
    );
  } on _ContentError catch (e) {
    return Err(Unknown(e.message));
  } catch (e) {
    return Err(Unknown(e));
  }
}

final class _ContentError implements Exception {
  _ContentError(this.message);
  final String message;
}

String _reason(PublishRejection r) => switch (r) {
  PublishRejection.noQualifiedSource => 'thiếu nguồn bậc A/B',
  PublishRejection.noReviewer => 'chưa có người duyệt',
  PublishRejection.selfReviewed => 'người duyệt trùng người soạn',
  PublishRejection.unresolvedTodo => 'còn TODO(người soạn)',
};

String _version(DateTime t) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${t.year}.${two(t.month)}.${two(t.day)}-${two(t.hour)}${two(t.minute)}';
}

List<File> _yamlFiles(String dir, {bool recursive = false}) {
  final d = Directory(dir);
  if (!d.existsSync()) return const [];
  return d
      .listSync(recursive: recursive)
      .whereType<File>()
      .where((f) => f.path.endsWith('.yaml'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));
}

Object? _load(File f) {
  try {
    return loadYaml(f.readAsStringSync());
  } on YamlException catch (e) {
    throw _ContentError('YAML hỏng ${f.path}: ${e.message}');
  } on FileSystemException {
    throw _ContentError('Không đọc được ${f.path}: tệp phải lưu dạng UTF-8');
  }
}

// shortcut: lặp tay các khóa chỗ trống của RitualService (lõi), phải đồng bộ khi lõi thêm khóa.
const _slots = {
  'ngay_am',
  'can_chi',
  'tin_chu',
  'noi_o',
  'danh_xung',
  'ho_ten_nguoi_duoc_cung',
};

/// Lỗi chỗ trống {{...}} của [body]: chỉ nhận đúng khóa của RitualService, không dấu cách, không dấu { } lẻ.
List<String> _slotProblems(String body) {
  final out = <String>[];
  final rest = body.replaceAllMapped(RegExp(r'\{\{[^{}]*\}\}'), (m) {
    final key = m[0]!.substring(2, m[0]!.length - 2);
    if (!_slots.contains(key)) {
      out.add('body: chỗ trống không hợp lệ "${m[0]}"');
    }
    return '';
  });
  if (rest.contains(RegExp('[{}]'))) {
    out.add('body: còn dấu { hoặc } ngoài chỗ trống hợp lệ');
  }
  return out;
}

/// Tệp trong cards/, sources/, rituals/ hoặc gốc content mà bản dựng sẽ lặng lẽ bỏ qua.
List<String> _strayFiles(String contentDir) {
  final out = <String>[];
  void add(File f) => out.add(
    '${f.path}: không được nạp, đổi đuôi thành .yaml và đặt đúng thư mục',
  );
  for (final (sub, flat) in [
    ('cards', false),
    ('sources', true),
    ('rituals', true),
  ]) {
    final d = Directory(p.join(contentDir, sub));
    if (!d.existsSync()) continue;
    for (final f in d.listSync(recursive: true).whereType<File>()) {
      final name = p.basename(f.path);
      if (name.startsWith('.')) continue;
      final lower = name.toLowerCase();
      final badName =
          (lower.contains('.yaml') || lower.contains('.yml')) &&
          !name.endsWith('.yaml');
      final nested =
          flat &&
          name.endsWith('.yaml') &&
          !p.equals(p.dirname(f.path), d.path);
      if (badName || nested) add(f);
    }
  }
  for (final f in Directory(contentDir).listSync().whereType<File>()) {
    final name = p.basename(f.path);
    final lower = name.toLowerCase();
    if ((lower.startsWith('sources.y') ||
            lower.startsWith('refusal_terms.y')) &&
        name != 'sources.yaml' &&
        name != 'refusal_terms.yaml') {
      add(f);
    }
  }
  return out;
}

Map<String, Map> _loadSchemas(String dir) {
  final out = <String, Map>{};
  for (final name in ['card', 'source', 'ritual']) {
    final f = File(p.join(dir, '$name.schema.json'));
    if (!f.existsSync()) throw _ContentError('Thiếu schema: ${f.path}');
    final Object? json;
    try {
      json = jsonDecode(f.readAsStringSync());
    } on FormatException catch (e) {
      throw _ContentError('Schema không phải JSON ${f.path}: ${e.message}');
    }
    final bad = schema.schemaProblems(json);
    if (bad.isNotEmpty) {
      throw _ContentError('Schema ${f.path}:\n${bad.join('\n')}');
    }
    out[name] = json as Map;
  }
  return out;
}

/// Kiểm mọi YAML theo schema, gom tất cả lỗi (kể cả YAML hỏng). Nạp refusal_terms.yaml vào [refusal].
List<String> _validate(
  String contentDir,
  Map<String, Map> schemas,
  Map<String, List<String>> refusal,
) {
  final errors = _strayFiles(contentDir);
  final firstFile = <String, String>{}; // 'loại|khóa' -> tệp đầu tiên khai
  void once(String kind, String key, String path, String what) {
    final first = firstFile['$kind|$key'];
    if (first == null) {
      firstFile['$kind|$key'] = path;
    } else {
      errors.add('$path: $what (đã có ở $first)');
    }
  }

  void check(File f, String name) {
    try {
      final node = _load(f);
      for (final e in schema.validate(node, schemas[name]!)) {
        errors.add('${f.path}: $e');
      }
      if (node is! YamlMap) return;
      if (name == 'source') {
        final list = node['sources'];
        for (final s in list is YamlList ? list : const []) {
          if (s is! YamlMap) continue;
          final (id, title, publisher) = (s['id'], s['title'], s['publisher']);
          if (id is String) {
            once('id nguồn', id, f.path, 'Trùng id nguồn "$id"');
          }
          if (title is String && publisher is String) {
            once(
              'nguồn',
              _sourceKey(title, publisher),
              f.path,
              'Nguồn khai hai lần: "$title", ghi lần xuất bản vào title',
            );
          }
        }
      } else if (node['id'] case final String id) {
        final kind = name == 'card' ? 'thẻ' : 'mẫu';
        once(kind, id, f.path, 'Trùng id $kind "$id"');
      }
      final body = node['body'];
      if (name == 'ritual' && body is String) {
        for (final e in _slotProblems(body)) {
          errors.add('${f.path}: $e');
        }
      }
    } on _ContentError catch (e) {
      errors.add(e.message);
    }
  }

  for (final f in _yamlFiles(p.join(contentDir, 'cards'), recursive: true)) {
    check(f, 'card');
  }
  for (final f in [
    File(p.join(contentDir, 'sources.yaml')),
    ..._yamlFiles(p.join(contentDir, 'sources')),
  ].where((f) => f.existsSync())) {
    check(f, 'source');
  }
  for (final f in _yamlFiles(p.join(contentDir, 'rituals'))) {
    check(f, 'ritual');
  }

  final rf = File(p.join(contentDir, 'refusal_terms.yaml'));
  if (rf.existsSync()) {
    try {
      final root = _load(rf);
      if (root is! YamlMap) {
        errors.add('${rf.path}: gốc phải là mapping loại -> danh sách cụm từ');
      } else {
        for (final e in root.entries) {
          final v = e.value;
          if (v is YamlList && v.every((t) => t is String)) {
            refusal['${e.key}'] = [...v.cast<String>()];
          } else {
            errors.add('${rf.path}: ${e.key}: phải là danh sách chuỗi');
          }
        }
      }
    } on _ContentError catch (e) {
      errors.add(e.message);
    }
  }
  return errors;
}

YamlMap _map(Object? node, String what) =>
    node is YamlMap ? node : throw _ContentError('$what phải là một mapping');

String _req(YamlMap m, String key, String what) {
  final v = m[key];
  if (v is! String || v.isEmpty)
    throw _ContentError('$what thiếu trường "$key"');
  return v;
}

String? _opt(YamlMap m, String key) =>
    m[key] is String ? m[key] as String : null;

SourceTier _tier(Object? v, String what) => switch (v) {
  'A' => SourceTier.a,
  'B' => SourceTier.b,
  'C' => SourceTier.c,
  'D' => SourceTier.d,
  _ => throw _ContentError('$what: tier phải là A, B, C hoặc D'),
};

String _slug(String s) =>
    TextNormalizer.plain(s)
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');

String _sourceKey(String title, String publisher) =>
    '${TextNormalizer.plain(title)}|${TextNormalizer.plain(publisher)}';

/// Danh mục nguồn khóa theo (title, publisher), [byId] gom mọi nguồn đã gặp, [errors] gom lỗi nội dung.
final class _Ctx {
  _Ctx(this.catalog) : byId = {for (final s in catalog.values) s.id: s};

  final Map<String, Source> catalog;
  final Map<String, Source> byId;
  final errors = <String>[];
}

Source _source(YamlMap m, String id, String what) => Source(
  id: id,
  tier: _tier(m['tier'], what),
  title: _req(m, 'title', what),
  publisher: _req(m, 'publisher', what),
  year: m['year'] is int ? m['year'] as int : null,
);

/// Nguồn của thẻ hay mẫu tại [where] ("tệp: sources[i]"). Trùng (title, publisher) với danh mục thì dùng
/// đúng nguồn danh mục, bậc hoặc năm khai khác là lỗi. Nguồn ngoài danh mục mà cùng id khác nội dung là lỗi.
Citation _citation(YamlMap sm, _Ctx c, String where) {
  final title = _req(sm, 'title', where);
  final publisher = _req(sm, 'publisher', where);
  final locator = _req(sm, 'locator', where);
  final known = c.catalog[_sourceKey(title, publisher)];
  if (known != null) {
    final tier = _tier(sm['tier'], where);
    if (tier != known.tier) {
      c.errors.add(
        '$where.tier: khai ${tier.name.toUpperCase()}, '
        'danh mục ghi ${known.tier.name.toUpperCase()}',
      );
    }
    final year = sm['year'];
    if (year != null && year != known.year) {
      c.errors.add(
        '$where.year: khai $year, danh mục ghi ${known.year ?? 'không có năm'}',
      );
    }
    return Citation(source: known, locator: locator);
  }
  final s = _source(sm, _slug('$title $publisher ${sm['year'] ?? ''}'), where);
  final old = c.byId.putIfAbsent(s.id, () => s);
  if (old != s) {
    c.errors.add(
      '$where: Trùng id nguồn "${s.id}" với nguồn khác '
      '(${old.title}, ${old.publisher}, bậc ${old.tier.name.toUpperCase()}); '
      'thêm nguồn vào sources.yaml với id riêng',
    );
  }
  return Citation(source: s, locator: locator);
}

/// Danh mục nguồn: sources.yaml + sources/*.yaml, khóa theo (title, publisher).
Map<String, Source> _loadCatalog(String contentDir) {
  final files = [
    File(p.join(contentDir, 'sources.yaml')),
    ..._yamlFiles(p.join(contentDir, 'sources')),
  ].where((f) => f.existsSync());
  final out = <String, Source>{};
  for (final f in files) {
    final root = _load(f);
    if (root == null) continue;
    final list = _map(root, f.path)['sources'];
    if (list == null) continue;
    for (final e in list as YamlList) {
      final m = _map(e, 'nguồn trong ${f.path}');
      final s = _source(
        m,
        _req(m, 'id', 'nguồn trong ${f.path}'),
        'nguồn ${m['id']}',
      );
      out[_sourceKey(s.title, s.publisher)] = s;
    }
  }
  return out;
}

SolarDate _date(Object? v, String what) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch('$v');
  if (m == null) throw _ContentError('$what: ngày phải dạng YYYY-MM-DD');
  return SolarDate(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
}

List<Card> _loadCards(String contentDir, _Ctx ctx) {
  final cards = <Card>[];
  for (final f in _yamlFiles(p.join(contentDir, 'cards'), recursive: true)) {
    final what = 'thẻ ${f.path}';
    final m = _map(_load(f), what);
    final id = _req(m, 'id', what);
    final citations = <Citation>[
      for (final (i, e) in (m['sources'] as YamlList? ?? YamlList()).indexed)
        _citation(_map(e, 'nguồn của thẻ $id'), ctx, '${f.path}: sources[$i]'),
    ];
    cards.add(
      Card(
        id: id,
        topic: _req(m, 'topic', what),
        title: _req(m, 'title', what),
        answer: _req(m, 'answer', what),
        author: _req(m, 'author', what),
        reviewedBy: _opt(m, 'reviewed_by'),
        citations: citations,
        sampleQuestions: [
          for (final q in (m['sample_questions'] as YamlList? ?? YamlList()))
            '$q',
        ],
        regionalNotes: _opt(m, 'regional_notes'),
        revisions: [
          for (final r in (m['revisions'] as YamlList? ?? YamlList()))
            Revision(
              date: _date(
                _map(r, 'revision của thẻ $id')['date'],
                'revision của thẻ $id',
              ),
              summary: _req(r as YamlMap, 'summary', 'revision của thẻ $id'),
              by: _opt(r, 'by'),
            ),
        ],
      ),
    );
  }
  return cards;
}

/// Mẫu văn khấn đạt schema ritual.schema.json; chỉ trả mẫu không còn TODO ở bất kỳ trường nào,
/// có nguồn bậc A/B, có reviewed_by và reviewed_by khác author. Mẫu bị bỏ được ghi vào [skipped].
List<_Ritual> _loadRituals(String contentDir, _Ctx ctx, List<String> skipped) {
  final out = <_Ritual>[];
  for (final f in _yamlFiles(p.join(contentDir, 'rituals'))) {
    final m = _map(_load(f), 'mẫu văn khấn ${p.basename(f.path)}');
    final sources = m['sources'] as YamlList;
    final todo = RegExp(r'\bTODO\b');
    final hasTodo = [
      m['title'],
      m['occasion'],
      m['body'],
      m['author'],
      m['reviewed_by'],
      for (final s in sources) ...(s as YamlMap).values,
    ].any((v) => todo.hasMatch('$v'));
    if (hasTodo) {
      skipped.add('mẫu ${m['id']}: còn TODO');
      continue;
    }
    final citations = [
      for (final (i, e) in sources.indexed)
        _citation(e as YamlMap, ctx, '${f.path}: sources[$i]'),
    ];
    if (!citations.any(
      (c) => c.source.tier == SourceTier.a || c.source.tier == SourceTier.b,
    )) {
      skipped.add('mẫu ${m['id']}: thiếu nguồn bậc A/B');
    } else if ((m['reviewed_by'] ?? '').toString().trim().isEmpty) {
      skipped.add('mẫu ${m['id']}: chưa có người duyệt');
    } else if (PublishGate.samePerson(
      '${m['reviewed_by']}',
      '${m['author']}',
    )) {
      skipped.add('mẫu ${m['id']}: người duyệt trùng người soạn');
    } else {
      out.add((m: m, citations: citations));
    }
  }
  return out;
}

typedef _Ritual = ({YamlMap m, List<Citation> citations});

void _writeDb(
  String outPath,
  List<Card> cards,
  List<_Ritual> rituals,
  Map<String, List<String>> refusal,
  Map<String, Source> catalog,
  DateTime builtAt,
  String version,
) {
  // Ghi vào tệp tạm rồi đổi tên: lỗi giữa chừng không phá content.db cũ.
  final tmpPath = '$outPath.tmp';
  final tmp = File(tmpPath);
  File(outPath).parent.createSync(recursive: true);
  if (tmp.existsSync()) tmp.deleteSync();
  final db = sqlite3.open(tmpPath);
  final stmts = <PreparedStatement>[];
  var ok = false;
  try {
    db.execute('''
      CREATE TABLE card(id TEXT PRIMARY KEY, topic TEXT NOT NULL, title TEXT NOT NULL, answer TEXT NOT NULL,
        author TEXT NOT NULL, reviewed_by TEXT, regional_notes TEXT);
      CREATE TABLE source(id TEXT PRIMARY KEY, tier TEXT NOT NULL, title TEXT NOT NULL, publisher TEXT NOT NULL, year INTEGER);
      CREATE TABLE citation(card_id TEXT NOT NULL REFERENCES card(id), source_id TEXT NOT NULL REFERENCES source(id),
        locator TEXT NOT NULL, PRIMARY KEY(card_id, source_id, locator));
      CREATE TABLE sample_question(card_id TEXT NOT NULL REFERENCES card(id), position INTEGER NOT NULL,
        text TEXT NOT NULL, PRIMARY KEY(card_id, position));
      CREATE TABLE revision(card_id TEXT NOT NULL REFERENCES card(id), date TEXT NOT NULL, summary TEXT NOT NULL, by TEXT);
      CREATE TABLE ritual_template(id TEXT PRIMARY KEY, title TEXT NOT NULL, occasion TEXT NOT NULL, body TEXT NOT NULL,
        author TEXT NOT NULL, reviewed_by TEXT);
      CREATE TABLE ritual_citation(ritual_id TEXT NOT NULL REFERENCES ritual_template(id),
        source_id TEXT NOT NULL REFERENCES source(id), locator TEXT NOT NULL, PRIMARY KEY(ritual_id, source_id, locator));
      CREATE TABLE refusal_term(category TEXT NOT NULL, term TEXT NOT NULL, PRIMARY KEY(category, term));
      CREATE VIRTUAL TABLE card_fts USING fts5(q_accented, q_plain, card_id UNINDEXED);
      CREATE TABLE content_meta(content_version TEXT NOT NULL, built_at TEXT NOT NULL);
    ''');
    db.execute('BEGIN');
    PreparedStatement prep(String sql) {
      final s = db.prepare(sql);
      stmts.add(s);
      return s;
    }

    final addSource = prep(
      'INSERT OR IGNORE INTO source VALUES (?, ?, ?, ?, ?)',
    );
    final addCard = prep('INSERT INTO card VALUES (?, ?, ?, ?, ?, ?, ?)');
    final addCite = prep('INSERT OR IGNORE INTO citation VALUES (?, ?, ?)');
    final addQ = prep('INSERT INTO sample_question VALUES (?, ?, ?)');
    final addFts = prep(
      'INSERT INTO card_fts(q_accented, q_plain, card_id) VALUES (?, ?, ?)',
    );
    final addRev = prep('INSERT INTO revision VALUES (?, ?, ?, ?)');

    void putSource(Source s) => addSource.execute([
      s.id,
      s.tier.name.toUpperCase(),
      s.title,
      s.publisher,
      s.year,
    ]);

    catalog.values.forEach(putSource);
    for (final c in cards) {
      addCard.execute([
        c.id,
        c.topic,
        c.title,
        c.answer,
        c.author,
        c.reviewedBy,
        c.regionalNotes,
      ]);
      for (final ci in c.citations) {
        putSource(ci.source);
        addCite.execute([c.id, ci.source.id, ci.locator]);
      }
      addFts.execute([c.title, TextNormalizer.plain(c.title), c.id]);
      for (var i = 0; i < c.sampleQuestions.length; i++) {
        final q = c.sampleQuestions[i];
        addQ.execute([c.id, i, q]);
        addFts.execute([q, TextNormalizer.plain(q), c.id]);
      }
      for (final r in c.revisions) {
        addRev.execute([c.id, r.date.toString(), r.summary, r.by]);
      }
    }
    for (final (:m, :citations) in rituals) {
      db.execute('INSERT INTO ritual_template VALUES (?, ?, ?, ?, ?, ?)', [
        m['id'],
        m['title'],
        m['occasion'],
        m['body'],
        m['author'],
        m['reviewed_by'],
      ]);
      for (final ci in citations) {
        putSource(ci.source);
        db.execute('INSERT OR IGNORE INTO ritual_citation VALUES (?, ?, ?)', [
          m['id'],
          ci.source.id,
          ci.locator,
        ]);
      }
    }
    for (final e in refusal.entries) {
      for (final t in e.value) {
        db.execute('INSERT OR IGNORE INTO refusal_term VALUES (?, ?)', [
          e.key,
          t,
        ]);
      }
    }
    db.execute('INSERT INTO content_meta VALUES (?, ?)', [
      version,
      builtAt.toIso8601String(),
    ]);
    db.execute('COMMIT');
    ok = true;
  } finally {
    for (final s in stmts) {
      s.close();
    }
    db.close();
    if (ok) {
      tmp.renameSync(outPath);
    } else if (tmp.existsSync()) {
      tmp.deleteSync();
    }
  }
}
