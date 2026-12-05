// PKG-D1 checkpoint 1 · Story 1.3 AC#4 (media storage helper: đường dẫn tương đối media/...,
// chặn path traversal). Viết từ AC + hợp đồng PKG-D1.cp1 trước khi có mã sản phẩm (RED).
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/app/dependency_injection/media_storage_providers.dart';
import 'package:nepnha/infrastructure/storage/in_memory_media_storage.dart';
import 'package:nepnha_core/nepnha_core.dart';

import 'data_test_helpers.dart';

void main() {
  group('AC#4 saveBytes / exists / delete', () {
    test('AC#4 saveBytes trả đường dẫn tương đối media/<tên>.<ext> và tệp tồn tại', () async {
      final media = InMemoryMediaStorage();

      final path = okValue(await media.saveBytes([1, 2, 3], extension: 'm4a'));

      expect(path, matches(RegExp(r'^media/[A-Za-z0-9-]+\.m4a$')));
      expect(await media.exists(path), isTrue);
    });

    test('AC#4 hai lần saveBytes cho hai đường dẫn khác nhau', () async {
      final media = InMemoryMediaStorage();

      final a = okValue(await media.saveBytes([1], extension: 'jpg'));
      final b = okValue(await media.saveBytes([1], extension: 'jpg'));

      expect(a, isNot(equals(b)));
      expect(a, endsWith('.jpg'));
      expect(b, endsWith('.jpg'));
    });

    test('AC#4 delete tệp có → Ok và exists = false', () async {
      final media = InMemoryMediaStorage();
      final path = okValue(await media.saveBytes([9, 9], extension: 'jpg'));

      expect(await media.delete(path), isA<Ok<void>>());

      expect(await media.exists(path), isFalse);
    });

    test('AC#4 delete tệp không có → Ok (idempotent)', () async {
      final media = InMemoryMediaStorage();

      expect(await media.delete('media/khong-co.m4a'), isA<Ok<void>>());
      expect(await media.exists('media/khong-co.m4a'), isFalse);
    });

    test('AC#4 absolutePath của đường dẫn hợp lệ → Ok chuỗi không rỗng', () async {
      final media = InMemoryMediaStorage();
      final path = okValue(await media.saveBytes([1], extension: 'jpg'));

      final abs = okValue(await media.absolutePath(path));

      expect(abs, isNotEmpty);
    });

    test('AC#4 importFile nguồn không tồn tại → Err', () async {
      final media = InMemoryMediaStorage();

      expect(await media.importFile('/khong/ton/tai/anh.jpg'), isA<Err<String>>());
    });

    test('AC#4 mediaStorageProvider trả InMemoryMediaStorage (checkpoint 1)', () {
      final container = makeContainer();

      expect(container.read(mediaStorageProvider), isA<InMemoryMediaStorage>());
      expect(identical(container.read(mediaStorageProvider), container.read(mediaStorageProvider)), isTrue);
    });
  });

  group('AC#4 chặn path traversal', () {
    const badPaths = <String>[
      '../x',
      'media/../x',
      'media/../../etc/passwd',
      '/etc/x',
      'C:/x',
      r'C:\x',
      r'media\x',
      'anh/x.jpg',
    ];

    for (final bad in badPaths) {
      test('AC#4 absolutePath("$bad") → Err(Unknown)', () async {
        final media = InMemoryMediaStorage();

        expect(await media.absolutePath(bad), isErrUnknown());
      });

      test('AC#4 delete("$bad") → Err(Unknown)', () async {
        final media = InMemoryMediaStorage();

        expect(await media.delete(bad), isErrUnknown());
      });

      test('AC#4 exists("$bad") → false', () async {
        final media = InMemoryMediaStorage();

        expect(await media.exists(bad), isFalse);
      });
    }

    test('AC#4 delete đường dẫn traversal không xóa tệp hợp lệ trùng tên', () async {
      final media = InMemoryMediaStorage();
      final path = okValue(await media.saveBytes([1, 2], extension: 'jpg'));
      final name = path.substring('media/'.length);

      expect(await media.delete('media/../media/$name'), isErrUnknown());
      expect(await media.exists(path), isTrue);
    });
  });
}
