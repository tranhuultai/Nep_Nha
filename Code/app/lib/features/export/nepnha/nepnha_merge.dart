import 'package:nepnha_core/nepnha_core.dart';
import 'package:uuid/uuid.dart';

/// Ghép bản "Gửi họ hàng" [incoming] vào dữ liệu trên máy [local] (AC4).
///
/// [sameAs]: id người trong tệp → id người trên máy mà người dùng đã chọn gộp
/// (từ `MergeDetector`). Người đã gộp giữ bản ghi trên máy, chỉ điền thêm các
/// trường còn trống. Người khác được thêm mới; id trùng mà không gộp thì đổi
/// id mới. [mediaPath] đổi đường dẫn media trong tệp sang đường dẫn đã lưu
/// trên máy. Nhà, nếp nhà và quy tắc riêng giữ của máy này.
FamilySnapshot mergeIncoming(
  FamilySnapshot local,
  FamilySnapshot incoming, {
  required Map<String, String> sameAs,
  required Map<String, String> mediaPath,
  String Function()? newId,
}) {
  final id = newId ?? const Uuid().v4;
  final localPersons = {for (final p in local.persons) p.id: p};
  final usedLocal = <String>{};
  final ids = <String, String>{};
  for (final p in incoming.persons) {
    final target = sameAs[p.id];
    if (target != null &&
        localPersons.containsKey(target) &&
        usedLocal.add(target)) {
      ids[p.id] = target;
    } else {
      ids[p.id] = localPersons.containsKey(p.id) ? id() : p.id;
    }
  }
  String? mapId(String? v) => v == null ? null : ids[v];
  String? media(String? v) => v == null ? null : mediaPath[v];

  final persons = <String, Person>{...localPersons};
  for (final p in incoming.persons) {
    final to = ids[p.id]!;
    final mine = localPersons[to];
    if (mine != null) {
      persons[to] = mine.copyWith(
        fatherId: mine.fatherId ?? mapId(p.fatherId),
        motherId: mine.motherId ?? mapId(p.motherId),
        birthOrder: mine.birthOrder ?? p.birthOrder,
        birthYear: mine.birthYear ?? p.birthYear,
        hometown: mine.hometown ?? p.hometown,
        burialPlace: mine.burialPlace ?? p.burialPlace,
        biography: mine.biography ?? p.biography,
        photoPath: mine.photoPath ?? media(p.photoPath),
      );
    } else {
      persons[to] = Person(
        id: to,
        fullName: p.fullName,
        isUnknownName: p.isUnknownName,
        gender: p.gender,
        fatherId: mapId(p.fatherId),
        motherId: mapId(p.motherId),
        birthOrder: p.birthOrder,
        birthYear: p.birthYear,
        hometown: p.hometown,
        burialPlace: p.burialPlace,
        biography: p.biography,
        photoPath: media(p.photoPath),
        isLiving: p.isLiving,
        needsInfo: p.needsInfo,
      );
    }
  }

  String pair(String a, String b) => a.compareTo(b) < 0 ? '$a|$b' : '$b|$a';
  final marriageIds = {for (final m in local.marriages) m.id};
  final pairs = {
    for (final m in local.marriages) pair(m.personAId, m.personBId),
  };
  final marriages = [...local.marriages];
  for (final m in incoming.marriages) {
    final a = ids[m.personAId];
    final b = ids[m.personBId];
    if (a == null || b == null || a == b || !pairs.add(pair(a, b))) continue;
    final mid = marriageIds.add(m.id) ? m.id : id();
    marriageIds.add(mid);
    marriages.add(m.copyWith(id: mid, personAId: a, personBId: b));
  }

  final dated = {for (final d in local.deathDates) d.personId};
  final deathDates = [
    ...local.deathDates,
    for (final d in incoming.deathDates)
      if (ids[d.personId] case final to? when dated.add(to))
        d.copyWith(personId: to),
  ];

  final sourceIds = {for (final s in local.dateSources) s.id};
  final sourceKeys = {
    for (final s in local.dateSources) '${s.personId}|${s.kind}|${s.note}',
  };
  final dateSources = [...local.dateSources];
  for (final s in incoming.dateSources) {
    final to = ids[s.personId];
    if (to == null || !sourceKeys.add('$to|${s.kind}|${s.note}')) continue;
    final sid = sourceIds.add(s.id) ? s.id : id();
    sourceIds.add(sid);
    dateSources.add(s.copyWith(id: sid, personId: to));
  }

  final recordingIds = {for (final r in local.recordings) r.id};
  final recordings = [...local.recordings];
  for (final r in incoming.recordings) {
    final teller = ids[r.tellerId];
    final subject = ids[r.subjectId];
    final path = mediaPath[r.filePath];
    if (teller == null || subject == null || path == null) continue;
    if (!recordingIds.add(r.id)) continue; // cùng bản ghi âm đã có trên máy
    recordings.add(
      r.copyWith(tellerId: teller, subjectId: subject, filePath: path),
    );
  }

  return local.copyWith(
    persons: persons.values.toList(),
    marriages: marriages,
    deathDates: deathDates,
    dateSources: dateSources,
    recordings: recordings,
  );
}

/// Đổi đường dẫn media trong bản sao lưu đầy đủ sang đường dẫn đã lưu trên máy.
FamilySnapshot remapMedia(FamilySnapshot s, Map<String, String> mediaPath) =>
    s.copyWith(
      persons: [
        for (final p in s.persons)
          p.photoPath == null
              ? p
              : p.copyWith(photoPath: mediaPath[p.photoPath] ?? p.photoPath),
      ],
      recordings: [
        for (final r in s.recordings)
          r.copyWith(filePath: mediaPath[r.filePath] ?? r.filePath),
      ],
    );
