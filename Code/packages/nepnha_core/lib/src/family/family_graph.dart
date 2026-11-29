import '../models/family.dart';
import '../models/family_snapshot.dart';
import '../result/failures.dart';
import '../result/result.dart';

/// Gia phả là đồ thị: mỗi người trỏ tới cha, mẹ; vợ chồng là cạnh riêng (thuyết minh §4.6.1).

enum RelativeStep { father, mother, spouse, child }

enum FamilyIssueKind { selfParent, cycle, danglingParent }

final class FamilyIssue {
  const FamilyIssue(this.personId, this.kind);

  final String personId;
  final FamilyIssueKind kind;
}

final class FamilyNode {
  const FamilyNode({
    required this.person,
    required this.generation,
    required this.branch,
    required this.needsInfo,
  });

  final Person person;

  /// So với người is_self: tổ tiên dương, con cháu âm; null nếu không tính được.
  final int? generation;
  final String branch;
  final bool needsInfo;
}

final class AddRelativePlan {
  const AddRelativePlan({
    required this.create,
    required this.update,
    required this.marriages,
    required this.targetId,
  });

  final List<Person> create;
  final List<Person> update;
  final List<Marriage> marriages;
  final String targetId;
}

final class FamilyGraph {
  FamilyGraph._(
    this._snapshot,
    this.nodes,
    this._byId,
    this.selfId,
    this.issues,
  );

  final FamilySnapshot _snapshot;
  final List<FamilyNode> nodes;
  final Map<String, FamilyNode> _byId;
  final String? selfId;
  final List<FamilyIssue> issues;

  FamilyNode? node(String id) => _byId[id];

  /// Thuần, không ném exception: dữ liệu lỗi được bỏ liên kết và ghi vào [issues].
  static FamilyGraph build(FamilySnapshot snapshot) {
    final people = {for (final p in snapshot.persons) p.id: p};
    final issues = <FamilyIssue>[];

    // Liên kết cha/mẹ hợp lệ.
    final fatherOf = <String, String>{};
    final motherOf = <String, String>{};
    for (final p in snapshot.persons) {
      for (final (pid, target) in [
        (p.fatherId, fatherOf),
        (p.motherId, motherOf),
      ]) {
        if (pid == null) continue;
        if (pid == p.id) {
          issues.add(FamilyIssue(p.id, FamilyIssueKind.selfParent));
        } else if (!people.containsKey(pid)) {
          issues.add(FamilyIssue(p.id, FamilyIssueKind.danglingParent));
        } else {
          target[p.id] = pid;
        }
      }
    }

    // Cắt vòng cha-con (DFS tô màu); mỗi liên kết gây vòng bị bỏ.
    final state = <String, int>{};
    void dfs(String id) {
      state[id] = 1;
      for (final map in [fatherOf, motherOf]) {
        final parent = map[id];
        if (parent == null) continue;
        final s = state[parent] ?? 0;
        if (s == 1) {
          issues.add(FamilyIssue(id, FamilyIssueKind.cycle));
          map.remove(id);
        } else if (s == 0) {
          dfs(parent);
        }
      }
      state[id] = 2;
    }

    for (final p in snapshot.persons) {
      if ((state[p.id] ?? 0) == 0) dfs(p.id);
    }

    // Cạnh: (kề, chênh đời) — cha mẹ +1, con -1, vợ chồng 0.
    final adj = <String, List<(String, int)>>{};
    final children = <String, List<String>>{};
    final spouses = <String, List<String>>{};
    void edge(String a, String b, int d) => (adj[a] ??= []).add((b, d));
    for (final c in snapshot.persons) {
      for (final pid in [fatherOf[c.id], motherOf[c.id]]) {
        if (pid == null) continue;
        edge(c.id, pid, 1);
        edge(pid, c.id, -1);
        (children[pid] ??= []).add(c.id);
      }
    }
    for (final m in snapshot.marriages) {
      if (!people.containsKey(m.personAId) ||
          !people.containsKey(m.personBId)) {
        continue;
      }
      edge(m.personAId, m.personBId, 0);
      edge(m.personBId, m.personAId, 0);
      (spouses[m.personAId] ??= []).add(m.personBId);
      (spouses[m.personBId] ??= []).add(m.personAId);
    }

    String? selfId;
    for (final p in snapshot.persons) {
      if (p.isSelf) {
        selfId = p.id;
        break;
      }
    }

    final gen = <String, int>{};
    if (selfId != null) {
      gen[selfId] = 0;
      final queue = <String>[selfId];
      for (var i = 0; i < queue.length; i++) {
        final cur = queue[i];
        for (final (next, d) in adj[cur] ?? const <(String, int)>[]) {
          if (gen.containsKey(next)) continue;
          gen[next] = gen[cur]! + d;
          queue.add(next);
        }
      }
    }

    // Nhánh: hậu duệ của cùng một người con của cặp gốc.
    bool hasParents(String id) =>
        fatherOf.containsKey(id) || motherOf.containsKey(id);
    bool isInLaw(String id) =>
        !hasParents(id) && (spouses[id] ?? const []).any(hasParents);
    bool isRoot(String id) => !hasParents(id) && !isInLaw(id);

    final branchOf = <String, String>{};
    final visiting = <String>{};
    String branch(String id) {
      final known = branchOf[id];
      if (known != null) return known;
      if (!visiting.add(id)) return id; // vòng qua vợ/chồng: chặn treo
      String result;
      if (isRoot(id)) {
        // Cặp gốc chung một nhãn: id nhỏ nhất trong cặp.
        result = id;
        for (final s in spouses[id] ?? const <String>[]) {
          if (isRoot(s) && s.compareTo(result) < 0) result = s;
        }
      } else if (isInLaw(id)) {
        result = branch(spouses[id]!.firstWhere(hasParents));
      } else {
        final f = fatherOf[id];
        final m = motherOf[id];
        // Theo bên thuộc nhà (không phải dâu/rể); cả hai thuộc nhà thì theo cha.
        final String chosen;
        if (f != null && !isInLaw(f)) {
          chosen = f;
        } else if (m != null && !isInLaw(m)) {
          chosen = m;
        } else {
          chosen = (f ?? m)!;
        }
        result = isRoot(chosen) ? id : branch(chosen);
      }
      visiting.remove(id);
      return branchOf[id] = result;
    }

    final lunarKnown = {
      for (final d in snapshot.deathDates)
        if (d.lunarDate != null) d.personId,
    };
    final nodes = <FamilyNode>[];
    final byId = <String, FamilyNode>{};
    for (final p in snapshot.persons) {
      final missing =
          !p.isLiving &&
          (!lunarKnown.contains(p.id) ||
              (p.hometown == null || p.hometown!.isEmpty));
      final n = FamilyNode(
        person: p,
        generation: gen[p.id],
        branch: branch(p.id),
        needsInfo: p.needsInfo || missing,
      );
      nodes.add(n);
      byId[p.id] = n;
    }
    return FamilyGraph._(
      snapshot,
      List.unmodifiable(nodes),
      byId,
      selfId,
      List.unmodifiable(issues),
    );
  }

  /// Kế hoạch thêm người thân theo đường [path] từ [fromId]; tạo người trung gian chưa rõ tên.
  /// Không sửa snapshot gốc.
  Result<AddRelativePlan> planAddRelative(
    String fromId,
    List<RelativeStep> path, {
    String Function()? newId,
  }) {
    final from = _byId[fromId];
    if (from == null) return Err(Unknown('Không có người $fromId'));

    final used = {for (final p in _snapshot.persons) p.id};
    var counter = 0;
    String nextId() {
      if (newId != null) return newId();
      String id;
      do {
        id = 'new-${DateTime.now().microsecondsSinceEpoch}-${counter++}';
      } while (used.contains(id));
      used.add(id);
      return id;
    }

    final work = <String, Person>{
      fromId: from.person,
    }; // trạng thái mới nhất của người đã chạm tới
    final createdIds = <String>[];
    final touchedExisting = <String>[];
    final marriages = <Marriage>[];

    void put(Person p) {
      work[p.id] = p;
      if (!createdIds.contains(p.id) && !touchedExisting.contains(p.id)) {
        touchedExisting.add(p.id);
      }
    }

    Person fresh(Gender g) {
      final p = Person(
        id: nextId(),
        fullName: '',
        isUnknownName: true,
        gender: g,
        needsInfo: true,
      );
      createdIds.add(p.id);
      work[p.id] = p;
      return p;
    }

    var cur = from.person;
    for (final step in path) {
      cur = work[cur.id] ?? cur;
      final isNew = createdIds.contains(cur.id);
      switch (step) {
        case RelativeStep.father:
        case RelativeStep.mother:
          final male = step == RelativeStep.father;
          final existing = male ? cur.fatherId : cur.motherId;
          final ex = existing == null ? null : _byId[existing]?.person;
          if (ex != null && existing != cur.id) {
            cur = work[ex.id] ?? ex;
          } else {
            final p = fresh(male ? Gender.male : Gender.female);
            final withLink = male
                ? cur.copyWith(fatherId: p.id)
                : cur.copyWith(motherId: p.id);
            if (isNew) {
              work[cur.id] = withLink;
            } else {
              put(withLink);
            }
            cur = p;
          }
        case RelativeStep.spouse:
          // Vợ/chồng và con luôn là người mới (một người có thể có nhiều); cha/mẹ thì duy nhất.
          final p = fresh(switch (cur.gender) {
            Gender.male => Gender.female,
            Gender.female => Gender.male,
            Gender.unknown => Gender.unknown,
          });
          final prior = _snapshot.marriages
              .where((m) => m.personAId == cur.id || m.personBId == cur.id)
              .length;
          marriages.add(
            Marriage(
              id: nextId(),
              personAId: cur.id,
              personBId: p.id,
              orderIndex: prior + 1,
            ),
          );
          cur = p;
        case RelativeStep.child:
          final p = fresh(Gender.unknown);
          work[p.id] = cur.gender == Gender.female
              ? p.copyWith(motherId: cur.id)
              : p.copyWith(fatherId: cur.id);
          cur = work[p.id]!;
      }
    }

    return Ok(
      AddRelativePlan(
        create: [for (final id in createdIds) work[id]!],
        update: [for (final id in touchedExisting) work[id]!],
        marriages: marriages,
        targetId: cur.id,
      ),
    );
  }
}
