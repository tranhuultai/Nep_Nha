// Story 1.3 · CP2-D (RED) · AC#4 · FileMediaStorage: kho ảnh/ghi âm trên đĩa.
//
// Nguồn: TV2-CP2-PREP.md §3 (CP2-D), PKG-D1-CP2-drift-plan.md (D-16a, Q3), ADR-003, hợp đồng
// `domain/repositories/media_storage.dart`, luật `domain/services/media_path_rules.dart`, và hành vi
// chuẩn của `InMemoryMediaStorage` (parity: cùng điều kiện lỗi → cùng `Err(Unknown)`).
//
// API mà tv2-data-backend PHẢI cung cấp (QA chốt chữ ký):
//
//   lib/infrastructure/storage/file_media_storage.dart   (dart:io + package:uuid được phép ở Infrastructure)
//     final class FileMediaStorage implements MediaStorage {
//       /// [root] là thư mục gốc dữ liệu của app (app dùng getApplicationSupportDirectory(); test truyền
//       /// thư mục tạm). Tệp nằm ở `<root>/media/<uuid v4>.<ext>`; CTOR KHÔNG làm IO (không ném).
//       /// `<root>/media` (và [root] nếu chưa có) được tạo đệ quy khi ghi lần đầu.
//       FileMediaStorage(Directory root);
//       final Directory root;
//     }
//   Hợp đồng bổ sung (QA chốt, ngoài hợp đồng MediaStorage):
//     - Chỉ đường dẫn dạng `media/...` ra/vào (DB không bao giờ chứa đường dẫn tuyệt đối/gốc máy).
//       Mọi path vào qua `isValidMediaPath`; path xấu không bao giờ chạm đĩa.
//     - saveBytes: ghi nguyên tử (không để tệp tạm/dở dang trong `<root>/media` khi xong hoặc lỗi);
//       extension theo `^[A-Za-z0-9]{1,10}$` như bản in-memory.
//     - importFile: đọc tệp thật; suy phần mở rộng từ tên cuối (tách theo `/` và `\`), không có/đầu chấm → `bin`;
//       nguồn không tồn tại/là thư mục/rỗng → Err(Unknown); không xóa/đổi tệp nguồn.
//     - absolutePath: không cần tồn tại; trả đường dẫn tuyệt đối dưới `<root>/media`.
//     - exists: chỉ TỆP (thư mục trùng tên → false). delete: tệp không có → Ok; path là THƯ MỤC → Err(Unknown)
//       và không xóa gì (đây cũng là cách test mô phỏng lỗi xóa mà không cần quyền hệ thống).
//     - Mọi IO lỗi → Err(Unknown(e)); không ném ra ngoài (ADR-006).
//
// RED hợp lệ: `file_media_storage.dart` chưa tồn tại → lỗi biên dịch uri_does_not_exist.
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart' show NativeDatabase;
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/data/models/family_change_set.dart';
import 'package:nepnha/data/models/family_state.dart';
import 'package:nepnha/data/repositories/store_person_repository.dart';
import 'package:nepnha/data/stores/in_memory_family_store.dart';
import 'package:nepnha/data/stores/persistent_family_store.dart';
import 'package:nepnha/domain/entities/media_cleanup_incomplete.dart';
import 'package:nepnha/domain/repositories/media_storage.dart';
import 'package:nepnha/domain/services/media_path_rules.dart';
import 'package:nepnha/infrastructure/database/family_dao.dart';
import 'package:nepnha/infrastructure/database/family_database.dart';
import 'package:nepnha/infrastructure/storage/file_media_storage.dart';
import 'package:nepnha/infrastructure/storage/in_memory_media_storage.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

import '../../data/data_test_helpers.dart';

final _sep = Platform.pathSeparator;

final _uuidV4Path = RegExp(
  r'^media/[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}\.[A-Za-z0-9]{1,10}$',
);

String _okPath(Result<String> r) {
  expect(r, isA<Ok<String>>(), reason: 'mong đợi Ok, nhận $r');
  return (r as Ok<String>).value;
}

/// Hai đường dẫn cùng một vị trí (bỏ qua khác biệt `/` và `\`).
bool _samePlace(String a, String b) => File(a).absolute.uri == File(b).absolute.uri;

void main() {
  late Directory tmp;
  late Directory root;
  late FileMediaStorage storage;

  Directory mediaDir() => Directory('${root.path}${_sep}media');
  File fileOf(String relative) => File('${root.path}$_sep${relative.replaceAll('/', _sep)}');

  /// Tên các tệp trực tiếp trong `<root>/media` (rỗng nếu thư mục chưa có), đã sắp xếp.
  List<String> mediaNames() {
    final d = mediaDir();
    if (!d.existsSync()) return const [];
    return [for (final e in d.listSync()) e.uri.pathSegments.where((s) => s.isNotEmpty).last]..sort();
  }

  /// Mọi tệp (đệ quy) dưới [tmp], dạng đường dẫn tương đối `/` — để chứng minh không ghi ngoài `<root>/media`.
  List<String> everythingUnderTmp() => [
    for (final e in tmp.listSync(recursive: true))
      if (e is File) e.path.substring(tmp.path.length + 1).replaceAll(_sep, '/'),
  ]..sort();

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('Nếp Nhà tệp ');
    root = await Directory('${tmp.path}${_sep}Dữ liệu ứng dụng').create();
    storage = FileMediaStorage(root);
  });
  tearDown(() async {
    try {
      await tmp.delete(recursive: true);
    } on FileSystemException {
      // Windows có thể còn giữ tệp một lúc; thư mục tạm sẽ được dọn sau.
    }
  });

  group('AC#4 saveBytes: vị trí trên đĩa và đường dẫn trả về', () {
    test('AC#4 FileMediaStorage là một MediaStorage của Domain và giữ gốc tiêm vào', () {
      final MediaStorage asDomain = storage;

      expect(asDomain, isA<FileMediaStorage>());
      expect(storage.root.path, root.path);
    });

    test('AC#4 saveBytes → Ok media/<uuid v4>.<ext>, tệp thật ở <root>/media/<tên> với đúng nội dung, '
        'không có tệp nào khác', () async {
      final bytes = [1, 2, 3, 250, 0, 255];

      final path = _okPath(await storage.saveBytes(bytes, extension: 'm4a'));

      expect(path, matches(_uuidV4Path));
      expect(path, startsWith(mediaPrefix));
      expect(isValidMediaPath(path), isTrue);
      expect(await fileOf(path).readAsBytes(), equals(bytes));
      expect(everythingUnderTmp(), equals(['Dữ liệu ứng dụng/$path']));
    });

    test('AC#4 đường dẫn trả về chỉ là media/...: không chứa gốc máy, ổ đĩa hay dấu \\ (DB không lộ đường dẫn tuyệt đối)',
        () async {
      final path = _okPath(await storage.saveBytes([1], extension: 'jpg'));

      expect(path, isNot(contains(root.path)));
      expect(path, isNot(contains(tmp.path)));
      expect(path, isNot(contains(r'\')));
      expect(path, isNot(contains(':')));
      expect(path, isNot(startsWith('/')));
    });

    test('AC#4 gốc chưa tồn tại (thư mục lồng, có dấu): saveBytes tạo <root>/media và Ok', () async {
      final fresh = Directory('${tmp.path}${_sep}chưa có${_sep}Nhà tôi');
      final s = FileMediaStorage(fresh);
      expect(fresh.existsSync(), isFalse, reason: 'ctor không làm IO');

      final path = _okPath(await s.saveBytes([9, 8], extension: 'jpg'));

      expect(await File('${fresh.path}$_sep${path.replaceAll('/', _sep)}').readAsBytes(), [9, 8]);
    });

    test('AC#4 mảng rỗng vẫn Ok (tệp 0 byte); 1 MiB khứ hồi đúng từng byte', () async {
      final empty = _okPath(await storage.saveBytes(const [], extension: 'bin'));
      final big = Uint8List.fromList([for (var i = 0; i < 1024 * 1024; i++) i % 251]);
      final bigPath = _okPath(await storage.saveBytes(big, extension: 'bin'));

      expect(await fileOf(empty).length(), 0);
      expect(await storage.exists(empty), isTrue);
      expect(await fileOf(bigPath).readAsBytes(), equals(big));
    });

    test('AC#4 phần mở rộng: giữ hoa/thường, biên 1 và 10 ký tự', () async {
      final upper = _okPath(await storage.saveBytes([7, 8], extension: 'JPG'));
      final one = _okPath(await storage.saveBytes([1], extension: 'a'));
      final ten = _okPath(await storage.saveBytes([2], extension: 'abcdefghi0'));

      expect(upper, endsWith('.JPG'));
      expect(one, endsWith('.a'));
      expect(ten, endsWith('.abcdefghi0'));
      expect(mediaNames(), hasLength(3));
    });

    test('AC#4 phần mở rộng không hợp lệ → Err(Unknown) (parity InMemoryMediaStorage) và không tạo tệp nào',
        () async {
      final memory = InMemoryMediaStorage();
      for (final bad in const ['', 'm.4a', '.jpg', '../x', 'a/b', r'a\b', 'abcdefghijk', 'jp g', 'jpg ', 'ảnh', 'jpg\n']) {
        expect(await storage.saveBytes([1], extension: bad), isErrUnknown(), reason: 'extension "$bad"');
        expect(await memory.saveBytes([1], extension: bad), isErrUnknown(), reason: 'parity "$bad"');
      }

      expect(mediaNames(), isEmpty);
    });

    test('AC#4 50 lần saveBytes đồng thời → 50 đường dẫn khác nhau, đều tồn tại, thư mục chỉ có đúng 50 tệp '
        '(không tệp tạm sót lại)', () async {
      final results = await Future.wait([
        for (var i = 0; i < 50; i++) storage.saveBytes([i], extension: 'jpg'),
      ]);
      final paths = results.map(_okPath).toList();

      expect(paths.toSet(), hasLength(50));
      expect(mediaNames(), equals([for (final p in paths) p.substring(mediaPrefix.length)]..sort()));
      for (var i = 0; i < 50; i++) {
        expect(await fileOf(paths[i]).readAsBytes(), [i]);
      }
    });

    test('AC#4 tệp bền qua phiên: instance mới trên cùng gốc thấy tệp; gốc khác thì không', () async {
      final path = _okPath(await storage.saveBytes([1], extension: 'jpg'));

      expect(await FileMediaStorage(root).exists(path), isTrue);
      final other = await Directory('${tmp.path}${_sep}Gốc khác').create();
      expect(await FileMediaStorage(other).exists(path), isFalse);
    });

    test('AC#4 gốc không dùng được (là một tệp) → saveBytes và importFile trả Err(Unknown), không ném', () async {
      final asFile = File('${tmp.path}${_sep}khong-phai-thu-muc');
      await asFile.writeAsString('x');
      final s = FileMediaStorage(Directory(asFile.path));
      final source = File('${tmp.path}${_sep}nguon.jpg')..writeAsBytesSync([1]);

      expect(await s.saveBytes([1], extension: 'jpg'), isErrUnknown());
      expect(await s.importFile(source.path), isErrUnknown());
      expect(await s.exists('media/x.jpg'), isFalse);
    });
  });

  group('AC#4 importFile', () {
    Future<File> source(String relative, List<int> bytes) async {
      final f = File('${tmp.path}$_sep${relative.replaceAll('/', _sep)}');
      await f.parent.create(recursive: true);
      return f.writeAsBytes(bytes);
    }

    test('AC#4 nguồn trong thư mục Windows có dấu + khoảng trắng → Ok media/<uuid>.JPG, nội dung đúng, nguồn còn '
        'nguyên; import lần hai là tệp mới', () async {
      final src = await source('Ảnh gia đình/Thư mục có dấu/ông nội.JPG', [5, 6, 7]);

      final first = _okPath(await storage.importFile(src.path));
      final second = _okPath(await storage.importFile(src.path));

      expect(first, matches(_uuidV4Path));
      expect(first, endsWith('.JPG'));
      expect(second, isNot(first));
      expect(await fileOf(first).readAsBytes(), [5, 6, 7]);
      expect(await src.readAsBytes(), [5, 6, 7]);
      expect(mediaNames(), hasLength(2));
    });

    test('AC#4 importFile suy phần mở rộng từ tên cuối: nhiều dấu chấm, thư mục có dấu chấm',
        () async {
      final a = await source('so.do.gia.pha.tar.gz', [1]);
      final b = await source('dir.d/ghi-am.m4a', [2]);

      expect(_okPath(await storage.importFile(a.path)), endsWith('.gz'));
      expect(_okPath(await storage.importFile(b.path)), endsWith('.m4a'));
    });

    test('AC#4 importFile không có phần mở rộng, hoặc tên bắt đầu bằng dấu chấm → .bin', () async {
      final noExt = await source('khong-duoi', [1]);
      final dot = await source('.an', [2]);

      expect(_okPath(await storage.importFile(noExt.path)), endsWith('.bin'));
      expect(_okPath(await storage.importFile(dot.path)), endsWith('.bin'));
    });

    test('AC#4 importFile phần mở rộng không hợp lệ (quá 10 ký tự, ký tự lạ) → Err(Unknown), kho không đổi',
        () async {
      final long = await source('tep.abcdefghijk', [1]);
      final odd = await source('tep.j-g', [2]);

      expect(await storage.importFile(long.path), isErrUnknown());
      expect(await storage.importFile(odd.path), isErrUnknown());
      expect(mediaNames(), isEmpty);
    });

    test('AC#4 nguồn không tồn tại / rỗng / là thư mục → Err(Unknown), kho không đổi, thư mục nguồn còn',
        () async {
      final dir = await Directory('${tmp.path}${_sep}Thư mục nguồn.jpg').create();

      expect(await storage.importFile('${tmp.path}${_sep}khong-co.jpg'), isErrUnknown());
      expect(await storage.importFile(''), isErrUnknown());
      expect(await storage.importFile(dir.path), isErrUnknown());

      expect(mediaNames(), isEmpty);
      expect(dir.existsSync(), isTrue);
    });
  });

  group('AC#4 absolutePath', () {
    test('AC#4 absolutePath của tệp vừa lưu → Ok đường dẫn tuyệt đối đúng <root>/media/<tên>, mở đọc được',
        () async {
      final path = _okPath(await storage.saveBytes([3, 1, 4], extension: 'jpg'));

      final abs = _okPath(await storage.absolutePath(path));

      expect(File(abs).isAbsolute, isTrue);
      expect(_samePlace(abs, '${root.path}$_sep${path.replaceAll('/', _sep)}'), isTrue, reason: abs);
      expect(await File(abs).readAsBytes(), [3, 1, 4]);
    });

    test('AC#4 absolutePath tệp chưa lưu và đường dẫn lồng nhau → Ok (không cần tồn tại), vẫn nằm dưới <root>/media',
        () async {
      for (final p in const ['media/chua-co.jpg', 'media/anh/b.jpg']) {
        final abs = _okPath(await storage.absolutePath(p));
        expect(_samePlace(abs, '${root.path}$_sep${p.replaceAll('/', _sep)}'), isTrue, reason: p);
      }
      expect(mediaNames(), isEmpty, reason: 'absolutePath không tạo gì trên đĩa');
    });

    test('AC#4 absolutePath đường dẫn xấu (traversal, tuyệt đối, ổ đĩa, UNC, `\\`, hoa/thường tiền tố, rỗng) '
        '→ Err(Unknown), giống InMemoryMediaStorage', () async {
      final memory = InMemoryMediaStorage();
      for (final bad in _badPaths(root.path)) {
        expect(await storage.absolutePath(bad), isErrUnknown(), reason: 'đường dẫn "$bad"');
        expect(await memory.absolutePath(bad), isErrUnknown(), reason: 'parity "$bad"');
      }
    });
  });

  group('AC#4 exists / delete và chặn path traversal', () {
    late File secret;
    late File outside;

    setUp(() async {
      secret = await File('${root.path}${_sep}secret.txt').writeAsString('bí mật trong gốc');
      outside = await File('${tmp.path}${_sep}outside.txt').writeAsString('bí mật ngoài gốc');
    });

    test('AC#4 exists: lưu → true; chưa có → false; sau delete → false', () async {
      final path = _okPath(await storage.saveBytes([1], extension: 'jpg'));

      expect(await storage.exists(path), isTrue);
      expect(await storage.exists('media/chua-co.jpg'), isFalse);
      expect(await storage.delete(path), isA<Ok<void>>());
      expect(await storage.exists(path), isFalse);
      expect(fileOf(path).existsSync(), isFalse, reason: 'tệp trên đĩa phải mất');
    });

    test('AC#4 exists với đường dẫn xấu → false (không ném), kể cả trỏ tới tệp có thật ngoài media/', () async {
      for (final bad in _badPaths(root.path)) {
        expect(await storage.exists(bad), isFalse, reason: 'đường dẫn "$bad"');
      }
      expect(await storage.exists('media/../secret.txt'), isFalse);
      expect(await storage.exists(r'media\..\secret.txt'), isFalse);
      expect(await storage.exists('media/../../outside.txt'), isFalse);
      expect(await storage.exists('../outside.txt'), isFalse);
      expect(await storage.exists(secret.path), isFalse, reason: 'đường dẫn tuyệt đối tới tệp thật');
    });

    test('AC#4 delete với đường dẫn xấu → Err(Unknown) và KHÔNG xóa tệp nào (tệp mẫu trong gốc và ngoài gốc còn)',
        () async {
      final keep = _okPath(await storage.saveBytes([1], extension: 'jpg'));

      for (final bad in [
        ..._badPaths(root.path),
        'media/../secret.txt',
        r'media\..\secret.txt',
        'media/../../outside.txt',
        '../outside.txt',
        secret.path,
        outside.path,
      ]) {
        expect(await storage.delete(bad), isErrUnknown(), reason: 'đường dẫn "$bad"');
      }

      expect(secret.existsSync(), isTrue);
      expect(outside.existsSync(), isTrue);
      expect(await storage.exists(keep), isTrue);
    });

    test('AC#4 delete chỉ xóa đúng tệp được chỉ định; idempotent: xóa hai lần / tệp chưa từng có / thư mục con '
        'chưa có đều Ok', () async {
      final a = _okPath(await storage.saveBytes([1], extension: 'jpg'));
      final b = _okPath(await storage.saveBytes([2], extension: 'jpg'));

      expect(await storage.delete(a), isA<Ok<void>>());
      expect(await storage.delete(a), isA<Ok<void>>());
      expect(await storage.delete('media/chua-tung-co.jpg'), isA<Ok<void>>());
      expect(await storage.delete('media/thu-muc/chua-co/x.jpg'), isA<Ok<void>>());

      expect(await storage.exists(a), isFalse);
      expect(await storage.exists(b), isTrue);
      expect(mediaNames(), equals([b.substring(mediaPrefix.length)]));
    });

    test('AC#4 delete khi chưa từng có thư mục media/ → Ok (không tạo thêm gì)', () async {
      expect(mediaDir().existsSync(), isFalse);

      expect(await storage.delete('media/x.jpg'), isA<Ok<void>>());
      expect(await storage.exists('media/x.jpg'), isFalse);
    });

    test('AC#4 path là một THƯ MỤC: exists → false; delete → Err(Unknown) và thư mục (cùng nội dung) còn nguyên',
        () async {
      final dir = await Directory('${mediaDir().path}${_sep}anh.jpg').create(recursive: true);
      final inner = await File('${dir.path}${_sep}trong.txt').writeAsString('còn');

      expect(await storage.exists('media/anh.jpg'), isFalse);
      expect(await storage.delete('media/anh.jpg'), isErrUnknown());

      expect(dir.existsSync(), isTrue);
      expect(inner.existsSync(), isTrue);
    });
  });

  group('AC#4 phối hợp với store: xóa tệp sau commit và MediaCleanupIncomplete', () {
    test('AC#4 xóa người có ảnh thật → Ok, tệp trên đĩa mất; ảnh của người khác còn', () async {
      final store = InMemoryFamilyStore(initial: sampleFamily());
      final persons = StorePersonRepository(store, storage);
      final photoA = _okPath(await storage.saveBytes([1], extension: 'jpg'));
      final photoB = _okPath(await storage.saveBytes([2], extension: 'jpg'));
      okValue(await persons.save(sampleFamily().personById(phucId)!.copyWith(photoPath: photoA)));
      okValue(await persons.save(sampleFamily().personById(lanId)!.copyWith(photoPath: photoB)));

      final result = await persons.delete(phucId);

      expect(result, isA<Ok<void>>());
      expect(store.snapshot.personById(phucId), isNull);
      expect(fileOf(photoA).existsSync(), isFalse, reason: 'xóa người → tệp ảnh trên đĩa mất');
      expect(fileOf(photoB).existsSync(), isTrue);
    });

    test('AC#4 xóa tệp lỗi → Err(Unknown(MediaCleanupIncomplete([path]))): bản ghi đã xóa (không rollback), '
        'tệp lỗi còn trên đĩa, tệp khác vẫn được dọn, không ném', () async {
      final store = InMemoryFamilyStore(initial: sampleFamily());
      final persons = StorePersonRepository(store, storage);
      // Ảnh thứ nhất xóa lỗi vì trên đĩa `media/<uuid>.jpg` là THƯ MỤC; ảnh thứ hai xóa bình thường.
      const stuck = 'media/11111111-1111-4111-8111-111111111111.jpg';
      await Directory('${mediaDir().path}${_sep}11111111-1111-4111-8111-111111111111.jpg').create(recursive: true);
      final fine = _okPath(await storage.saveBytes([2], extension: 'jpg'));
      okValue(await persons.save(sampleFamily().personById(phucId)!.copyWith(photoPath: stuck)));
      okValue(await persons.save(sampleFamily().personById(lanId)!.copyWith(photoPath: fine)));
      final r1 = await persons.delete(phucId);
      final r2 = await persons.delete(lanId);

      expect(
        r1,
        isA<Err<void>>().having(
          (e) => e.failure,
          'failure',
          isA<Unknown>().having((u) => u.cause, 'cause', const MediaCleanupIncomplete([stuck])),
        ),
      );
      expect(r2, isA<Ok<void>>());
      expect(store.snapshot.personById(phucId), isNull, reason: 'dữ liệu đã commit, không rollback');
      expect(Directory('${mediaDir().path}${_sep}11111111-1111-4111-8111-111111111111.jpg').existsSync(), isTrue);
      expect(fileOf(fine).existsSync(), isFalse);
    });

    test('AC#4 DB chỉ chứa media/...: photo_path trong SQLite bằng đúng path trả về, không có gốc máy', () async {
      final db = FamilyDatabase(NativeDatabase.memory());
      final dao = FamilyDao(db);
      await dao.apply(FamilyChangeSet.replaceAll(FamilyState(sampleFamily(), const [])));
      final store = okValue(await PersistentFamilyStore.open(dao));
      addTearDown(store.dispose);
      final persons = StorePersonRepository(store, storage);
      final photo = _okPath(await storage.saveBytes([1, 2, 3], extension: 'jpg'));

      okValue(await persons.save(sampleFamily().personById(lanId)!.copyWith(photoPath: photo)));

      final rows = await db.customSelect("SELECT photo_path FROM person WHERE photo_path IS NOT NULL").get();
      expect(rows.map((r) => r.read<String>('photo_path')).toList(), equals([photo]));
      expect(rows.single.read<String>('photo_path'), isNot(contains(root.path)));
      expect(isValidMediaPath(photo), isTrue);
    });
  });

  group('Q3 liệt kê tệp để bootstrap dọn mồ côi', () {
    test('liệt kê tệp thường trực tiếp/lồng nhau và tệp tạm; không quét ra ngoài media/', () async {
      final direct = _okPath(await storage.saveBytes([1], extension: 'jpg'));
      final nested = File('${mediaDir().path}${_sep}nested${_sep}orphan.bin');
      await nested.parent.create(recursive: true);
      await nested.writeAsBytes([2]);
      final interrupted = File('${mediaDir().path}${_sep}.interrupted.tmp');
      await interrupted.writeAsBytes([3]);
      final outside = File('${tmp.path}${_sep}outside.bin');
      await outside.writeAsBytes([4]);

      final result = await storage.listStoredMediaPaths();

      expect(result, isA<Ok<List<String>>>());
      final paths = (result as Ok<List<String>>).value;
      expect(paths, containsAll([direct, 'media/nested/orphan.bin', 'media/.interrupted.tmp']));
      expect(paths, hasLength(3));
      expect(paths, isNot(contains('outside.bin')));
    });

    test('thư mục media chưa tồn tại → danh sách rỗng, không tự tạo thư mục', () async {
      final freshRoot = Directory('${tmp.path}${_sep}chua-co-media');
      final freshStorage = FileMediaStorage(freshRoot);

      final result = await freshStorage.listStoredMediaPaths();

      expect(result, isA<Ok<List<String>>>());
      expect((result as Ok<List<String>>).value, isEmpty);
      expect(Directory('${freshRoot.path}${_sep}media').existsSync(), isFalse);
    });
  });
}

/// Đường dẫn xấu chung (traversal, tuyệt đối, ổ đĩa, UNC, `\`, tiền tố sai hoa/thường, đoạn rỗng/chấm).
List<String> _badPaths(String rootPath) => [
  '',
  'media/',
  'media',
  'media//x.jpg',
  'media/./x.jpg',
  'media/x/',
  'media/../x.jpg',
  '../media/x.jpg',
  'MEDIA/x.jpg',
  '/media/x.jpg',
  '/etc/passwd',
  'C:/x.jpg',
  r'C:\x.jpg',
  r'\\server\share\x.jpg',
  r'media\x.jpg',
  'media/a:b.jpg',
  'file:///etc/passwd',
  'anh/x.jpg',
  rootPath,
];
