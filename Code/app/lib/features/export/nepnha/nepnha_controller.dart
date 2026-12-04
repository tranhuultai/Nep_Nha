import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography_flutter/cryptography_flutter.dart';
import 'package:file_picker/file_picker.dart';
import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/app/dependency_injection/media_storage_providers.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:share_plus/share_plus.dart';

import '../../../services/nepnha_archive_service.dart';
import '../../family_rules/controller/family_rules_controller.dart';
import 'nepnha_merge.dart';

part 'nepnha_controller.g.dart';

/// Gửi tệp qua bảng chia sẻ của hệ thống (AC5).
typedef NepnhaSharer = Future<void> Function(Uint8List bytes, String fileName);

/// Chọn một tệp và trả nội dung; người dùng hủy → null.
typedef NepnhaPicker = Future<Uint8List?> Function();

/// Đọc nội dung tệp `media/...` trên máy; không có → null, đọc lỗi → ném.
typedef MediaReader = Future<List<int>?> Function(String path);

/// Dịch vụ `.nepnha`; mã hóa, dẫn khóa dùng bản native khi có. Test override.
@riverpod
NepnhaArchiveService nepnhaArchiveService(Ref ref) =>
    NepnhaArchiveService(cryptography: FlutterCryptography.defaultInstance);

@riverpod
NepnhaSharer nepnhaSharer(Ref ref) =>
    (bytes, name) => SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            bytes,
            mimeType: 'application/octet-stream',
            name: name,
          ),
        ],
        fileNameOverrides: [name],
      ),
    );

@riverpod
NepnhaPicker nepnhaPicker(Ref ref) => () async {
  final f = await FilePicker.pickFile();
  return f?.readAsBytes();
};

@riverpod
MediaReader mediaReader(Ref ref) {
  final storage = ref.watch(mediaStorageProvider);
  return (path) async {
    if (!await storage.exists(path)) return null;
    final abs = switch (await storage.absolutePath(path)) {
      Ok(:final value) => value,
      Err(:final failure) => throw StateError('$failure'),
    };
    // shortcut: kho trong bộ nhớ (checkpoint 1) không có tệp thật nên bỏ qua;
    // hết tác dụng khi kho trên đĩa thay hẳn.
    if (abs.startsWith('memory://')) return null;
    return File(abs).readAsBytes();
  };
}

/// Màn Xuất, nhập `.nepnha` (story 8.3). Trạng thái: true = đang xử lý.
@riverpod
class NepnhaController extends _$NepnhaController {
  @override
  bool build() => false;

  /// Tạo tệp rồi mở bảng chia sẻ (AC2, AC3, AC5).
  Future<Result<void>> export(
    NepnhaMode mode, {
    String? password,
    bool includeLivingMedia = false,
  }) => _busy(() async {
    final now = ref.read(familyClockProvider).nowUtc();
    final packed = await ref
        .read(nepnhaArchiveServiceProvider)
        .pack(
          mode: mode,
          snapshot: await ref.read(familyRepositoryProvider).exportSnapshot(),
          readMedia: ref.read(mediaReaderProvider),
          createdAtUtc: now,
          password: password,
          includeLivingMedia: includeLivingMedia,
        );
    switch (packed) {
      case Err(:final failure):
        return Err(failure);
      case Ok(:final value):
        final vn = now.add(const Duration(hours: 7));
        final ymd =
            '${vn.year}-${vn.month.toString().padLeft(2, '0')}-'
            '${vn.day.toString().padLeft(2, '0')}';
        final kind = mode == NepnhaMode.full ? 'sao-luu' : 'gui-ho-hang';
        await ref.read(nepnhaSharerProvider)(
          value,
          'nep-nha-$kind-$ymd.nepnha',
        );
        return const Ok(null);
    }
  });

  /// Chọn tệp để nhập; hủy → `Ok(null)`.
  Future<Result<Uint8List?>> pick() async {
    try {
      return Ok(await ref.read(nepnhaPickerProvider)());
    } catch (e) {
      return Err(Unknown(e));
    }
  }

  /// Mở tệp đã chọn (AC4: sai mật khẩu → `WrongPassword`).
  Future<Result<NepnhaContent>> open(Uint8List bytes, {String? password}) =>
      _busy(
        () => ref
            .read(nepnhaArchiveServiceProvider)
            .unpack(bytes, password: password),
      );

  /// Người nghi trùng giữa tệp và dữ liệu trên máy (chỉ hỏi với "Gửi họ hàng").
  Future<List<MergeCandidate>> candidates(NepnhaContent c) async =>
      c.mode == NepnhaMode.full
      ? const []
      : MergeDetector.find(
          await ref.read(familyRepositoryProvider).exportSnapshot(),
          c.snapshot,
        );

  /// Ghi nội dung vào máy. "Sao lưu của tôi" thay toàn bộ; "Gửi họ hàng" ghép
  /// theo [sameAs] (id trong tệp → id trên máy). Trả số người trong tệp.
  Future<Result<int>> import(
    NepnhaContent c, {
    Map<String, String> sameAs = const {},
  }) => _busy(() async {
    final storage = ref.read(mediaStorageProvider);
    final paths = <String, String>{};
    for (final MapEntry(:key, :value) in c.media.entries) {
      final dot = key.lastIndexOf('.');
      final ext = dot > key.lastIndexOf('/') ? key.substring(dot + 1) : 'bin';
      switch (await storage.saveBytes(value, extension: ext)) {
        case Ok(value: final saved):
          paths[key] = saved;
        case Err(:final failure):
          return Err(failure);
      }
    }
    final repo = ref.read(familyRepositoryProvider);
    final next = c.mode == NepnhaMode.full
        ? remapMedia(c.snapshot, paths)
        : mergeIncoming(
            await repo.exportSnapshot(),
            c.snapshot,
            sameAs: sameAs,
            mediaPath: paths,
          );
    return switch (await repo.replaceAll(next)) {
      Ok() => Ok(c.snapshot.persons.length),
      Err(:final failure) => Err(failure),
    };
  });

  Future<Result<T>> _busy<T>(Future<Result<T>> Function() run) async {
    if (state) return Err(Unknown(StateError('nepnha-dang-xu-ly')));
    state = true;
    try {
      return await run();
    } catch (e) {
      return Err(Unknown(e));
    } finally {
      if (ref.mounted) state = false;
    }
  }
}
