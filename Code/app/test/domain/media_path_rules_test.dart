// Story 1.3 · M1 Domain Extraction (RED) · luật đường dẫn media.
//
// Đích canonical: lib/domain/services/media_path_rules.dart
//   - const mediaPrefix = 'media/'   (public; trước M1 là `_mediaPrefix` private)
//   - bool isValidMediaPath(String)  (trước M1 ở data/media_storage.dart)
//   - Iterable<String> mediaPathsOf(FamilySnapshot)
//     (trước M1 là `_mediaPathsOf` private ở data/family_repository.dart)
//
// Mọi khẳng định dưới đây mô tả HÀNH VI HIỆN HÀNH của CP1 (đọc từ source
// baseline 0138369), KHÔNG phải chính sách mới. Ca nào là hệ quả của cài đặt
// hiện tại (không phải yêu cầu nghiệp vụ) được ghi chú "hành vi hiện hành".
// M1 chỉ dời nguyên văn; nếu một ca đổi kết quả thì M1 đã đổi hành vi → DỪNG.
//
// RED hợp lệ ở baseline: biên dịch lỗi vì
// `package:nepnha/domain/services/media_path_rules.dart` chưa tồn tại.
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/domain/services/media_path_rules.dart';
import 'package:nepnha/infrastructure/storage/in_memory_media_storage.dart'
    show InMemoryMediaStorage;
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

Person _person(String id, {String? photo}) =>
    Person(id: id, fullName: 'Người $id', photoPath: photo);

Recording _recording(String id, String filePath) => Recording(
  id: id,
  tellerId: 't',
  subjectId: 's',
  filePath: filePath,
  consentRecorded: true,
  durationSeconds: 1,
  createdAt: DateTime.utc(2026, 12, 1),
);

/// Snapshot chỉ để thử [mediaPathsOf] (không qua kiểm toàn vẹn, nên id tham
/// chiếu không cần khớp).
FamilySnapshot _snap({
  List<Person> persons = const [],
  List<Recording> recordings = const [],
}) => sampleFamily().copyWith(
  persons: persons,
  marriages: const [],
  deathDates: const [],
  dateSources: const [],
  recordings: recordings,
  customRules: const [],
);

void main() {
  group('M1 mediaPrefix', () {
    test('M1 mediaPrefix là hằng public đúng giá trị "media/"', () {
      // `const` ở đây buộc mediaPrefix là hằng thời gian biên dịch (đúng như
      // `const _mediaPrefix` trước M1).
      const prefix = mediaPrefix;

      expect(prefix, 'media/');
    });

    test('M1 mediaPrefix + tên tệp luôn qua isValidMediaPath', () {
      expect(isValidMediaPath('${mediaPrefix}anh.jpg'), isTrue);
    });

    test('M1 InMemoryMediaStorage.saveBytes sinh đường dẫn theo mediaPrefix và '
        'hợp lệ theo luật domain (một nguồn luật)', () async {
      final media = InMemoryMediaStorage();

      final result = await media.saveBytes([1, 2, 3], extension: 'jpg');

      final path = (result as Ok<String>).value;
      expect(path, startsWith(mediaPrefix));
      expect(isValidMediaPath(path), isTrue);
    });
  });

  group('M1 isValidMediaPath · đường dẫn hợp lệ (hành vi hiện hành)', () {
    const valid = <String, String>{
      'media/a.jpg': 'một đoạn sau prefix',
      'media/a': 'không phần mở rộng vẫn hợp lệ',
      'media/a/b/c.jpg': 'nhiều đoạn lồng nhau',
      'media/5f1c0e2a-9b7d-4c1e-8a3f-0d2b6c4e8f10.m4a': 'dạng uuid.ext do kho sinh',
      'media/a b.jpg': 'có dấu cách trong tên (hành vi hiện hành)',
      'media/ảnh gia đình.jpg': 'ký tự Unicode có dấu (hành vi hiện hành)',
      'media/.hidden': 'đoạn bắt đầu bằng dấu chấm nhưng không phải "." hay ".."',
      'media/...': 'ba dấu chấm không phải ".." (hành vi hiện hành)',
      'media/a..b': '".." nằm trong tên đoạn không phải đoạn ".."',
      'media/%2e%2e/x':
          'mã hóa phần trăm KHÔNG được giải mã nên hợp lệ (hành vi hiện hành, '
              'không phải chính sách mới)',
      'media/a%2Fb': '"%2F" không phải dấu phân tách (hành vi hiện hành)',
      'media/a;b=c#d?e': 'ký tự đặc biệt khác không bị cấm (hành vi hiện hành)',
    };

    valid.forEach((path, why) {
      test('M1 hợp lệ: "$path" ($why)', () {
        expect(isValidMediaPath(path), isTrue);
      });
    });
  });

  group('M1 isValidMediaPath · đường dẫn bị từ chối (chống traversal)', () {
    const invalid = <String, String>{
      '': 'rỗng',
      'media': 'chỉ tên thư mục, thiếu "/"',
      'media/': 'chỉ prefix, đoạn cuối rỗng',
      'media//': 'hai đoạn rỗng',
      'media/a/': 'dấu "/" ở cuối (đoạn cuối rỗng)',
      'media//a.jpg': 'đoạn rỗng ngay sau prefix',
      'media/a//b.jpg': 'đoạn rỗng ở giữa',
      'Media/a.jpg': 'hoa/thường: prefix phân biệt hoa thường',
      'MEDIA/a.jpg': 'hoa/thường: prefix phân biệt hoa thường',
      'mediax/a.jpg': 'prefix gần giống nhưng không phải "media/"',
      ' media/a.jpg': 'khoảng trắng đầu (không trim)',
      '/media/a.jpg': 'tuyệt đối bắt đầu bằng "/"',
      '/etc/passwd': 'tuyệt đối',
      'photos/a.jpg': 'sai prefix',
      '../x': 'thoát thư mục cha, không prefix',
      'media/..': 'đoạn ".." cuối',
      'media/../x': 'đoạn ".." ở đầu',
      'media/a/../b': 'đoạn ".." ở giữa',
      'media/a/..': 'đoạn ".." ở cuối nhiều đoạn',
      'media/../../etc/passwd': 'traversal nhiều cấp',
      'media/.': 'đoạn "." cuối',
      'media/./a': 'đoạn "." ở đầu',
      'media/a/./b': 'đoạn "." ở giữa',
      r'media\a.jpg': 'dấu "\\" thay "/"',
      r'media/a\b.jpg': 'dấu "\\" lẫn trong đường dẫn',
      r'media/..\x': 'traversal kiểu Windows',
      r'C:\x': 'ổ đĩa Windows',
      'C:/x': 'ổ đĩa kiểu "/"',
      'media/C:/x': '":" ở đoạn sau prefix (cấm mọi ":")',
      'media/a:b': '":" trong tên (hành vi hiện hành: cấm mọi ":")',
      'media:x': 'không có "/" sau prefix',
      'file:///media/a.jpg': 'URI tuyệt đối',
    };

    invalid.forEach((path, why) {
      test('M1 từ chối: "$path" ($why)', () {
        expect(isValidMediaPath(path), isFalse);
      });
    });
  });

  group('M1 mediaPathsOf', () {
    test('M1 snapshot không có người và ghi âm → rỗng', () {
      expect(mediaPathsOf(_snap()).toList(), isEmpty);
    });

    test('M1 bỏ Person.photoPath = null', () {
      final s = _snap(persons: [_person('a'), _person('b')]);

      expect(mediaPathsOf(s).toList(), isEmpty);
    });

    test('M1 gồm Person.photoPath khác null', () {
      final s = _snap(persons: [_person('a', photo: 'media/a.jpg')]);

      expect(mediaPathsOf(s).toList(), ['media/a.jpg']);
    });

    test('M1 gồm Recording.filePath', () {
      final s = _snap(recordings: [_recording('r1', 'media/r1.m4a')]);

      expect(mediaPathsOf(s).toList(), ['media/r1.m4a']);
    });

    test('M1 thứ tự: toàn bộ người (theo thứ tự lưu) rồi toàn bộ ghi âm', () {
      final s = _snap(
        persons: [
          _person('a', photo: 'media/pa.jpg'),
          _person('b'),
          _person('c', photo: 'media/pc.jpg'),
        ],
        recordings: [
          _recording('r1', 'media/r1.m4a'),
          _recording('r2', 'media/r2.m4a'),
        ],
      );

      expect(mediaPathsOf(s).toList(), [
        'media/pa.jpg',
        'media/pc.jpg',
        'media/r1.m4a',
        'media/r2.m4a',
      ]);
    });

    test('M1 GIỮ trùng lặp: hai người cùng ảnh, ảnh trùng đường dẫn ghi âm '
        '(shared reference, không khử trùng)', () {
      final s = _snap(
        persons: [
          _person('a', photo: 'media/shared.bin'),
          _person('b', photo: 'media/shared.bin'),
        ],
        recordings: [
          _recording('r1', 'media/shared.bin'),
          _recording('r2', 'media/shared.bin'),
        ],
      );

      expect(mediaPathsOf(s).toList(), [
        'media/shared.bin',
        'media/shared.bin',
        'media/shared.bin',
        'media/shared.bin',
      ]);
    });

    test('M1 không lọc theo tính hợp lệ: đường dẫn sai vẫn được trả nguyên '
        '(hành vi hiện hành; kiểm hợp lệ là việc của integrityProblem)', () {
      final s = _snap(
        persons: [_person('a', photo: '../x.jpg')],
        recordings: [_recording('r1', r'C:\y.m4a')],
      );

      expect(mediaPathsOf(s).toList(), ['../x.jpg', r'C:\y.m4a']);
    });

    test('M1 trên sampleFamily(): đúng tập ảnh + ghi âm của dữ liệu mẫu', () {
      final sample = sampleFamily();
      final expected = <String>[
        for (final p in sample.persons)
          if (p.photoPath != null) p.photoPath!,
        for (final r in sample.recordings) r.filePath,
      ];

      expect(mediaPathsOf(sample).toList(), expected);
      expect(
        mediaPathsOf(sample).toList(),
        isNotEmpty,
        reason: 'dữ liệu mẫu có ít nhất một ghi âm',
      );
    });

    test('M1 gọi hai lần cho cùng snapshot → cùng kết quả (không giữ trạng thái)',
        () {
      final s = _snap(
        persons: [_person('a', photo: 'media/pa.jpg')],
        recordings: [_recording('r1', 'media/r1.m4a')],
      );

      expect(mediaPathsOf(s).toList(), mediaPathsOf(s).toList());
    });
  });
}
