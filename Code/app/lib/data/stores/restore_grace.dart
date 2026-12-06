import 'package:nepnha/data/stores/family_store.dart';
import 'package:nepnha/domain/repositories/media_storage.dart';

const restoreMarkerName = 'restore-grace.txt';

Future<bool> containsRestoreMarker(Stream<Uri> entries) => entries.any(
  (entry) =>
      entry.pathSegments.where((part) => part.isNotEmpty).last ==
      restoreMarkerName,
);

/// Marker bảo vệ media từ lần khôi phục đầu tiên, kể cả marker phiên bản cũ.
abstract interface class RestoreGrace {
  Future<void> start(DateTime now);
  Future<bool> active(DateTime now);
  Future<void> clear();
}

final class InMemoryRestoreGrace implements RestoreGrace {
  bool _started = false;

  @override
  Future<void> start(DateTime now) async => _started = true;

  @override
  Future<bool> active(DateTime now) async => _started;

  @override
  Future<void> clear() async => _started = false;
}

Future<void> cleanUpMediaUnlessGrace({
  required FamilyStore store,
  required MediaStorage media,
  required Future<bool> Function() isProtected,
  required Iterable<String> candidates,
}) async {
  try {
    if (await isProtected()) return;
    await store.cleanUpUnreferencedMedia(media, candidates);
  } catch (_) {
    // Lần khởi động sau sẽ thử lại; không được làm hỏng bootstrap.
  }
}
