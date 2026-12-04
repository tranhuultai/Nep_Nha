/// Kiểm dữ liệu YAML theo tập con JSON Schema mà content/schema/*.schema.json dùng (ADR-017).
/// Từ khóa ràng buộc ngoài tập hỗ trợ là lỗi, không bỏ qua lặng lẽ.
const _annotations = {r'$schema', r'$id', 'title', 'description'};
const _constraints = {
  'type',
  'required',
  'properties',
  'additionalProperties',
  'items',
  'enum',
  'minLength',
  'minItems',
  'pattern',
};
const _types = {'object', 'array', 'string', 'integer'};

/// Lỗi của chính schema: từ khóa lạ, kiểu lạ, additionalProperties không phải bool.
List<String> schemaProblems(Object? schema, [String path = r'$']) {
  if (schema is! Map) return ['$path: schema phải là object'];
  final out = <String>[];
  for (final k in schema.keys) {
    if (!_annotations.contains(k) && !_constraints.contains(k)) {
      out.add('$path: từ khóa schema không hỗ trợ "$k"');
    }
  }
  final type = schema['type'];
  if (type != null && !_types.contains(type)) {
    out.add('$path: kiểu schema không hỗ trợ "$type"');
  }
  final extra = schema['additionalProperties'];
  if (extra != null && extra is! bool) {
    out.add('$path: additionalProperties chỉ hỗ trợ true/false');
  }
  final props = schema['properties'];
  if (props is Map) {
    props.forEach((k, v) => out.addAll(schemaProblems(v, '$path.$k')));
  }
  if (schema['items'] != null) {
    out.addAll(schemaProblems(schema['items'], '$path[]'));
  }
  return out;
}

/// Lỗi của [value] so với [schema] đã qua [schemaProblems]; mỗi lỗi dạng "sources[0].tier: lý do".
List<String> validate(Object? value, Map schema) {
  final out = <String>[];
  _check(value, schema, '', out);
  return out;
}

String _typeName(Object? v) => switch (v) {
  null => 'null',
  Map() => 'object',
  List() => 'array',
  String() => 'string',
  int() => 'integer',
  _ => '${v.runtimeType}',
};

void _check(Object? v, Map s, String path, List<String> out) {
  void err(String m) => out.add(path.isEmpty ? m : '$path: $m');
  String key(Object? k) => path.isEmpty ? '$k' : '$path.$k';

  final type = s['type'];
  if (type != null && _typeName(v) != type) {
    err('phải là $type, gặp ${_typeName(v)}');
    return;
  }
  final allowed = s['enum'];
  if (allowed is List && !allowed.contains(v)) {
    err('phải là một trong $allowed, gặp "$v"');
  }
  if (v is String) {
    final min = s['minLength'];
    if (min is int && v.length < min) err('không được ngắn hơn $min ký tự');
    final pattern = s['pattern'];
    if (pattern is String && !RegExp(pattern).hasMatch(v)) {
      err('"$v" không khớp mẫu $pattern');
    }
  } else if (v is List) {
    final min = s['minItems'];
    if (min is int && v.length < min) err('cần ít nhất $min phần tử');
    final items = s['items'];
    if (items is Map) {
      for (var i = 0; i < v.length; i++) {
        _check(v[i], items, '$path[$i]', out);
      }
    }
  } else if (v is Map) {
    final props = s['properties'];
    for (final k in (s['required'] as List? ?? const [])) {
      if (!v.containsKey(k)) out.add('${key(k)}: thiếu trường bắt buộc');
    }
    for (final k in v.keys) {
      final sub = props is Map ? props[k] : null;
      if (sub is Map) {
        _check(v[k], sub, key(k), out);
      } else if (s['additionalProperties'] == false) {
        out.add('${key(k)}: khóa không được phép');
      }
    }
  }
}
