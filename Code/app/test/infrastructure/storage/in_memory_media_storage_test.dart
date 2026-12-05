// Story 1.3 · M3 Infrastructure boundaries (RED) · hành vi InMemoryMediaStorage qua đường dẫn CANONICAL.
//
// Nguồn: `.claude/tv2/work/1.3-M3.plan.md` AC-M3-1 (dời nguyên văn, hành vi không đổi), hợp đồng
// `domain/repositories/media_storage.dart` (ADR-003: chỉ đường dẫn tương đối `media/...`, chặn traversal) và
// luật `domain/services/media_path_rules.dart`.
//
// Bổ sung cho test CP1 `test/data/media_storage_test.dart` (KHÔNG nhân bản ở đây; sau M7-04 test đó cũng
// dùng đường canonical, không còn import `lib/data/media_storage.dart`): chứng minh hành vi ở đường
// canonical, thêm ca chưa có (UUID v4, phần mở rộng biên, độc lập instance, bản sao phòng thủ,
// importFile với đường dẫn Windows có dấu, `files` bất biến...).
//
// Lịch sử RED (đã lấp ở M3): baseline f66f69c không biên dịch được vì
// `package:nepnha/infrastructure/storage/in_memory_media_storage.dart` chưa tồn tại.
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/domain/repositories/media_storage.dart';
import 'package:nepnha/domain/services/media_path_rules.dart';
import 'package:nepnha/infrastructure/storage/in_memory_media_storage.dart';
import 'package:nepnha_core/nepnha_core.dart';

/// Matcher: Err mang failure Unknown (ADR-006: lỗi không có loại riêng → Unknown).
Matcher _isErrUnknown() => isA<Err<Object?>>().having((e) => e.failure, 'failure', isA<Unknown>());

String _okPath(Result<String> r) {
  expect(r, isA<Ok<String>>(), reason: 'mong đợi Ok, nhận $r');
  return (r as Ok<String>).value;
}

final _uuidV4Path = RegExp(
  r'^media/[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}\.[A-Za-z0-9]{1,10}$',
);

void main() {
  late InMemoryMediaStorage impl;

  /// Mọi thao tác hợp đồng đi qua kiểu Domain (không dùng API riêng của lớp cài đặt).
  MediaStorage storage() => impl;

  setUp(() => impl = InMemoryMediaStorage());

  group('M3 hợp đồng MediaStorage (Domain) ở đường dẫn canonical', () {
    test('M3 InMemoryMediaStorage canonical là một MediaStorage của Domain', () {
      final MediaStorage asDomain = InMemoryMediaStorage();

      expect(asDomain, isA<InMemoryMediaStorage>());
    });

    test('M3 saveBytes trả media/<uuid v4>.<ext> bắt đầu bằng mediaPrefix và hợp lệ theo isValidMediaPath', () async {
      final path = _okPath(await storage().saveBytes([1, 2, 3], extension: 'm4a'));

      expect(path, matches(_uuidV4Path));
      expect(path, startsWith(mediaPrefix));
      expect(isValidMediaPath(path), isTrue);
      expect(path, endsWith('.m4a'));
    });

    test('M3 saveBytes lưu đúng nội dung, phân biệt hoa/thường của phần mở rộng, biên 1 và 10 ký tự', () async {
      final upper = _okPath(await storage().saveBytes([7, 8], extension: 'JPG'));
      final one = _okPath(await storage().saveBytes([1], extension: 'a'));
      final ten = _okPath(await storage().saveBytes([2], extension: 'abcdefghi0'));

      expect(upper, endsWith('.JPG'));
      expect(one, endsWith('.a'));
      expect(ten, endsWith('.abcdefghi0'));
      expect(impl.files[upper], [7, 8]);
      expect(impl.files.keys, containsAll([upper, one, ten]));
      expect(impl.files, hasLength(3));
    });

    test('M3 saveBytes với phần mở rộng không hợp lệ → Err(Unknown) và không lưu tệp nào', () async {
      for (final bad in const [
        '',
        'm.4a',
        '.jpg',
        '../x',
        'a/b',
        r'a\b',
        'abcdefghijk', // 11 ký tự
        'jp g',
        'jpg ',
        'ảnh',
        'jpg\n',
      ]) {
        expect(await storage().saveBytes([1], extension: bad), _isErrUnknown(), reason: 'extension "$bad"');
      }

      expect(impl.files, isEmpty);
    });

    test('M3 saveBytes sao chép dữ liệu: sửa danh sách gốc sau khi lưu không làm đổi tệp đã lưu', () async {
      final source = <int>[1, 2, 3];

      final path = _okPath(await storage().saveBytes(source, extension: 'bin'));
      source
        ..clear()
        ..add(99);

      expect(impl.files[path], [1, 2, 3]);
    });

    test('M3 saveBytes cho mảng rỗng vẫn Ok và tệp tồn tại', () async {
      final path = _okPath(await storage().saveBytes(const [], extension: 'bin'));

      expect(await storage().exists(path), isTrue);
      expect(impl.files[path], isEmpty);
    });

    test('M3 50 lần saveBytes đồng thời cho 50 đường dẫn khác nhau, đều tồn tại', () async {
      final results = await Future.wait([
        for (var i = 0; i < 50; i++) storage().saveBytes([i], extension: 'jpg'),
      ]);
      final paths = results.map(_okPath).toList();

      expect(paths.toSet(), hasLength(50));
      expect(impl.files, hasLength(50));
      for (final p in paths) {
        expect(await storage().exists(p), isTrue);
      }
    });

    test('M3 hai instance độc lập (không chia sẻ trạng thái tĩnh)', () async {
      final other = InMemoryMediaStorage();
      final path = _okPath(await storage().saveBytes([1], extension: 'jpg'));

      expect(await other.exists(path), isFalse);
      expect(other.files, isEmpty);
      expect(await storage().exists(path), isTrue);
    });
  });

  group('M3 importFile', () {
    test('M3 importFile nguồn đã seedSource → Ok media/<uuid>.<ext> với nội dung đúng; nguồn không bị tiêu thụ',
        () async {
      impl.seedSource('/tmp/anh.png', [5, 6, 7]);

      final first = _okPath(await storage().importFile('/tmp/anh.png'));
      final second = _okPath(await storage().importFile('/tmp/anh.png'));

      expect(first, matches(_uuidV4Path));
      expect(first, endsWith('.png'));
      expect(impl.files[first], [5, 6, 7]);
      expect(second, isNot(first), reason: 'mỗi lần import là một tệp mới');
      expect(impl.files, hasLength(2));
    });

    test('M3 seedSource chưa làm xuất hiện tệp trong kho; importFile nguồn không có → Err(Unknown), kho không đổi',
        () async {
      impl.seedSource('/tmp/co.jpg', [1]);

      expect(impl.files, isEmpty);
      expect(await storage().importFile('/tmp/khong-co.jpg'), _isErrUnknown());
      expect(await storage().importFile(''), _isErrUnknown());
      expect(impl.files, isEmpty);
    });

    test('M3 importFile suy phần mở rộng từ tên cuối: đường dẫn Windows có dấu, nhiều dấu chấm, giữ hoa/thường',
        () async {
      impl
        ..seedSource(r'C:\Users\Nguyễn Văn Tại\Ảnh gia đình\ông nội.JPG', [1])
        ..seedSource('/sdcard/Download/so.do.gia.pha.tar.gz', [2])
        ..seedSource('/dir.d/ghi-am.m4a', [3]);

      final a = _okPath(await storage().importFile(r'C:\Users\Nguyễn Văn Tại\Ảnh gia đình\ông nội.JPG'));
      final b = _okPath(await storage().importFile('/sdcard/Download/so.do.gia.pha.tar.gz'));
      final c = _okPath(await storage().importFile('/dir.d/ghi-am.m4a'));

      expect(a, endsWith('.JPG'));
      expect(b, endsWith('.gz'));
      expect(c, endsWith('.m4a'));
    });

    test('M3 importFile không có phần mở rộng (hoặc tên bắt đầu bằng dấu chấm) → .bin', () async {
      impl
        ..seedSource('/tmp/khong-duoi', [1])
        ..seedSource('/tmp/.an', [2])
        ..seedSource(r'C:\tmp\README', [3]);

      expect(_okPath(await storage().importFile('/tmp/khong-duoi')), endsWith('.bin'));
      expect(_okPath(await storage().importFile('/tmp/.an')), endsWith('.bin'));
      expect(_okPath(await storage().importFile(r'C:\tmp\README')), endsWith('.bin'));
    });

    test('M3 importFile với phần mở rộng không hợp lệ (rỗng, quá 10 ký tự, có ký tự lạ) → Err(Unknown)', () async {
      impl
        ..seedSource('/tmp/tep.', [1])
        ..seedSource('/tmp/tep.abcdefghijk', [2])
        ..seedSource('/tmp/tep.j-g', [3]);

      expect(await storage().importFile('/tmp/tep.'), _isErrUnknown());
      expect(await storage().importFile('/tmp/tep.abcdefghijk'), _isErrUnknown());
      expect(await storage().importFile('/tmp/tep.j-g'), _isErrUnknown());
      expect(impl.files, isEmpty);
    });

    test('M3 seedSource sao chép dữ liệu: sửa danh sách gốc sau khi seed không đổi nội dung import', () async {
      final bytes = <int>[1, 2, 3];
      impl.seedSource('/tmp/a.jpg', bytes);
      bytes
        ..clear()
        ..add(42);

      final path = _okPath(await storage().importFile('/tmp/a.jpg'));

      expect(impl.files[path], [1, 2, 3]);
    });
  });

  group('M3 absolutePath', () {
    test('M3 absolutePath đường dẫn hợp lệ → Ok memory://<đường dẫn> (kể cả tệp chưa lưu, đường dẫn lồng nhau)',
        () async {
      expect(await storage().absolutePath('media/a.jpg'), isA<Ok<String>>());
      expect(_okPath(await storage().absolutePath('media/a.jpg')), 'memory://media/a.jpg');
      expect(_okPath(await storage().absolutePath('media/anh/b.jpg')), 'memory://media/anh/b.jpg');
    });

    test('M3 absolutePath của tệp vừa saveBytes → Ok memory://<đúng đường dẫn đó>', () async {
      final path = _okPath(await storage().saveBytes([1], extension: 'jpg'));

      expect(_okPath(await storage().absolutePath(path)), 'memory://$path');
    });

    test('M3 absolutePath đường dẫn xấu (traversal, tuyệt đối, ổ đĩa, UNC, rỗng, đoạn rỗng/chấm) → Err(Unknown)',
        () async {
      for (final bad in const [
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
      ]) {
        expect(await storage().absolutePath(bad), _isErrUnknown(), reason: 'đường dẫn "$bad"');
      }
    });
  });

  group('M3 exists', () {
    test('M3 exists: đường dẫn hợp lệ chưa lưu → false; sau saveBytes → true; sau delete → false', () async {
      expect(await storage().exists('media/chua-co.jpg'), isFalse);
      final path = _okPath(await storage().saveBytes([1], extension: 'jpg'));
      expect(await storage().exists(path), isTrue);

      await storage().delete(path);

      expect(await storage().exists(path), isFalse);
    });

    test('M3 exists: mọi đường dẫn xấu → false (không ném), kể cả khi nội dung trùng tên tệp thật', () async {
      final path = _okPath(await storage().saveBytes([1], extension: 'jpg'));
      final name = path.substring(mediaPrefix.length);

      for (final bad in ['', 'media/', 'media/../media/$name', '/$path', 'x/$path', 'C:/$path', r'media\' + name]) {
        expect(await storage().exists(bad), isFalse, reason: 'đường dẫn "$bad"');
      }
      expect(await storage().exists(path), isTrue);
    });
  });

  group('M3 delete', () {
    test('M3 delete chỉ xóa đúng tệp được chỉ định, tệp khác còn nguyên', () async {
      final a = _okPath(await storage().saveBytes([1], extension: 'jpg'));
      final b = _okPath(await storage().saveBytes([2], extension: 'jpg'));

      expect(await storage().delete(a), isA<Ok<void>>());

      expect(await storage().exists(a), isFalse);
      expect(await storage().exists(b), isTrue);
      expect(impl.files.keys, [b]);
    });

    test('M3 delete idempotent: xóa hai lần và xóa tệp chưa từng có đều Ok, kho không đổi', () async {
      final keep = _okPath(await storage().saveBytes([1], extension: 'jpg'));
      final gone = _okPath(await storage().saveBytes([2], extension: 'jpg'));
      await storage().delete(gone);

      expect(await storage().delete(gone), isA<Ok<void>>());
      expect(await storage().delete('media/chua-tung-co.jpg'), isA<Ok<void>>());

      expect(impl.files.keys, [keep]);
    });

    test('M3 delete đường dẫn xấu → Err(Unknown) và không xóa gì', () async {
      final path = _okPath(await storage().saveBytes([1], extension: 'jpg'));
      final name = path.substring(mediaPrefix.length);

      for (final bad in ['', 'media/', '../x', 'media/../media/$name', '/$path', r'C:\x.jpg', r'media\' + name]) {
        expect(await storage().delete(bad), _isErrUnknown(), reason: 'đường dẫn "$bad"');
      }

      expect(await storage().exists(path), isTrue);
      expect(impl.files, hasLength(1));
    });
  });

  group('M3 files (chỉ đọc)', () {
    test('M3 files không sửa được: thêm/xóa/xóa hết đều ném UnsupportedError', () async {
      final path = _okPath(await storage().saveBytes([1], extension: 'jpg'));

      expect(() => impl.files['media/x.jpg'] = [1], throwsUnsupportedError);
      expect(() => impl.files.remove(path), throwsUnsupportedError);
      expect(impl.files.clear, throwsUnsupportedError);
      expect(impl.files.containsKey(path), isTrue);
    });

    test('M3 files trả bản chụp: bản lấy trước đó không thấy tệp lưu sau', () async {
      final before = impl.files;

      final path = _okPath(await storage().saveBytes([1], extension: 'jpg'));

      expect(before, isEmpty);
      expect(impl.files.keys, [path]);
    });

    test('M3 nội dung từng tệp trong files không sửa được (bất biến)', () async {
      final path = _okPath(await storage().saveBytes([1, 2], extension: 'jpg'));

      expect(() => impl.files[path]!.add(3), throwsUnsupportedError);
      expect(impl.files[path], [1, 2]);
    });
  });
}
