import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/features/customs/data/content_repository.dart';
import 'package:nepnha_core/nepnha_core.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:share_plus/share_plus.dart';

part 'ritual_controller.g.dart';

/// Mẫu văn khấn đã qua cổng nội dung (bảng ritual_template của content.db).
@riverpod
Future<List<RitualTemplate>> ritualTemplates(Ref ref) async =>
    (await ref.watch(contentReaderProvider.future)).ritualTemplates();

@riverpod
Stream<FamilySnapshot> ritualFamily(Ref ref) =>
    ref.watch(familyReaderProvider).watch();

/// Hôm nay theo giờ Việt Nam (UTC+7); test override.
@riverpod
SolarDate ritualToday(Ref ref) {
  final t = DateTime.now().toUtc().add(const Duration(hours: 7));
  return SolarDate(t.year, t.month, t.day);
}

/// Chia sẻ văn bản; test override để không gọi nền tảng.
@riverpod
Future<void> Function(String text) shareText(Ref ref) =>
    (text) => SharePlus.instance.share(ShareParams(text: text));

/// Điền mẫu cho cặp người khấn, người được cúng; null khi chưa chọn đủ hoặc dữ liệu chưa sẵn.
@riverpod
Result<RitualFill>? ritualFill(
  Ref ref, {
  String? templateId,
  String? worshipperId,
  String? deceasedId,
}) {
  final templates = ref.watch(ritualTemplatesProvider).value;
  final snapshot = ref.watch(ritualFamilyProvider).value;
  if (templates == null ||
      snapshot == null ||
      templateId == null ||
      worshipperId == null ||
      deceasedId == null) {
    return null;
  }
  final t = templates.where((t) => t.id == templateId).firstOrNull;
  if (t == null) return null;
  return RitualService(snapshot)
      .fillRitual(t, worshipperId, deceasedId, ref.watch(ritualTodayProvider));
}
