import 'package:equatable/equatable.dart';

import 'dates.dart';

/// Bậc nguồn: A văn bản nhà nước; B sách được cấp phép, tạp chí khoa học; C báo chí; D web.
/// Chỉ A, B đủ để phát hành thẻ (BR-08).
enum SourceTier { a, b, c, d }

final class Source extends Equatable {
  const Source({
    required this.id,
    required this.tier,
    required this.title,
    required this.publisher,
    this.year,
  });

  final String id;
  final SourceTier tier;
  final String title;
  final String publisher;
  final int? year;

  Source copyWith({
    String? id,
    SourceTier? tier,
    String? title,
    String? publisher,
    int? year,
  }) => Source(
    id: id ?? this.id,
    tier: tier ?? this.tier,
    title: title ?? this.title,
    publisher: publisher ?? this.publisher,
    year: year ?? this.year,
  );

  @override
  List<Object?> get props => [id, tier, title, publisher, year];
}

/// Trích dẫn một nguồn kèm vị trí (trang, mục).
final class Citation extends Equatable {
  const Citation({required this.source, required this.locator});

  final Source source;
  final String locator;

  Citation copyWith({Source? source, String? locator}) =>
      Citation(source: source ?? this.source, locator: locator ?? this.locator);

  @override
  List<Object?> get props => [source, locator];
}

final class Revision extends Equatable {
  const Revision({required this.date, required this.summary, this.by});

  final SolarDate date;
  final String summary;
  final String? by;

  Revision copyWith({SolarDate? date, String? summary, String? by}) => Revision(
    date: date ?? this.date,
    summary: summary ?? this.summary,
    by: by ?? this.by,
  );

  @override
  List<Object?> get props => [date, summary, by];
}

/// Thẻ tra cứu (ADR-017). Nội dung do nhóm soạn; ứng dụng chỉ đọc thẻ đã qua cổng phát hành.
final class Card extends Equatable {
  Card({
    required this.id,
    required this.topic,
    required this.title,
    required this.answer,
    required this.author,
    this.reviewedBy,
    required List<Citation> citations,
    required List<String> sampleQuestions,
    this.regionalNotes,
    required List<Revision> revisions,
  }) : citations = List.unmodifiable(citations),
       sampleQuestions = List.unmodifiable(sampleQuestions),
       revisions = List.unmodifiable(revisions);

  final String id;
  final String topic;
  final String title;
  final String answer;
  final String author;
  final String? reviewedBy;
  final List<Citation> citations;
  final List<String> sampleQuestions;
  final String? regionalNotes;
  final List<Revision> revisions;

  Card copyWith({
    String? id,
    String? topic,
    String? title,
    String? answer,
    String? author,
    String? reviewedBy,
    List<Citation>? citations,
    List<String>? sampleQuestions,
    String? regionalNotes,
    List<Revision>? revisions,
  }) => Card(
    id: id ?? this.id,
    topic: topic ?? this.topic,
    title: title ?? this.title,
    answer: answer ?? this.answer,
    author: author ?? this.author,
    reviewedBy: reviewedBy ?? this.reviewedBy,
    citations: citations ?? this.citations,
    sampleQuestions: sampleQuestions ?? this.sampleQuestions,
    regionalNotes: regionalNotes ?? this.regionalNotes,
    revisions: revisions ?? this.revisions,
  );

  @override
  List<Object?> get props => [
    id,
    topic,
    title,
    answer,
    author,
    reviewedBy,
    citations,
    sampleQuestions,
    regionalNotes,
    revisions,
  ];
}

/// Mẫu văn khấn: [body] là lời nguyên văn từ nguồn bậc B, có chỗ trống như `{{danh_xung}}` (ADR-017).
final class RitualTemplate extends Equatable {
  RitualTemplate({
    required this.id,
    required this.title,
    required this.occasion,
    required this.body,
    required List<Citation> citations,
    required this.author,
    this.reviewedBy,
  }) : citations = List.unmodifiable(citations);

  final String id;
  final String title;
  final String occasion;
  final String body;
  final List<Citation> citations;
  final String author;
  final String? reviewedBy;

  RitualTemplate copyWith({
    String? id,
    String? title,
    String? occasion,
    String? body,
    List<Citation>? citations,
    String? author,
    String? reviewedBy,
  }) => RitualTemplate(
    id: id ?? this.id,
    title: title ?? this.title,
    occasion: occasion ?? this.occasion,
    body: body ?? this.body,
    citations: citations ?? this.citations,
    author: author ?? this.author,
    reviewedBy: reviewedBy ?? this.reviewedBy,
  );

  @override
  List<Object?> get props => [
    id,
    title,
    occasion,
    body,
    citations,
    author,
    reviewedBy,
  ];
}
