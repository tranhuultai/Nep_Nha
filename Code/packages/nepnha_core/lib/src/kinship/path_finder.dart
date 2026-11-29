import '../models/family_snapshot.dart';
import '../result/failures.dart';
import '../result/result.dart';

/// Tìm đường quan hệ ngắn nhất giữa hai người, ưu tiên huyết thống (thuyết minh §4.6.1).
/// Mỗi bước đi từ người hiện tại sang người kế tiếp.
enum KinshipStep {
  father,
  mother,
  spouse,
  child,
  olderSibling,
  youngerSibling,
  sibling,
}

final class KinshipPathFinder {
  KinshipPathFinder(this._snapshot);

  final FamilySnapshot _snapshot;

  static const _maxSteps = 9;
  static const _maxSpouseSteps = 2;

  // U = lên cha/mẹ, D = xuống con, S = anh chị em, P = vợ/chồng. Danh sách phạm vi đã kiểm (AC3).
  // SD và PSD là chiều ngược của US và USP (cháu ruột, cháu của vợ/chồng) để xưng hô hai chiều (4.2).
  static final _inScope = RegExp(
    r'^(U{0,4}|D{0,4}|S|USD?|USP|P|DP|PU|SD|PSD)$',
  );

  Result<List<KinshipStep>> findPath(String aId, String bId) =>
      switch (findRoute(aId, bId)) {
        Ok(:final value) => Ok([for (final (step, _) in value) step]),
        Err(:final failure) => Err(failure),
      };

  /// Như [findPath] nhưng mỗi bước kèm id người đến (để dựng xưng hô, story 4.2).
  Result<List<(KinshipStep, String)>> findRoute(String aId, String bId) {
    final byId = {for (final p in _snapshot.persons) p.id: p};
    for (final id in [aId, bId]) {
      if (!byId.containsKey(id)) return Err(Unknown('Không có người $id'));
    }

    // Cha mẹ hợp lệ (bỏ liên kết trỏ vào chính mình hoặc người không có).
    String? parent(String? id, String self) =>
        id != null && id != self && byId.containsKey(id) ? id : null;
    final children = <String, List<String>>{};
    final spouses = <String, List<String>>{};
    for (final p in _snapshot.persons) {
      for (final pid in [parent(p.fatherId, p.id), parent(p.motherId, p.id)]) {
        if (pid != null) (children[pid] ??= []).add(p.id);
      }
    }
    for (final m in _snapshot.marriages) {
      if (!byId.containsKey(m.personAId) || !byId.containsKey(m.personBId)) {
        continue;
      }
      (spouses[m.personAId] ??= []).add(m.personBId);
      (spouses[m.personBId] ??= []).add(m.personAId);
    }

    KinshipStep siblingStep(String from, String to) {
      final x = byId[from]!.birthOrder, y = byId[to]!.birthOrder;
      if (x == null || y == null || x == y) return KinshipStep.sibling;
      return y < x ? KinshipStep.olderSibling : KinshipStep.youngerSibling;
    }

    Iterable<(String, KinshipStep)> next(String id) sync* {
      final p = byId[id]!;
      final f = parent(p.fatherId, id), m = parent(p.motherId, id);
      if (f != null) yield (f, KinshipStep.father);
      if (m != null) yield (m, KinshipStep.mother);
      // "Lên cha mẹ rồi xuống con" rút thành một bước anh chị em (AC2).
      final sibs = <String>{
        for (final par in [f, m])
          if (par != null) ...children[par]!,
      }..remove(id);
      for (final s in sibs) {
        yield (s, siblingStep(id, s));
      }
      for (final c in children[id] ?? const <String>[]) {
        yield (c, KinshipStep.child);
      }
      for (final s in spouses[id] ?? const <String>[]) {
        yield (s, KinshipStep.spouse);
      }
    }

    // BFS theo tầng trên trạng thái (người, số bước vợ chồng); cùng độ dài thì ít bước vợ chồng nhất.
    var frontier = [(aId, 0, <(KinshipStep, String)>[])];
    final seen = {'$aId|0'};
    for (var depth = 0; depth <= _maxSteps && frontier.isNotEmpty; depth++) {
      final hits = frontier.where((s) => s.$1 == bId).toList()
        ..sort((x, y) => x.$2.compareTo(y.$2));
      if (hits.isNotEmpty) {
        final path = hits.first.$3;
        final shape = path
            .map(
              (s) => switch (s.$1) {
                KinshipStep.father || KinshipStep.mother => 'U',
                KinshipStep.child => 'D',
                KinshipStep.spouse => 'P',
                _ => 'S',
              },
            )
            .join();
        return _inScope.hasMatch(shape)
            ? Ok(path)
            : const Err(OutOfScopeKinship());
      }
      final nextFrontier = <(String, int, List<(KinshipStep, String)>)>[];
      for (final (id, k, path) in frontier) {
        for (final (to, step) in next(id)) {
          final k2 = step == KinshipStep.spouse ? k + 1 : k;
          if (k2 > _maxSpouseSteps || !seen.add('$to|$k2')) continue;
          nextFrontier.add((to, k2, [...path, (step, to)]));
        }
      }
      frontier = nextFrontier;
    }
    return const Err(OutOfScopeKinship());
  }
}
