import '../models/dates.dart';
import '../prompts/prompt_service.dart';
import '../result/result.dart';
import 'kinship_service.dart';

/// Cách xưng hô cho ô câu gợi ý (Story 5.1 AC#2): lấy từ KinshipService theo
/// miền; null khi không suy được để PromptService dùng họ tên.
final class KinshipPromptResolver implements PromptAddressResolver {
  KinshipPromptResolver(this._kinship, this._region);

  final KinshipService _kinship;
  final Region _region;

  @override
  String? termFor({required String fromId, required String toId}) =>
      switch (_kinship.address(fromId, toId, _region)) {
        Ok(:final value) => value.fromCallsTo,
        Err() => null,
      };
}
