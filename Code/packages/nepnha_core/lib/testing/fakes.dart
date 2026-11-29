/// Bản giả của các port lõi, dùng chung cho test của TV1 và TV2 cho tới khi có adapter thật.
library;

import '../nepnha_core.dart';

final class FakeFamilyReader implements FamilyReader {
  FakeFamilyReader(this._snapshot);

  final FamilySnapshot _snapshot;

  @override
  FamilySnapshot snapshot() => _snapshot;

  @override
  Stream<FamilySnapshot> watch() => Stream.value(_snapshot);
}

final class FakeContentReader implements ContentReader {
  FakeContentReader({
    required Map<String, Card> cards,
    required List<FtsHit> hits,
  }) : _cards = Map.unmodifiable(cards),
       _hits = List.unmodifiable(hits);

  final Map<String, Card> _cards;
  final List<FtsHit> _hits;

  @override
  List<FtsHit> search(String plain, String accented, {int limit = 20}) =>
      _hits.take(limit).toList();

  @override
  Card card(String id) =>
      _cards[id] ?? (throw StateError('Fake không có thẻ $id'));
}

final class FixedClock implements Clock {
  FixedClock(this._nowUtc) {
    if (!_nowUtc.isUtc)
      throw ArgumentError.value(_nowUtc, 'nowUtc', 'phải là giờ UTC');
  }

  final DateTime _nowUtc;

  @override
  DateTime nowUtc() => _nowUtc;
}
