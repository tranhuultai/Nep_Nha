// Story 8.3 · đóng gói, mã hóa, mở tệp .nepnha. Dữ liệu từ sampleFamily() (hư cấu).
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nepnha/services/nepnha_archive_service.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';

/// Số vòng thấp cho test nhanh; app dùng 310.000.
final service = NepnhaArchiveService(iterations: 1000);
final created = DateTime.utc(2026, 12, 5, 3);

const khangPhoto = 'media/anh/khang.jpg';
const hoaPhoto = 'media/anh/hoa.jpg';
const recording = 'media/ghi-am/16fa222f.m4a';

/// sampleFamily kèm ảnh người đã mất (Khang), người còn sống (Hòa) và tiểu sử
/// của người còn sống (Minh).
FamilySnapshot family() {
  final s = sampleFamily();
  return s.copyWith(
    persons: [
      for (final p in s.persons)
        switch (p.id) {
          khangId => p.copyWith(photoPath: khangPhoto, biography: 'Ông nội.'),
          hoaId => p.copyWith(photoPath: hoaPhoto, hometown: 'Hà Nam'),
          minhId => p.copyWith(biography: 'Con trưởng.'),
          _ => p,
        },
    ],
  );
}

final files = <String, List<int>>{
  khangPhoto: [1, 2, 3],
  hoaPhoto: [4, 5, 6],
  recording: [7, 8, 9, 10],
};

Future<List<int>?> read(String path) async => files[path];

Future<Uint8List> pack(
  NepnhaMode mode, {
  String? password,
  bool includeLivingMedia = false,
  FamilySnapshot? snapshot,
}) async {
  final r = await service.pack(
    mode: mode,
    snapshot: snapshot ?? family(),
    readMedia: read,
    createdAtUtc: created,
    password: password,
    includeLivingMedia: includeLivingMedia,
  );
  return (r as Ok<Uint8List>).value;
}

Archive zipOf(Uint8List bytes) =>
    ZipDecoder().decodeBytes(Uint8List.sublistView(bytes, 8));

void main() {
  group('AC1 định dạng', () {
    test(
      'header NEPNHA1 + zip có manifest.json, family.json, media/**',
      () async {
        final bytes = await pack(NepnhaMode.relatives);
        expect(ascii.decode(bytes.sublist(0, 7)), 'NEPNHA1');
        expect(bytes[7], 0, reason: 'không mật khẩu → không mã hóa');
        expect(NepnhaArchiveService.isEncrypted(bytes), isFalse);
        final zip = zipOf(bytes);
        expect(
          zip.files.map((f) => f.name),
          unorderedEquals(['manifest.json', 'family.json', khangPhoto]),
        );
        final manifest = jsonDecode(
          utf8.decode(zip.findFile('manifest.json')!.content),
        ) as Map<String, dynamic>;
        expect(manifest, {
          'format': 'nepnha',
          'mode': 'relatives',
          'schemaVersion': 1,
          'appVersion': '1.0.0',
          'createdAt': '2026-12-05T03:00:00.000Z',
        });
      },
    );

    test('JSON giữ đủ mọi trường (round-trip snapshot)', () {
      final s = family();
      expect(snapshotFromJson(jsonDecode(jsonEncode(snapshotToJson(s)))), s);
    });
  });

  group('AC2 Sao lưu của tôi', () {
    test('chưa đặt mật khẩu thì không xuất được', () async {
      for (final pw in [null, '']) {
        final r = await service.pack(
          mode: NepnhaMode.full,
          snapshot: family(),
          readMedia: read,
          createdAtUtc: created,
          password: pw,
        );
        expect(r, const Err<Uint8List>(Unknown(NepnhaPasswordRequired())));
      }
    });

    test(
      'mã hóa: không lộ chữ, số vòng và salt 16 byte nằm trong header',
      () async {
        final bytes = await pack(NepnhaMode.full, password: 'matkhau123');
        expect(NepnhaArchiveService.isEncrypted(bytes), isTrue);
        expect(ByteData.sublistView(bytes, 8, 12).getUint32(0), 1000);
        expect(
          latin1.decode(bytes, allowInvalid: true),
          isNot(contains('family.json')),
        );
        final again = await pack(NepnhaMode.full, password: 'matkhau123');
        expect(
          bytes.sublist(12, 28),
          isNot(again.sublist(12, 28)),
          reason: 'salt ngẫu nhiên mỗi lần',
        );
      },
    );

    test('xuất rồi nhập lại không mất dữ liệu, kể cả media', () async {
      final bytes = await pack(NepnhaMode.full, password: 'matkhau123');
      final r = await service.unpack(bytes, password: 'matkhau123');
      final c = (r as Ok<NepnhaContent>).value;
      expect(c.mode, NepnhaMode.full);
      expect(c.snapshot, family());
      expect(c.media.map((k, v) => MapEntry(k, v.toList())), files);
    });

    test('số vòng mặc định 310.000', () {
      expect(NepnhaArchiveService().iterations, 310000);
    });
  });

  group('AC4 nhập: mật khẩu, tệp hỏng', () {
    test('sai mật khẩu hoặc thiếu mật khẩu → WrongPassword', () async {
      final bytes = await pack(NepnhaMode.full, password: 'matkhau123');
      expect(
        await service.unpack(bytes, password: 'sai'),
        const Err<NepnhaContent>(WrongPassword()),
      );
      expect(
        await service.unpack(bytes),
        const Err<NepnhaContent>(WrongPassword()),
      );
    });

    test('sửa số vòng trong header → không mở được', () async {
      final bytes = await pack(NepnhaMode.full, password: 'matkhau123');
      final tampered = Uint8List.fromList(bytes)..[11] ^= 1;
      expect(
        await service.unpack(tampered, password: 'matkhau123'),
        const Err<NepnhaContent>(WrongPassword()),
      );
    });

    test(
      'không phải tệp .nepnha hoặc bị cắt → NepnhaCorrupt / Unknown',
      () async {
        expect(
          await service.unpack(Uint8List.fromList(utf8.encode('xin chào'))),
          const Err<NepnhaContent>(Unknown(NepnhaCorrupt())),
        );
        final plain = await pack(NepnhaMode.relatives);
        expect(
          await service.unpack(Uint8List.sublistView(plain, 0, 40)),
          isA<Err<NepnhaContent>>(),
        );
        final enc = await pack(NepnhaMode.full, password: 'matkhau123');
        expect(
          await service.unpack(
            Uint8List.sublistView(enc, 0, 30),
            password: 'x',
          ),
          const Err<NepnhaContent>(Unknown(NepnhaCorrupt())),
        );
      },
    );

    test('tệp của bản app mới hơn → SchemaTooNew', () async {
      final archive = Archive()
        ..add(
          ArchiveFile.string(
            'manifest.json',
            jsonEncode({
              'format': 'nepnha',
              'mode': 'full',
              'schemaVersion': 2,
            }),
          ),
        )
        ..add(ArchiveFile.string('family.json', '{}'));
      final bytes = Uint8List.fromList([
        ...NepnhaArchiveService.magic,
        0,
        ...ZipEncoder().encodeBytes(archive),
      ]);
      expect(
        await service.unpack(bytes),
        const Err<NepnhaContent>(SchemaTooNew()),
      );
    });

    test('đọc tệp media lỗi → báo lỗi, không tạo tệp thiếu', () async {
      final r = await service.pack(
        mode: NepnhaMode.full,
        snapshot: family(),
        readMedia: (p) async =>
            p == hoaPhoto ? throw StateError('đọc lỗi') : files[p],
        createdAtUtc: created,
        password: 'matkhau123',
      );
      expect(r, isA<Err<Uint8List>>());
    });

    test('tệp media không có trên máy → bỏ qua tệp, vẫn giữ bản ghi', () async {
      final bytes = await pack(NepnhaMode.full, password: 'matkhau123');
      final r = await service.pack(
        mode: NepnhaMode.full,
        snapshot: family(),
        readMedia: (p) async => p == hoaPhoto ? null : files[p],
        createdAtUtc: created,
        password: 'matkhau123',
      );
      final c = ((await service.unpack(
        (r as Ok<Uint8List>).value,
        password: 'matkhau123',
      )) as Ok<NepnhaContent>).value;
      expect(c.snapshot, family());
      expect(c.media.keys, unorderedEquals([khangPhoto, recording]));
      expect(bytes.length, greaterThan(r.value.length));
    });
  });

  group('AC3 Gửi họ hàng (TC22)', () {
    Future<NepnhaContent> roundTrip({
      bool includeLivingMedia = false,
      String? password,
    }) async {
      final bytes = await pack(
        NepnhaMode.relatives,
        includeLivingMedia: includeLivingMedia,
        password: password,
      );
      final r = await service.unpack(bytes, password: password);
      return (r as Ok<NepnhaContent>).value;
    }

    test(
      'người còn sống không còn trường nào khác ngoài tên, giới tính, quan hệ',
      () async {
        final c = await roundTrip();
        expect(c.mode, NepnhaMode.relatives);
        final original = family();
        for (final p in original.persons.where((p) => p.isLiving)) {
          expect(
            c.snapshot.personById(p.id),
            Person(
              id: p.id,
              fullName: p.fullName,
              gender: p.gender,
              fatherId: p.fatherId,
              motherId: p.motherId,
            ),
          );
        }
        final living = {
          for (final p in original.persons)
            if (p.isLiving) p.id,
        };
        expect(
          c.snapshot.deathDates.where((d) => living.contains(d.personId)),
          isEmpty,
        );
        expect(
          c.snapshot.dateSources.where((d) => living.contains(d.personId)),
          isEmpty,
        );
        expect(c.snapshot.personById(khangId), original.personById(khangId));
      },
    );

    test('mặc định không kèm ảnh, ghi âm của người còn sống', () async {
      final c = await roundTrip();
      expect(c.media.keys, [khangPhoto]);
      expect(c.snapshot.recordings, isEmpty, reason: 'người kể Hòa còn sống');
      final zip = zipOf(await pack(NepnhaMode.relatives));
      expect(zip.findFile(hoaPhoto), isNull);
      expect(zip.findFile(recording), isNull);
    });

    test('chọn kèm thì có ảnh, ghi âm của người còn sống', () async {
      final c = await roundTrip(includeLivingMedia: true);
      expect(c.media.keys, unorderedEquals([khangPhoto, hoaPhoto, recording]));
      expect(c.snapshot.recordings, family().recordings);
    });

    test('mật khẩu tùy chọn: có mật khẩu thì mã hóa', () async {
      final bytes = await pack(NepnhaMode.relatives, password: 'abcdef');
      expect(NepnhaArchiveService.isEncrypted(bytes), isTrue);
      final c = await roundTrip(password: 'abcdef');
      expect(c.mode, NepnhaMode.relatives);
    });
  });
}
