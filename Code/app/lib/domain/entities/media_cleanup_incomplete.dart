/// Nguyên nhân (`Unknown.cause`) khi bản ghi đã xóa nhưng dọn tệp media chưa xong.
///
/// [failedPaths] là các tệp xóa lỗi (không trùng); chúng thành tệp mồ côi,
/// dữ liệu không còn tham chiếu tới.
final class MediaCleanupIncomplete {
  const MediaCleanupIncomplete(this.failedPaths);

  /// Đường dẫn tương đối các tệp chưa xóa được.
  final List<String> failedPaths;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! MediaCleanupIncomplete) return false;
    if (other.failedPaths.length != failedPaths.length) return false;
    for (var i = 0; i < failedPaths.length; i++) {
      if (other.failedPaths[i] != failedPaths[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(failedPaths);

  @override
  String toString() =>
      'MediaCleanupIncomplete(chưa xóa được: ${failedPaths.join(', ')})';
}
