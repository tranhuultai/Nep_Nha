// ignore_for_file: depend_on_referenced_packages
// sqlite3 đến qua drift (pubspec thuộc TV2); fixture dựng content.db đúng DDL
// của bản dựng sau story 6.1. Dùng lại ở story 7.3. Toàn bộ chữ là chữ giả.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:sqlite3/sqlite3.dart';

class FxSource {
  const FxSource(this.id, this.tier, this.title, this.publisher, this.year);
  final String id;
  final String tier;
  final String title;
  final String publisher;
  final int? year;
}

class FxRevision {
  const FxRevision(this.date, this.summary, [this.by]);
  final String date; // YYYY-MM-DD
  final String summary;
  final String? by;
}

class FxCard {
  const FxCard({
    required this.id,
    required this.topic,
    required this.title,
    this.answer = 'Câu trả lời thử',
    this.questions = const [],
    this.citations = const [('src-a', 'Mục 1')],
    this.regional,
    this.revisions = const [],
    this.author = 'Tác giả thử',
    this.reviewedBy = 'Người duyệt thử',
  });
  final String id;
  final String topic;
  final String title;
  final String answer;
  final List<String> questions;
  final List<(String sourceId, String locator)> citations;
  final String? regional;
  final List<FxRevision> revisions;
  final String author;
  final String? reviewedBy;
}

class FxRitual {
  const FxRitual({
    required this.id,
    required this.title,
    this.occasion = 'Dịp thử',
    this.body = 'Nội dung mẫu thử {{danh_xung}}',
    this.citations = const [('src-b', 'Trang 3')],
  });
  final String id;
  final String title;
  final String occasion;
  final String body;
  final List<(String sourceId, String locator)> citations;
}

const fixtureSources = [
  FxSource('src-a', 'A', 'Nguồn thử A', 'Nơi ban hành thử', 2001),
  FxSource('src-b', 'B', 'Nguồn thử B', 'Nhà xuất bản thử', null),
];

const fixtureBoundaryId = 'ranh-gioi-noi-dung';

const fixtureBoundaryCard = FxCard(
  id: fixtureBoundaryId,
  topic: 'tho-cung-to-tien',
  title: 'Thẻ thử ranh giới nội dung',
  answer: 'Câu trả lời ranh giới thử',
  questions: ['Thẻ ranh giới thử'],
);

/// 6 chủ đề, mỗi chủ đề >= 1 thẻ; ban-tho có 2 thẻ; kèm thẻ ranh giới (chủ đề thờ cúng).
const fixtureCards = [
  FxCard(
    id: 'card-tho-1',
    topic: 'tho-cung-to-tien',
    title: 'Thẻ thử thờ cúng',
    questions: ['Thờ cúng thử là gì?'],
  ),
  FxCard(
    id: 'card-van-khan-1',
    topic: 'van-khan',
    title: 'Thẻ thử văn khấn',
    questions: ['Văn khấn thử đọc khi nào?'],
    citations: [('src-b', 'Trang 12')],
  ),
  FxCard(
    id: 'card-xung-ho-1',
    topic: 'xung-ho',
    title: 'Thẻ thử xưng hô',
    questions: ['Xưng hô thử với bác thế nào?'],
  ),
  FxCard(
    id: 'card-le-vat-1',
    topic: 'le-vat',
    title: 'Thẻ thử lễ vật',
    questions: ['Lễ vật thử gồm gì?'],
  ),
  FxCard(
    id: 'card-ban-tho-1',
    topic: 'ban-tho',
    title: 'Thẻ thử bàn thờ một',
    answer: 'Trả lời thử số 1',
    questions: ['Bàn thờ thử đặt ở đâu?'],
    citations: [('src-a', 'Điều 5'), ('src-b', 'Trang 7')],
    regional: 'Ghi chú vùng thử',
    revisions: [FxRevision('2026-01-15', 'Sửa thử', 'Người thử')],
  ),
  FxCard(
    id: 'card-ban-tho-2',
    topic: 'ban-tho',
    title: 'Thẻ thử bàn thờ hai',
    questions: ['Hướng đặt thử cho gia đình nhỏ?'],
  ),
  FxCard(
    id: 'card-le-tet-1',
    topic: 'le-tet',
    title: 'Thẻ thử lễ tết',
    questions: ['Lễ tết thử vào ngày nào?'],
  ),
  fixtureBoundaryCard,
];

/// Thứ tự theo tiêu đề của [fixtureCards] (so sánh nhị phân).
const fixtureIdsByTitle = [
  'card-ban-tho-2',
  'card-ban-tho-1',
  'card-le-tet-1',
  'card-le-vat-1',
  fixtureBoundaryId,
  'card-tho-1',
  'card-van-khan-1',
  'card-xung-ho-1',
];

const fixtureRefusalTerms = ['giải hạn', 'xem ngày'];

const _ddl = '''
CREATE TABLE card(id TEXT PRIMARY KEY, topic TEXT NOT NULL, title TEXT NOT NULL,
  answer TEXT NOT NULL, author TEXT NOT NULL, reviewed_by TEXT, regional_notes TEXT);
CREATE TABLE source(id TEXT PRIMARY KEY, tier TEXT NOT NULL, title TEXT NOT NULL,
  publisher TEXT NOT NULL, year INTEGER);
CREATE TABLE citation(card_id TEXT NOT NULL, source_id TEXT NOT NULL, locator TEXT NOT NULL);
CREATE TABLE sample_question(card_id TEXT NOT NULL, position INTEGER NOT NULL, text TEXT NOT NULL);
CREATE TABLE revision(card_id TEXT NOT NULL, date TEXT NOT NULL, summary TEXT NOT NULL, by TEXT);
CREATE TABLE ritual_template(id TEXT PRIMARY KEY, title TEXT NOT NULL, occasion TEXT NOT NULL,
  body TEXT NOT NULL, author TEXT NOT NULL, reviewed_by TEXT);
CREATE VIRTUAL TABLE card_fts USING fts5(q_accented, q_plain, card_id UNINDEXED);
CREATE TABLE content_meta(content_version TEXT NOT NULL, built_at TEXT NOT NULL);
CREATE TABLE refusal_term(category TEXT NOT NULL, term TEXT NOT NULL, PRIMARY KEY(category, term));
CREATE TABLE ritual_citation(
  ritual_id TEXT NOT NULL REFERENCES ritual_template(id),
  source_id TEXT NOT NULL REFERENCES source(id),
  locator TEXT NOT NULL,
  PRIMARY KEY(ritual_id, source_id, locator));
''';

/// Ghi toàn bộ schema + dữ liệu vào [db] (rỗng).
void populateContentDb(
  Database db, {
  String version = 'v1',
  List<FxSource> sources = fixtureSources,
  List<FxCard> cards = fixtureCards,
  List<String> refusalTerms = fixtureRefusalTerms,
  List<FxRitual> rituals = const [],
}) {
  db.execute(_ddl);
  db.execute('INSERT INTO content_meta VALUES (?, ?)', [version, '2026-11-30']);
  for (final s in sources) {
    db.execute('INSERT INTO source VALUES (?,?,?,?,?)', [
      s.id,
      s.tier,
      s.title,
      s.publisher,
      s.year,
    ]);
  }
  void fts(String text, String cardId) => db.execute(
    'INSERT INTO card_fts(q_accented, q_plain, card_id) VALUES (?,?,?)',
    [text, TextNormalizer.plain(text), cardId],
  );
  for (final c in cards) {
    db.execute(
      'INSERT INTO card(id, topic, title, answer, author, reviewed_by, regional_notes) '
      'VALUES (?,?,?,?,?,?,?)',
      [c.id, c.topic, c.title, c.answer, c.author, c.reviewedBy, c.regional],
    );
    for (final (sid, loc) in c.citations) {
      db.execute('INSERT INTO citation VALUES (?,?,?)', [c.id, sid, loc]);
    }
    for (var i = 0; i < c.questions.length; i++) {
      db.execute('INSERT INTO sample_question VALUES (?,?,?)', [
        c.id,
        i,
        c.questions[i],
      ]);
      fts(c.questions[i], c.id);
    }
    fts(c.title, c.id);
    for (final r in c.revisions) {
      db.execute('INSERT INTO revision VALUES (?,?,?,?)', [
        c.id,
        r.date,
        r.summary,
        r.by,
      ]);
    }
  }
  for (final t in refusalTerms) {
    db.execute('INSERT INTO refusal_term VALUES (?,?)', ['boi-toan', t]);
  }
  for (final r in rituals) {
    db.execute('INSERT INTO ritual_template VALUES (?,?,?,?,?,?)', [
      r.id,
      r.title,
      r.occasion,
      r.body,
      'Tác giả thử',
      'Người duyệt thử',
    ]);
    for (final (sid, loc) in r.citations) {
      db.execute('INSERT INTO ritual_citation VALUES (?,?,?)', [
        r.id,
        sid,
        loc,
      ]);
    }
  }
}

/// content.db trong bộ nhớ, chưa bọc ContentRepository.
Database buildContentDb({
  String version = 'v1',
  List<FxCard> cards = fixtureCards,
  List<String> refusalTerms = fixtureRefusalTerms,
  List<FxRitual> rituals = const [],
}) {
  final db = sqlite3.openInMemory();
  populateContentDb(
    db,
    version: version,
    cards: cards,
    refusalTerms: refusalTerms,
    rituals: rituals,
  );
  return db;
}

/// Nội dung tệp content.db (dùng làm asset giả hoặc tệp trên máy).
Uint8List contentDbBytes({
  String version = 'v1',
  List<FxCard> cards = fixtureCards,
}) {
  final dir = Directory.systemTemp.createTempSync('cdbfx');
  try {
    final f = File('${dir.path}/c.db');
    final db = sqlite3.open(f.path);
    populateContentDb(db, version: version, cards: cards);
    db.close();
    return f.readAsBytesSync();
  } finally {
    dir.deleteSync(recursive: true);
  }
}

/// AssetBundle giả: chỉ có các khóa đã cho; khóa khác ném lỗi như asset thiếu.
class MapAssetBundle extends CachingAssetBundle {
  MapAssetBundle(this.assets);
  final Map<String, Uint8List> assets;

  @override
  Future<ByteData> load(String key) async {
    final b = assets[key];
    if (b == null) throw FlutterError('Unable to load asset: $key');
    return ByteData.sublistView(b);
  }
}
