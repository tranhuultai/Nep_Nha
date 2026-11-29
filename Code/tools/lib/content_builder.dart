import 'dart:io';

import 'package:nepnha_core/nepnha_core.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';
import 'package:yaml/yaml.dart';

final class BuildReport {
  const BuildReport({required this.publish});

  final PublishReport publish;
}

/// Dựng content.db từ YAML (ADR-010, ADR-017). Chỉ thẻ qua [PublishGate] được ghi vào DB.
/// Không ném exception: mọi lỗi trả [Err] (ADR-006).
Result<BuildReport> buildContentDb({
  required String contentDir,
  required String outPath,
  StringSink? log,
  DateTime? builtAt,
  String? contentVersion,
}) {
  try {
    final dir = Directory(contentDir);
    if (!dir.existsSync())
      return Err(Unknown('Thiếu thư mục nội dung: $contentDir'));

    final catalog = _loadCatalog(contentDir);
    final cards = _loadCards(contentDir, catalog);
    final report = PublishGate.partition(cards);
    final rituals = _loadRituals(contentDir);

    final sink = log;
    if (sink != null && report.rejected.isNotEmpty) {
      sink.writeln('Thẻ bị loại (${report.rejected.length}):');
      for (final r in report.rejected) {
        sink.writeln('  ${r.card.id}: ${r.reasons.map(_reason).join(', ')}');
      }
    }

    final time = (builtAt ?? DateTime.now()).toUtc();
    _writeDb(
      outPath,
      report.published,
      rituals,
      catalog,
      time,
      contentVersion ?? _version(time),
    );
    return Ok(BuildReport(publish: report));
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
  }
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

String _sourceKey(String title, String publisher) => '$title|$publisher';

Source _source(YamlMap m, String id, String what) => Source(
  id: id,
  tier: _tier(m['tier'], what),
  title: _req(m, 'title', what),
  publisher: _req(m, 'publisher', what),
  year: m['year'] is int ? m['year'] as int : null,
);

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

List<Card> _loadCards(String contentDir, Map<String, Source> catalog) {
  final seen = <String>{};
  final cards = <Card>[];
  for (final f in _yamlFiles(p.join(contentDir, 'cards'), recursive: true)) {
    final what = 'thẻ ${f.path}';
    final m = _map(_load(f), what);
    final id = _req(m, 'id', what);
    if (!seen.add(id)) throw _ContentError('Trùng id thẻ: $id');
    final citations = <Citation>[];
    for (final e in (m['sources'] as YamlList? ?? YamlList())) {
      final sm = _map(e, 'nguồn của thẻ $id');
      final title = _req(sm, 'title', 'nguồn của thẻ $id');
      final publisher = _req(sm, 'publisher', 'nguồn của thẻ $id');
      final known = catalog[_sourceKey(title, publisher)];
      final src = _source(
        sm,
        known?.id ?? _slug('$title $publisher ${sm['year'] ?? ''}'),
        'nguồn của thẻ $id',
      );
      citations.add(
        Citation(
          source: src,
          locator: _req(sm, 'locator', 'nguồn của thẻ $id'),
        ),
      );
    }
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

/// Mẫu văn khấn đạt schema ritual.schema.json; chỉ trả mẫu không còn TODO và có nguồn.
List<YamlMap> _loadRituals(String contentDir) {
  const keys = {
    'id', 'title', 'occasion', 'body', 'author', 'reviewed_by', 'sources', //
  };
  final out = <YamlMap>[];
  for (final f in _yamlFiles(p.join(contentDir, 'rituals'))) {
    final what = 'mẫu văn khấn ${p.basename(f.path)}';
    final m = _map(_load(f), what);
    for (final k in m.keys) {
      if (!keys.contains(k)) throw _ContentError('$what: thừa khóa "$k"');
    }
    for (final k in ['id', 'title', 'occasion', 'author']) {
      _req(m, k, what);
    }
    if (m['body'] is! String) throw _ContentError('$what thiếu trường "body"');
    if (m.containsKey('reviewed_by') && m['reviewed_by'] is! String) {
      throw _ContentError('$what: reviewed_by phải là chuỗi');
    }
    final sources = m['sources'];
    if (sources is! YamlList) throw _ContentError('$what thiếu "sources"');
    for (final e in sources) {
      final sm = _map(e, 'nguồn của $what');
      for (final k in sm.keys) {
        if (!{'tier', 'title', 'publisher', 'year', 'locator'}.contains(k)) {
          throw _ContentError('$what: nguồn thừa khóa "$k"');
        }
      }
      _tier(sm['tier'], what);
      for (final k in ['title', 'publisher', 'locator']) {
        _req(sm, k, 'nguồn của $what');
      }
      if (sm.containsKey('year') && sm['year'] is! int) {
        throw _ContentError('$what: year phải là số nguyên');
      }
    }
    final todo = [
      'title',
      'occasion',
      'body',
    ].any((k) => (m[k] as String).contains('TODO('));
    if (!todo && sources.isNotEmpty) out.add(m);
  }
  return out;
}

void _writeDb(
  String outPath,
  List<Card> cards,
  List<YamlMap> rituals,
  Map<String, Source> catalog,
  DateTime builtAt,
  String version,
) {
  final out = File(outPath);
  out.parent.createSync(recursive: true);
  if (out.existsSync()) out.deleteSync();
  final db = sqlite3.open(outPath);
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
      CREATE VIRTUAL TABLE card_fts USING fts5(q_accented, q_plain, card_id UNINDEXED);
      CREATE TABLE content_meta(content_version TEXT NOT NULL, built_at TEXT NOT NULL);
    ''');
    db.execute('BEGIN');
    final addSource = db.prepare(
      'INSERT OR IGNORE INTO source VALUES (?, ?, ?, ?, ?)',
    );
    final addCard = db.prepare('INSERT INTO card VALUES (?, ?, ?, ?, ?, ?, ?)');
    final addCite = db.prepare(
      'INSERT OR IGNORE INTO citation VALUES (?, ?, ?)',
    );
    final addQ = db.prepare('INSERT INTO sample_question VALUES (?, ?, ?)');
    final addFts = db.prepare(
      'INSERT INTO card_fts(q_accented, q_plain, card_id) VALUES (?, ?, ?)',
    );
    final addRev = db.prepare('INSERT INTO revision VALUES (?, ?, ?, ?)');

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
      for (var i = 0; i < c.sampleQuestions.length; i++) {
        final q = c.sampleQuestions[i];
        addQ.execute([c.id, i, q]);
        addFts.execute([q, TextNormalizer.plain(q), c.id]);
      }
      for (final r in c.revisions) {
        addRev.execute([c.id, r.date.toString(), r.summary, r.by]);
      }
    }
    for (final r in rituals) {
      db.execute('INSERT INTO ritual_template VALUES (?, ?, ?, ?, ?, ?)', [
        r['id'],
        r['title'],
        r['occasion'],
        r['body'],
        r['author'],
        r['reviewed_by'],
      ]);
    }
    db.execute('INSERT INTO content_meta VALUES (?, ?)', [
      version,
      builtAt.toIso8601String(),
    ]);
    db.execute('COMMIT');
    for (final s in [addSource, addCard, addCite, addQ, addFts, addRev]) {
      s.close();
    }
  } finally {
    db.close();
  }
}
