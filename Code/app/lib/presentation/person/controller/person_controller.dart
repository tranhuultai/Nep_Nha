import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/app/dependency_injection/media_storage_providers.dart';
import 'package:nepnha/app/dependency_injection/person_providers.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:uuid/uuid.dart';

part 'person_controller.g.dart';

/// Quan hệ thêm nhanh (2.7 AC2): đường đi từ người được chọn và giới của người mới.
enum QuickRelation {
  father('Bố', [RelativeStep.father], Gender.male),
  mother('Mẹ', [RelativeStep.mother], Gender.female),
  paternalGrandfather('Ông nội', [
    RelativeStep.father,
    RelativeStep.father,
  ], Gender.male),
  paternalGrandmother('Bà nội', [
    RelativeStep.father,
    RelativeStep.mother,
  ], Gender.female),
  maternalGrandfather('Ông ngoại', [
    RelativeStep.mother,
    RelativeStep.father,
  ], Gender.male),
  maternalGrandmother('Bà ngoại', [
    RelativeStep.mother,
    RelativeStep.mother,
  ], Gender.female),
  olderBrother('Anh', [RelativeStep.father, RelativeStep.child], Gender.male),
  olderSister('Chị', [RelativeStep.father, RelativeStep.child], Gender.female),
  younger('Em', [RelativeStep.father, RelativeStep.child], Gender.unknown),
  child('Con', [RelativeStep.child], Gender.unknown),
  grandchild('Cháu', [RelativeStep.child, RelativeStep.child], Gender.unknown),
  spouse('Vợ/chồng', [RelativeStep.spouse], null);

  const QuickRelation(this.label, this.steps, this.gender);

  final String label;
  final List<RelativeStep> steps;

  /// null: theo lõi (vợ/chồng khác giới người được chọn).
  final Gender? gender;
}

/// Gia phả hiện tại cho màn hồ sơ.
@riverpod
Stream<FamilySnapshot> personFamily(Ref ref) =>
    ref.watch(familyReaderProvider).watch();

/// Thao tác ghi của màn hồ sơ và thêm nhanh. Lỗi trả `Result`, không ném (ADR-006).
@riverpod
PersonActions personActions(Ref ref) => PersonActions(ref);

class PersonActions {
  PersonActions(this._ref);

  final Ref _ref;
  static const _uuid = Uuid();

  String newId() => _uuid.v4();

  Future<Result<void>> save(Person p) =>
      _ref.read(personRepositoryProvider).save(p);

  Future<Result<void>> delete(String id) =>
      _ref.read(personRepositoryProvider).delete(id);

  Future<Result<void>> addSpouse(FamilySnapshot s, String a, String b) {
    final prior = s.marriages
        .where((m) => m.personAId == a || m.personBId == a)
        .length;
    return _ref
        .read(personRepositoryProvider)
        .saveMarriage(
          Marriage(
            id: newId(),
            personAId: a,
            personBId: b,
            orderIndex: prior + 1,
          ),
        );
  }

  Future<Result<void>> removeMarriage(String id) =>
      _ref.read(personRepositoryProvider).deleteMarriage(id);

  /// Lưu ảnh vào kho media, trả `media/...`.
  Future<Result<String>> savePhoto(List<int> bytes, String extension) =>
      _ref.read(mediaStorageProvider).saveBytes(bytes, extension: extension);

  /// Thêm nhanh (TC07): tạo người trung gian "chưa rõ tên" khi thiếu, ghi một lần
  /// bằng `replaceAll` để không có trạng thái dở dang. Trả id người mới.
  Future<Result<String>> quickAdd(
    String fromId,
    QuickRelation rel, {
    String name = '',
  }) async {
    final repo = _ref.read(familyRepositoryProvider);
    final s = repo.snapshot();
    final planned = FamilyGraph.build(s)
        .planAddRelative(fromId, rel.steps, newId: newId);
    if (planned case Err(:final failure)) return Err(failure);
    final plan = (planned as Ok<AddRelativePlan>).value;
    final trimmed = name.trim();
    Person finish(Person p) {
      if (p.id != plan.targetId) return p;
      var t = p;
      if (rel.gender != null) t = t.copyWith(gender: rel.gender);
      if (trimmed.isNotEmpty) {
        t = t.copyWith(fullName: trimmed, isUnknownName: false);
      }
      return t;
    }

    final updates = {for (final p in plan.update) p.id: p};
    final next = s.copyWith(
      persons: [
        for (final p in s.persons) updates[p.id] ?? p,
        for (final p in plan.create) finish(p),
      ],
      marriages: [...s.marriages, ...plan.marriages],
    );
    final r = await repo.replaceAll(next);
    return switch (r) {
      Ok() => Ok(plan.targetId),
      Err(:final failure) => Err(failure),
    };
  }
}
