import '../models/family_snapshot.dart';

/// Lõi đọc dữ liệu gia đình qua port này; app cài adapter trên drift (ADR-002, architecture.md §6.1).
abstract interface class FamilyReader {
  FamilySnapshot snapshot();

  Stream<FamilySnapshot> watch();
}
