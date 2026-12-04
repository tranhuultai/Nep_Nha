/// Thay phần tử có cùng khóa với [item] tại chỗ, hoặc thêm cuối nếu chưa có.
List<T> upsertBy<T>(List<T> items, T item, Object Function(T) key) {
  final k = key(item);
  final index = items.indexWhere((e) => key(e) == k);
  if (index < 0) return [...items, item];
  return [...items]..[index] = item;
}
