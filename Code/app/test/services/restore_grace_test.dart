import 'package:nepnha/services/restore_grace.dart';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/data/stores/restore_grace.dart';

final _t0 = DateTime.utc(2026, 12, 6, 10);
const _window = Duration(days: 30);

void _commonContract(
  String name,
  RestoreGrace Function() make,
) {
  group('$name · hợp đồng chung', () {
    test('AC#d1 chưa start → active=false', () async {
      expect(await make().active(_t0), isFalse);
    });

    test('AC#d2 start(t0) → active ngay lúc t0 và ở t0+29 ngày 23 giờ', () async {
      final g = make();
      await g.start(_t0);
      expect(await g.active(_t0), isTrue);
      expect(await g.active(_t0.add(_window - const Duration(hours: 1))), isTrue);
    });

    test('AC#d3 đúng t0+30 ngày → vẫn giữ tệp; các năm sau vẫn giữ', () async {
      final g = make();
      await g.start(_t0);
      expect(await g.active(_t0.add(_window)), isTrue);
      expect(await g.active(_t0.add(_window + const Duration(seconds: 1))), isTrue);
      expect(await g.active(_t0.add(const Duration(days: 365))), isTrue);
    });

    test('AC#d4 đồng hồ chỉnh lùi (now < start) → vẫn ân hạn, an toàn', () async {
      final g = make();
      await g.start(_t0);
      expect(await g.active(_t0.subtract(const Duration(days: 3))), isTrue);
    });

    test('AC#d5 clear → active=false; clear khi chưa start không ném', () async {
      final g = make();
      await g.clear();
      await g.start(_t0);
      await g.clear();
      expect(await g.active(_t0), isFalse);
    });
  });
}

void main() {
  _commonContract('InMemoryRestoreGrace', InMemoryRestoreGrace.new);

  group('FileRestoreGrace', () {
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('Nếp Nhà grace ');
    });
    tearDown(() async {
      try {
        await dir.delete(recursive: true);
      } on FileSystemException {
        // Windows có thể còn giữ tệp một lúc.
      }
    });

    File marker() => File('${dir.path}${Platform.pathSeparator}restore-grace.txt');

    _commonContract('FileRestoreGrace', () => FileRestoreGrace(dir.path));

    test('AC#d6 start ghi tệp restore-grace.txt trong thư mục dữ liệu; clear xóa tệp', () async {
      final g = FileRestoreGrace(dir.path);
      expect(marker().existsSync(), isFalse);
      await g.start(_t0);
      expect(marker().existsSync(), isTrue);
      await g.clear();
      expect(marker().existsSync(), isFalse);
    });

    test('AC#d7 bền qua "khởi động lại": đối tượng mới cùng thư mục vẫn thấy ân hạn', () async {
      await FileRestoreGrace(dir.path).start(_t0);
      final reopened = FileRestoreGrace(dir.path);
      expect(await reopened.active(_t0.add(const Duration(days: 10))), isTrue);
      expect(await reopened.active(_t0.add(const Duration(days: 31))), isTrue);
    });

    test('AC#d8 đánh dấu hỏng (chữ rác) → coi là ĐANG ân hạn (an toàn: không xóa)', () async {
      marker().writeAsStringSync('khong-phai-thoi-gian \u0000\u0001');
      expect(await FileRestoreGrace(dir.path).active(_t0), isTrue);
      expect(
        await FileRestoreGrace(dir.path).active(_t0.add(const Duration(days: 400))),
        isTrue,
        reason: 'hỏng thì không bao giờ tự hết hạn cho tới khi clear/start lại',
      );
    });

    test('AC#d9 đánh dấu rỗng → coi là ĐANG ân hạn', () async {
      marker().writeAsStringSync('');
      expect(await FileRestoreGrace(dir.path).active(_t0), isTrue);
    });

    test('AC#d10 sau marker hỏng, start lần nữa vẫn bảo vệ tệp', () async {
      marker().writeAsStringSync('rac');
      final g = FileRestoreGrace(dir.path);
      await g.start(_t0);
      expect(await g.active(_t0.add(const Duration(days: 29))), isTrue);
      expect(await g.active(_t0.add(const Duration(days: 31))), isTrue);
    });

    test('AC#d11 đánh dấu là một THƯ MỤC (không đọc được) → ân hạn, không ném', () async {
      Directory(marker().path).createSync();
      expect(await FileRestoreGrace(dir.path).active(_t0), isTrue);
    });

    test('AC#d12 khôi phục lần hai vẫn giữ marker', () async {
      final g = FileRestoreGrace(dir.path);
      await g.start(_t0);
      expect(await g.active(_t0.add(const Duration(hours: 1))), isTrue);
      await g.start(_t0.add(const Duration(hours: 2)));
      expect(await g.active(_t0.add(const Duration(days: 3650))), isTrue);
    });

    test('AC#d13 thư mục có dấu tiếng Việt và khoảng trắng (Windows) hoạt động', () async {
      // dir đã có "Nếp Nhà grace " trong tên; kiểm start/active qua đường dẫn đó.
      final g = FileRestoreGrace(dir.path);
      await g.start(_t0);
      expect(await g.active(_t0), isTrue);
    });
  });

  group('restoreGraceProvider', () {
    test('AC#d14 mặc định là InMemoryRestoreGrace', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(c.read(restoreGraceProvider), isA<InMemoryRestoreGrace>());
    });

    test('AC#d15 override được bằng bản khác (cho test và cho bootstrap)', () {
      final g = InMemoryRestoreGrace();
      final c = ProviderContainer(overrides: [restoreGraceProvider.overrideWithValue(g)]);
      addTearDown(c.dispose);
      expect(identical(c.read(restoreGraceProvider), g), isTrue);
    });
  });
}
