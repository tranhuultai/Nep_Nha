import '../models/dates.dart';
import '../models/family.dart';
import '../models/family_snapshot.dart';
import '../result/failures.dart';
import '../result/result.dart';
import 'path_finder.dart';
import 'rules_north.dart';
import 'rules_south.dart';

/// Cách xưng hô giữa hai người (story 4.2).
final class KinshipAddress {
  const KinshipAddress({
    required this.fromCallsTo,
    required this.toCallsFrom,
    required this.explanation,
  });

  /// `from` gọi `to` là gì.
  final String fromCallsTo;

  /// `to` gọi `from` là gì.
  final String toCallsFrom;

  /// Quan hệ của `to` đối với `from`, ví dụ "vợ của em trai mẹ".
  final String explanation;
}

typedef _Route = List<(KinshipStep, String)>;

/// Xưng hô theo vùng dựa trên đường quan hệ của [KinshipPathFinder].
/// Thím, mợ, chú, dượng (vợ/chồng của anh chị em cha mẹ) theo thuyết minh Bảng 5.2.
/// Miền Bắc: bác, chú, cô, cậu, dì, trực hệ (cha mẹ, ông bà, cụ, kỵ), dâu rể, anh chị em họ
/// đã đối chiếu Nguyễn Văn Khang 2014 (`nnds-228-2014`, tr. 40).
/// TODO(người soạn): miền Nam ngoài Bảng 5.2 chưa có nguồn bậc B; đang dùng từ của miền Bắc
/// (riêng cụ, kỵ tạm gọi ông, bà).
final class KinshipService {
  KinshipService(this._snapshot) : _finder = KinshipPathFinder(_snapshot);

  final FamilySnapshot _snapshot;
  final KinshipPathFinder _finder;

  static const _thu = [
    'Hai',
    'Ba',
    'Tư',
    'Năm',
    'Sáu',
    'Bảy',
    'Tám',
    'Chín',
    'Mười',
  ];

  Result<KinshipAddress> address(String fromId, String toId, Region region) {
    final r = _finder.findRoute(fromId, toId);
    if (r is Err<_Route>) return Err(r.failure);
    final route = (r as Ok<_Route>).value;
    if (route.isEmpty) return const Err(Unknown('Hai người trùng nhau'));
    final shape = route.map((e) => _letter(e.$1)).join();
    final explanation = _explain(route);

    // Chiều xuống (con cháu, cháu ruột, dâu rể) lấy từ chiều lên rồi đảo.
    if (RegExp(r'^(D+|SD|PSD|DP)$').hasMatch(shape)) {
      return switch (address(toId, fromId, region)) {
        Ok(:final value) => Ok(
          KinshipAddress(
            fromCallsTo: value.toCallsFrom,
            toCallsFrom: value.fromCallsTo,
            explanation: explanation,
          ),
        ),
        Err(:final failure) => Err(failure),
      };
    }

    final (a, b) = _calls(
      _snapshot.personById(fromId)!,
      _snapshot.personById(toId)!,
      route,
      shape,
      region,
    );
    return Ok(
      KinshipAddress(fromCallsTo: a, toCallsFrom: b, explanation: explanation),
    );
  }

  static String _letter(KinshipStep s) => switch (s) {
    KinshipStep.father || KinshipStep.mother => 'U',
    KinshipStep.child => 'D',
    KinshipStep.spouse => 'P',
    _ => 'S',
  };

  static String _by(Gender g, String male, String female) => switch (g) {
    Gender.male => male,
    Gender.female => female,
    Gender.unknown => '$male/$female',
  };

  (String, String) _calls(
    Person from,
    Person to,
    _Route route,
    String shape,
    Region region,
  ) {
    final north = region == Region.north;
    switch (shape) {
      case 'U':
        return (_by(to.gender, 'cha', 'mẹ'), 'con');
      case 'UU':
        return (_by(to.gender, 'ông', 'bà'), 'cháu');
      case 'UUU' || 'UUUU':
        // Bắc: "cụ", "kỵ" dùng chung cho nam và nữ (nnds-228-2014 tr. 40).
        final term = !north
            ? _by(to.gender, 'ông', 'bà')
            : shape == 'UUU'
            ? 'cụ'
            : 'kỵ';
        return (term, 'cháu');
      case 'P':
        return (_by(to.gender, 'chồng', 'vợ'), _by(from.gender, 'chồng', 'vợ'));
      case 'PU':
        return (
          _by(to.gender, 'bố', 'mẹ'),
          _by(from.gender, 'con rể', 'con dâu'),
        );
      case 'S':
        return switch (route.single.$1) {
          KinshipStep.olderSibling => (_by(to.gender, 'anh', 'chị'), 'em'),
          KinshipStep.youngerSibling => ('em', _by(from.gender, 'anh', 'chị')),
          _ => ('anh chị em', 'anh chị em'),
        };
      case 'USD': // vai theo nhánh (con của anh/chị cha mẹ là anh/chị), không theo tuổi.
        return switch (route[1].$1) {
          KinshipStep.olderSibling => (
            '${_by(to.gender, 'anh', 'chị')} họ',
            'em họ',
          ),
          KinshipStep.youngerSibling => (
            'em họ',
            '${_by(from.gender, 'anh', 'chị')} họ',
          ),
          _ => ('anh chị em họ', 'anh chị em họ'),
        };
    }

    // US, USP: anh chị em của cha (bên nội) hoặc của mẹ (bên ngoại), kèm vợ/chồng.
    final paternal = route.first.$1 == KinshipStep.father;
    // Thiếu thứ sinh hay giới tính thì nêu đủ khả năng ("bác/chú"), không đoán.
    final older = switch (route[1].$1) {
      KinshipStep.olderSibling => true,
      KinshipStep.youngerSibling => false,
      _ => null,
    };
    String byOrder(String o, String y) => switch (older) {
      true => o,
      false => y,
      null => '$o/$y',
    };
    final thu = _thuOf(_snapshot.personById(route[1].$2)!);
    String name(String base) =>
        north ? northName(base, thu) : southName(base, thu);
    if (shape == 'US') {
      return (
        name(
          _by(
            to.gender,
            paternal ? byOrder('bác', 'chú') : 'cậu',
            paternal ? 'cô' : 'dì',
          ),
        ),
        'cháu',
      );
    }
    // USP: vợ của chú = thím, vợ của cậu = mợ; chồng của cô/dì = chú (Bắc) / dượng (Nam).
    return (
      name(
        _by(
          to.gender,
          north ? northHusbandOfAunt : southHusbandOfAunt,
          paternal ? byOrder('bác', 'thím') : 'mợ',
        ),
      ),
      'cháu',
    );
  }

  /// Thứ miền Nam: birthOrder n -> thứ n+1; lớn nhất trong anh chị em ruột (từ 2 người) là "Út".
  /// Thiếu birthOrder của ai trong nhóm thì bỏ thứ.
  String? _thuOf(Person p) {
    final sibs = _snapshot.persons.where(
      (q) =>
          q.id == p.id ||
          (p.fatherId != null && q.fatherId == p.fatherId) ||
          (p.motherId != null && q.motherId == p.motherId),
    );
    if (sibs.any((q) => q.birthOrder == null)) return null;
    final n = p.birthOrder!;
    if (sibs.length > 1 && sibs.every((q) => q.birthOrder! <= n)) return 'Út';
    return n >= 1 && n <= _thu.length ? _thu[n - 1] : null;
  }

  /// Mỗi bước là quan hệ của người đến so với người đi; ghép ngược từ `to` về `from`.
  String _explain(_Route route) {
    String term((KinshipStep, String) e) {
      final g = _snapshot.personById(e.$2)!.gender;
      return switch (e.$1) {
        KinshipStep.father => 'cha',
        KinshipStep.mother => 'mẹ',
        KinshipStep.child => 'con',
        KinshipStep.spouse => _by(g, 'chồng', 'vợ'),
        KinshipStep.olderSibling => _by(g, 'anh', 'chị'),
        KinshipStep.youngerSibling => _by(g, 'em trai', 'em gái'),
        KinshipStep.sibling => _by(g, 'anh/em trai', 'chị/em gái'),
      };
    }

    bool isParent(KinshipStep s) =>
        s == KinshipStep.father || s == KinshipStep.mother;
    bool isSibling(KinshipStep s) => !isParent(s) && _letter(s) == 'S';

    final out = StringBuffer(term(route.last));
    for (var i = route.length - 2; i >= 0; i--) {
      // "em trai mẹ" chứ không "em trai của mẹ".
      final joinPlain = isSibling(route[i + 1].$1) && isParent(route[i].$1);
      out.write(joinPlain ? ' ' : ' của ');
      out.write(term(route[i]));
    }
    return out.toString();
  }
}
