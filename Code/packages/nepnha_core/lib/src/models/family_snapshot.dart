import 'package:equatable/equatable.dart';

import 'family.dart';

/// Toàn bộ dữ liệu chữ của một gia đình tại một thời điểm: đầu vào của lõi, sao lưu và tệp .nepnha.
final class FamilySnapshot extends Equatable {
  FamilySnapshot({
    required this.household,
    required List<Person> persons,
    required List<Marriage> marriages,
    required List<DeathDate> deathDates,
    required List<DateSource> dateSources,
    required List<Recording> recordings,
    required this.familyRules,
    required List<CustomRule> customRules,
  }) : persons = List.unmodifiable(persons),
       marriages = List.unmodifiable(marriages),
       deathDates = List.unmodifiable(deathDates),
       dateSources = List.unmodifiable(dateSources),
       recordings = List.unmodifiable(recordings),
       customRules = List.unmodifiable(customRules);

  final Household household;
  final List<Person> persons;
  final List<Marriage> marriages;
  final List<DeathDate> deathDates;
  final List<DateSource> dateSources;
  final List<Recording> recordings;
  final FamilyRules familyRules;
  final List<CustomRule> customRules;

  Person? personById(String id) {
    for (final p in persons) {
      if (p.id == id) return p;
    }
    return null;
  }

  FamilySnapshot copyWith({
    Household? household,
    List<Person>? persons,
    List<Marriage>? marriages,
    List<DeathDate>? deathDates,
    List<DateSource>? dateSources,
    List<Recording>? recordings,
    FamilyRules? familyRules,
    List<CustomRule>? customRules,
  }) => FamilySnapshot(
    household: household ?? this.household,
    persons: persons ?? this.persons,
    marriages: marriages ?? this.marriages,
    deathDates: deathDates ?? this.deathDates,
    dateSources: dateSources ?? this.dateSources,
    recordings: recordings ?? this.recordings,
    familyRules: familyRules ?? this.familyRules,
    customRules: customRules ?? this.customRules,
  );

  @override
  List<Object?> get props => [
    household,
    persons,
    marriages,
    deathDates,
    dateSources,
    recordings,
    familyRules,
    customRules,
  ];
}
