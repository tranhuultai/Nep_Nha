// ignore_for_file: depend_on_referenced_packages
// ContentReader là port đồng bộ nên cần sqlite3 trực tiếp; sqlite3 đến qua drift (pubspec thuộc TV2).
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:path_provider/path_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sqlite3/sqlite3.dart';

part 'content_repository.g.dart';

final _word = RegExp('[a-z0-9]+');

/// Từ đã chuẩn hóa, không trùng, giữ thứ tự.
List<String> _words(String text) =>
    {for (final m in _word.allMatches(TextNormalizer.plain(text))) m[0]!}
        .toList();

/// content.db chỉ đọc (ADR-010, ADR-017).
class ContentRepository implements ContentReader {
  ContentRepository(this._db);

  final Database _db;

  static const _assetKey = 'assets/content.db';

  /// Nạp asset ra [dir]/content.db khi content_version khác (hoặc chưa có/hỏng),
  /// rồi mở chỉ đọc. Tệp đang dùng được không bao giờ bị xóa trước khi có bản thay.
  static Future<ContentRepository> open({
    required AssetBundle bundle,
    required Directory dir,
  }) async {
    final local = File('${dir.path}/content.db');
    final tmp = File('${dir.path}/content.db.new');
    try {
      final data = await bundle.load(_assetKey);
      await dir.create(recursive: true);
      await tmp.writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        flush: true,
      );
      final fresh = _versionOf(tmp);
      if (fresh != null && fresh != _versionOf(local)) {
        await tmp.rename(local.path);
      }
    } catch (_) {
      // Asset thiếu/hỏng hoặc không ghi được: dùng tiếp tệp trên máy nếu có.
    } finally {
      if (tmp.existsSync()) tmp.deleteSync();
    }
    if (_versionOf(local) == null) {
      throw StateError('Không có content.db dùng được trong ${dir.path}');
    }
    return ContentRepository(sqlite3.open(local.path, mode: OpenMode.readOnly));
  }

  static String? _versionOf(File f) {
    if (!f.existsSync()) return null;
    try {
      final db = sqlite3.open(f.path, mode: OpenMode.readOnly);
      try {
        return db
                .select('SELECT content_version v FROM content_meta')
                .first['v']
            as String;
      } finally {
        db.close();
      }
    } catch (_) {
      return null;
    }
  }

  String get contentVersion =>
      _db.select('SELECT content_version v FROM content_meta').first['v']
          as String;

  void close() => _db.close();

  /// Thẻ theo chủ đề, xếp theo tiêu đề. [query] rỗng: mọi thẻ; có từ: mọi từ
  /// phải khớp (AND), từ cuối khớp tiền tố.
  List<Card> browse({String query = '', String? topic}) {
    final words = _words(query);
    final where = <String>[];
    final args = <Object?>[];
    if (topic != null) {
      where.add('topic = ?');
      args.add(topic);
    }
    if (words.isNotEmpty) {
      // Mỗi từ đặt trong ngoặc kép (từ chỉ gồm a-z0-9): ký tự lạ không làm lỗi cú pháp MATCH.
      final match = [
        for (var i = 0; i < words.length; i++)
          'q_plain : "${words[i]}"${i == words.length - 1 ? '*' : ''}',
      ].join(' AND ');
      where.add('id IN (SELECT card_id FROM card_fts WHERE card_fts MATCH ?)');
      args.add(match);
    }
    return _cards(where.isEmpty ? '1' : where.join(' AND '), args);
  }

  @override
  Card card(String id) {
    final r = _cards('id = ?', [id]);
    if (r.isEmpty) throw StateError('Không có thẻ $id');
    return r.first;
  }

  Card? findCard(String id) {
    final r = _cards('id = ?', [id]);
    return r.isEmpty ? null : r.first;
  }

  @override
  List<FtsHit> search(String plain, String accented, {int limit = 20}) {
    final q = _words(plain);
    if (q.isEmpty) return const [];
    final match = [for (final w in q) 'q_plain : "$w"'].join(' OR ');
    final best = <String, FtsHit>{};
    for (final row in _db.select(
      'SELECT card_id, q_accented, q_plain FROM card_fts WHERE card_fts MATCH ?',
      [match],
    )) {
      final c = _words(row['q_plain'] as String);
      final common = c.where(q.contains).length;
      final score = 2 * common / (q.length + c.length);
      final id = row['card_id'] as String;
      if (score > (best[id]?.score ?? -1)) {
        best[id] = FtsHit(
          cardId: id,
          question: row['q_accented'] as String,
          score: score,
        );
      }
    }
    final hits = best.values.toList()
      ..sort((a, b) {
        final s = b.score.compareTo(a.score);
        return s != 0 ? s : a.cardId.compareTo(b.cardId);
      });
    return hits.take(limit).toList();
  }

  List<String> refusalTerms() => [
    for (final r in _db.select('SELECT term FROM refusal_term'))
      r['term'] as String,
  ];

  List<RitualTemplate> ritualTemplates() {
    final citations = <String, List<Citation>>{};
    for (final r in _db.select(
      'SELECT ritual_id, locator, s.* FROM ritual_citation rc '
      'JOIN source s ON s.id = rc.source_id ORDER BY rc.rowid',
    )) {
      citations
          .putIfAbsent(r['ritual_id'] as String, () => [])
          .add(Citation(source: _source(r), locator: r['locator'] as String));
    }
    return [
      for (final r in _db.select(
        'SELECT * FROM ritual_template ORDER BY title',
      ))
        RitualTemplate(
          id: r['id'] as String,
          title: r['title'] as String,
          occasion: r['occasion'] as String,
          body: r['body'] as String,
          citations: citations[r['id']] ?? const [],
          author: r['author'] as String,
          reviewedBy: r['reviewed_by'] as String?,
        ),
    ];
  }

  Source _source(Row r) => Source(
    id: r['id'] as String,
    tier: SourceTier.values.byName((r['tier'] as String).toLowerCase()),
    title: r['title'] as String,
    publisher: r['publisher'] as String,
    year: r['year'] as int?,
  );

  /// Nạp thẻ khớp [where] (điều kiện trên bảng card) cùng dữ liệu con bằng 4 truy vấn.
  List<Card> _cards(String where, List<Object?> args) {
    final ids = '(SELECT id FROM card WHERE $where)';
    final citations = <String, List<Citation>>{};
    for (final r in _db.select(
      'SELECT card_id, locator, s.* FROM citation c JOIN source s ON s.id = c.source_id '
      'WHERE card_id IN $ids ORDER BY c.rowid',
      args,
    )) {
      citations
          .putIfAbsent(r['card_id'] as String, () => [])
          .add(Citation(source: _source(r), locator: r['locator'] as String));
    }
    final questions = <String, List<String>>{};
    for (final r in _db.select(
      'SELECT card_id, text FROM sample_question WHERE card_id IN $ids ORDER BY position',
      args,
    )) {
      questions
          .putIfAbsent(r['card_id'] as String, () => [])
          .add(r['text'] as String);
    }
    final revisions = <String, List<Revision>>{};
    for (final r in _db.select(
      'SELECT card_id, date, summary, by FROM revision WHERE card_id IN $ids ORDER BY date',
      args,
    )) {
      final d = (r['date'] as String).split('-').map(int.parse).toList();
      revisions
          .putIfAbsent(r['card_id'] as String, () => [])
          .add(
            Revision(
              date: SolarDate(d[0], d[1], d[2]),
              summary: r['summary'] as String,
              by: r['by'] as String?,
            ),
          );
    }
    return [
      for (final r in _db.select(
        'SELECT * FROM card WHERE $where ORDER BY title',
        args,
      ))
        Card(
          id: r['id'] as String,
          topic: r['topic'] as String,
          title: r['title'] as String,
          answer: r['answer'] as String,
          author: r['author'] as String,
          reviewedBy: r['reviewed_by'] as String?,
          citations: citations[r['id']] ?? const [],
          sampleQuestions: questions[r['id']] ?? const [],
          regionalNotes: r['regional_notes'] as String?,
          revisions: revisions[r['id']] ?? const [],
        ),
    ];
  }
}

@Riverpod(keepAlive: true)
Future<ContentRepository> contentReader(Ref ref) async {
  final dir = await getApplicationSupportDirectory();
  final repo = await ContentRepository.open(bundle: rootBundle, dir: dir);
  ref.onDispose(repo.close);
  return repo;
}
