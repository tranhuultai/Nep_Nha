// ignore_for_file: depend_on_referenced_packages
// Story 6.4 · AC#1 "copy từ asset khi content_version đổi". Edge: DB asset mới hơn
// DB trên máy; tệp hỏng; thiếu asset; đường dẫn tiếng Việt. RED: chưa có mã.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/features/customs/data/content_repository.dart';
import 'package:sqlite3/sqlite3.dart';

import 'content_db_fixture.dart';

const _assetKey = 'assets/content.db';

late Directory _root;
late Directory _dir;

MapAssetBundle _bundle(Uint8List? bytes) => MapAssetBundle({_assetKey: ?bytes});

File get _local => File('${_dir.path}/content.db');
File get _tmp => File('${_dir.path}/content.db.new');

String _versionOnDisk() {
  final db = sqlite3.open(_local.path, mode: OpenMode.readOnly);
  try {
    return db.select('SELECT content_version v FROM content_meta').first['v']
        as String;
  } finally {
    db.close();
  }
}

void main() {
  setUp(() {
    // Tên thư mục có chữ Việt và khoảng trắng, như "Tài liệu" của máy thật.
    _root = Directory.systemTemp.createTempSync('nepnha');
    _dir = Directory('${_root.path}/Tài liệu thử')..createSync();
  });
  tearDown(() => _root.deleteSync(recursive: true));

  test(
    'AC#1 chưa có DB trên máy: copy asset ra dir/content.db rồi mở',
    () async {
      final r = await ContentRepository.open(
        bundle: _bundle(contentDbBytes(version: 'v1')),
        dir: _dir,
      );
      addTearDown(r.close);
      expect(_local.existsSync(), isTrue);
      expect(_tmp.existsSync(), isFalse, reason: 'không để lại content.db.new');
      expect(r.contentVersion, 'v1');
      expect(r.browse(), hasLength(fixtureCards.length));
      expect(r.card('card-ban-tho-1').title, 'Thẻ thử bàn thờ một');
    },
  );

  test('AC#1 cùng content_version: giữ tệp trên máy, bỏ tệp mới', () async {
    // Tệp trên máy có thêm bảng dấu để nhận ra nó còn nguyên.
    final local = sqlite3.open(_local.path);
    populateContentDb(local, version: 'v1');
    local.execute('CREATE TABLE marker(x)');
    local.close();
    final r = await ContentRepository.open(
      bundle: _bundle(contentDbBytes(version: 'v1')),
      dir: _dir,
    );
    addTearDown(r.close);
    final raw = sqlite3.open(_local.path, mode: OpenMode.readOnly);
    addTearDown(raw.close);
    expect(
      raw.select("SELECT name FROM sqlite_master WHERE name='marker'"),
      isNotEmpty,
      reason: 'tệp cũ phải còn nguyên khi version trùng',
    );
    expect(_tmp.existsSync(), isFalse);
    expect(r.contentVersion, 'v1');
  });

  test('AC#1 DB asset mới hơn DB trên máy: thay tệp và mở bản mới', () async {
    final old = sqlite3.open(_local.path);
    populateContentDb(old, version: 'v1');
    old.close();
    final r = await ContentRepository.open(
      bundle: _bundle(
        contentDbBytes(version: 'v2', cards: [fixtureBoundaryCard]),
      ),
      dir: _dir,
    );
    addTearDown(r.close);
    expect(r.contentVersion, 'v2');
    expect(r.browse().map((c) => c.id), [fixtureBoundaryId]);
    expect(_tmp.existsSync(), isFalse);
  });

  test(
    'AC#1 tệp trên máy hỏng (không phải SQLite): thay bằng bản asset',
    () async {
      _local.writeAsBytesSync(Uint8List.fromList(List.filled(300, 7)));
      final r = await ContentRepository.open(
        bundle: _bundle(contentDbBytes(version: 'v1')),
        dir: _dir,
      );
      addTearDown(r.close);
      expect(r.contentVersion, 'v1');
      expect(r.browse(), isNotEmpty);
    },
  );

  test('AC#1 tệp trên máy rỗng 0 byte: thay bằng bản asset', () async {
    _local.writeAsBytesSync(Uint8List(0));
    final r = await ContentRepository.open(
      bundle: _bundle(contentDbBytes(version: 'v1')),
      dir: _dir,
    );
    addTearDown(r.close);
    expect(r.browse(), isNotEmpty);
  });

  test('AC#1 asset hỏng: DB đang dùng được trên máy không bị mất', () async {
    final old = sqlite3.open(_local.path);
    populateContentDb(old, version: 'v1');
    old.close();
    final garbage = Uint8List.fromList(List.filled(500, 9));
    ContentRepository? r;
    try {
      r = await ContentRepository.open(bundle: _bundle(garbage), dir: _dir);
      expect(r.contentVersion, 'v1', reason: 'nếu mở được thì phải là bản cũ');
    } catch (_) {
      // Ném lỗi cũng được; điều bắt buộc là tệp cũ còn dùng được.
    } finally {
      r?.close();
    }
    expect(_versionOnDisk(), 'v1');
    expect(_tmp.existsSync(), isFalse, reason: 'dọn tệp tạm');
  });

  test(
    'AC#1 thiếu asset nhưng đã có DB trên máy: vẫn mở bản trên máy',
    () async {
      final old = sqlite3.open(_local.path);
      populateContentDb(old, version: 'v1');
      old.close();
      final r = await ContentRepository.open(bundle: _bundle(null), dir: _dir);
      addTearDown(r.close);
      expect(r.contentVersion, 'v1');
    },
  );

  test(
    'AC#1 thiếu asset và chưa có DB: báo lỗi, không để lại tệp rỗng',
    () async {
      await expectLater(
        ContentRepository.open(bundle: _bundle(null), dir: _dir),
        throwsA(anything),
      );
      expect(_local.existsSync(), isFalse);
    },
  );

  test('AC#1 tra cứu không làm đổi tệp content.db (mở chỉ đọc)', () async {
    final r = await ContentRepository.open(
      bundle: _bundle(contentDbBytes(version: 'v1')),
      dir: _dir,
    );
    final before = _local.readAsBytesSync();
    r.browse(query: 'ban tho');
    r.close();
    expect(_local.readAsBytesSync(), before);
  });
}
