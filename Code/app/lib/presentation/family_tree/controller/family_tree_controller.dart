import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'family_tree_controller.g.dart';

enum TreeMode { generation, branch }

/// Một nhóm trong danh sách lồng: tiêu đề (đời hoặc nhánh) và người trong nhóm.
typedef TreeGroup = ({
  String key,
  int? generation,
  String? branch,
  List<FamilyNode> nodes,
});

typedef TreeData = ({FamilySnapshot snapshot, FamilyGraph graph});

/// Gia phả đã dựng, cập nhật khi dữ liệu đổi.
@riverpod
Stream<TreeData> familyTreeData(Ref ref) => ref
    .watch(familyReaderProvider)
    .watch()
    .map((s) => (snapshot: s, graph: FamilyGraph.build(s)));

/// Chế độ xem (2.6 AC1).
@riverpod
class FamilyTreeMode extends _$FamilyTreeMode {
  @override
  TreeMode build() => TreeMode.generation;

  void set(TreeMode m) => state = m;
}

/// Nhóm theo đời (bề trên trước) hoặc theo nhánh; người trong nhóm theo năm sinh rồi thứ tự sinh.
List<TreeGroup> groupTree(FamilyGraph g, TreeMode mode) {
  int byAge(FamilyNode a, FamilyNode b) {
    final ya = a.person.birthYear ?? 9999, yb = b.person.birthYear ?? 9999;
    if (ya != yb) return ya.compareTo(yb);
    return (a.person.birthOrder ?? 99).compareTo(b.person.birthOrder ?? 99);
  }

  final groups = <String, List<FamilyNode>>{};
  for (final n in g.nodes) {
    final k = mode == TreeMode.generation ? '${n.generation ?? 'x'}' : n.branch;
    (groups[k] ??= []).add(n);
  }
  final keys = groups.keys.toList()
    ..sort((a, b) {
      if (mode == TreeMode.branch) return a.compareTo(b);
      final ia = int.tryParse(a), ib = int.tryParse(b);
      if (ia == null) return 1; // "chưa rõ đời" cuối cùng
      if (ib == null) return -1;
      return ib.compareTo(ia);
    });
  return [
    for (final k in keys)
      (
        key: k,
        generation: mode == TreeMode.generation ? int.tryParse(k) : null,
        branch: mode == TreeMode.branch ? k : null,
        nodes: groups[k]!..sort(byAge),
      ),
  ];
}

/// Vợ/chồng của [id] theo thứ tự hôn nhân.
List<Person> spousesOf(FamilySnapshot s, String id) {
  final ms =
      s.marriages.where((m) => m.personAId == id || m.personBId == id).toList()
        ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
  return [
    for (final m in ms)
      ?s.personById(m.personAId == id ? m.personBId : m.personAId),
  ];
}
