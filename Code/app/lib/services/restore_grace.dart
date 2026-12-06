import 'dart:io';

import 'package:nepnha/app/dependency_injection/media_storage_providers.dart';
import 'package:nepnha/data/stores/restore_grace.dart';
import 'package:nepnha/domain/repositories/media_storage.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'restore_grace.g.dart';

@Riverpod(keepAlive: true)
RestoreGrace restoreGrace(Ref ref) {
  final media = ref.watch(mediaStorageProvider);
  return isInMemoryMediaStorage(media)
      ? InMemoryRestoreGrace()
      : FileRestoreGrace.forMedia(media);
}

/// Marker nằm cạnh family.db. Chỉ cần sự hiện diện để bảo vệ cả marker cũ.
final class FileRestoreGrace implements RestoreGrace {
  FileRestoreGrace(String dataDirectory)
    : _marker = (() async =>
          File('$dataDirectory${Platform.pathSeparator}$restoreMarkerName'));

  FileRestoreGrace.forMedia(MediaStorage media)
    : _marker = (() async {
        // ADR-003: media/ nằm ngay dưới thư mục chứa family.db và marker cũ.
        // Resolve bằng chính kho đang được tiêm, kể cả khi dùng thư mục tùy chọn.
        final location = await media.absolutePath('media/$restoreMarkerName');
        if (location case Ok<String>(:final value)
            when File(value).isAbsolute) {
          final directory = File(value).parent.parent;
          return File(
            '${directory.path}${Platform.pathSeparator}$restoreMarkerName',
          );
        }
        throw StateError('Không xác định được thư mục media.');
      });

  final Future<File> Function() _marker;

  @override
  Future<void> start(DateTime now) async {
    await (await _marker()).create();
  }

  @override
  Future<bool> active(DateTime now) async {
    // Liệt kê thư mục để lỗi quyền đọc đi vào nhánh giữ tệp của cleanup.
    return containsRestoreMarker(
      (await _marker()).parent
          .list(followLinks: false)
          .map((entry) => entry.uri),
    );
  }

  @override
  Future<void> clear() async {
    final file = await _marker();
    if (await file.exists()) await file.delete();
  }
}
