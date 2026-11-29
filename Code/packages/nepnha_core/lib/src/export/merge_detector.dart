import 'package:equatable/equatable.dart';

import '../models/family.dart';
import '../models/family_snapshot.dart';
import '../qa/text_normalizer.dart';

enum MergeConfidence { sameId, probable }

/// Đề xuất ghép hai bản ghi; không bên nào bị đổi (ADR-014: người dùng tự quyết).
final class MergeCandidate extends Equatable {
  const MergeCandidate({
    required this.local,
    required this.incoming,
    required this.confidence,
  });

  final Person local;
  final Person incoming;
  final MergeConfidence confidence;

  @override
  List<Object?> get props => [local, incoming, confidence];
}

/// Phát hiện người nghi trùng khi nhập bản chia sẻ. Thuần hàm, không ghi gì.
abstract final class MergeDetector {
  static List<MergeCandidate> find(
    FamilySnapshot local,
    FamilySnapshot incoming,
  ) {
    final localNames = {for (final p in local.persons) p.id: p.fullName};
    final incomingNames = {for (final p in incoming.persons) p.id: p.fullName};
    final result = <MergeCandidate>[];
    for (final l in local.persons) {
      for (final i in incoming.persons) {
        final confidence = l.id == i.id
            ? MergeConfidence.sameId
            : _probable(l, localNames, i, incomingNames)
            ? MergeConfidence.probable
            : null;
        if (confidence != null) {
          result.add(
            MergeCandidate(local: l, incoming: i, confidence: confidence),
          );
        }
      }
    }
    return result;
  }

  static bool _probable(
    Person l,
    Map<String, String> lNames,
    Person i,
    Map<String, String> iNames,
  ) {
    if (l.isUnknownName || i.isUnknownName) return false;
    final name = TextNormalizer.plain(l.fullName);
    if (name.isEmpty || name != TextNormalizer.plain(i.fullName)) return false;
    if (l.birthYear != null &&
        i.birthYear != null &&
        l.birthYear != i.birthYear) {
      return false;
    }
    final father = _compare(l.fatherId, lNames, i.fatherId, iNames);
    final mother = _compare(l.motherId, lNames, i.motherId, iNames);
    if (father == false || mother == false) return false;
    if (l.birthYear != null && i.birthYear != null) return true;
    return father == true || mother == true;
  }

  /// true: cùng tên; false: cùng có tên nhưng khác; null: thiếu thông tin một bên.
  static bool? _compare(
    String? lId,
    Map<String, String> lNames,
    String? iId,
    Map<String, String> iNames,
  ) {
    final a = lId == null ? '' : TextNormalizer.plain(lNames[lId] ?? '');
    final b = iId == null ? '' : TextNormalizer.plain(iNames[iId] ?? '');
    if (a.isEmpty || b.isEmpty) return null;
    return a == b;
  }
}
