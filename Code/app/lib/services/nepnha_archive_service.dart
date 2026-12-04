import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:cryptography/cryptography.dart';
import 'package:nepnha_core/nepnha_core.dart';

/// Hai chế độ của tệp `.nepnha` (ADR-013).
enum NepnhaMode {
  /// "Sao lưu của tôi": đầy đủ, bắt buộc mật khẩu.
  full,

  /// "Gửi họ hàng": đã qua `ExportPolicy.forRelatives`, mật khẩu tùy chọn.
  relatives,
}

/// Nội dung đọc được từ một tệp `.nepnha`. [media]: `media/...` → bytes.
typedef NepnhaContent = ({
  NepnhaMode mode,
  FamilySnapshot snapshot,
  Map<String, Uint8List> media,
});

/// Đóng gói và mở tệp `.nepnha` (story 8.3, ADR-013).
///
/// Bố cục tệp: `NEPNHA1` (7 byte) + 1 byte cờ. Cờ 0: phần còn lại là zip.
/// Cờ 1: số vòng PBKDF2 (uint32 big-endian) + salt 16 byte + nonce 12 byte +
/// zip đã mã hóa AES-256-GCM + MAC 16 byte; toàn bộ phần đầu là dữ liệu xác
/// thực kèm (AAD), sửa số vòng hay salt thì giải mã thất bại.
/// Zip gồm `manifest.json`, `family.json`, `media/**`.
final class NepnhaArchiveService {
  NepnhaArchiveService({
    Cryptography? cryptography,
    this.iterations = defaultIterations,
    this.appVersion = '1.0.0',
  }) : _crypto = cryptography ?? Cryptography.instance;

  final Cryptography _crypto;

  /// Số vòng PBKDF2 ghi vào tệp mới.
  final int iterations;
  final String appVersion;

  static const defaultIterations = 310000;
  static const schemaVersion = 1;
  static final magic = ascii.encode('NEPNHA1');

  /// Số vòng tối đa chấp nhận khi mở, chặn tệp lạ làm treo máy.
  static const maxIterations = 10000000;

  static const _saltLength = 16;
  static const _nonceLength = 12;
  static const _macLength = 16;

  /// Tệp có mã hóa không (cần hỏi mật khẩu trước khi mở).
  static bool isEncrypted(Uint8List bytes) =>
      _hasMagic(bytes) &&
      bytes.length > magic.length &&
      bytes[magic.length] == 1;

  /// Tạo tệp `.nepnha`. Chế độ [NepnhaMode.relatives] tự lọc qua
  /// `ExportPolicy.forRelatives`. [readMedia] đọc tệp `media/...`: trả null
  /// khi tệp không có trên máy (bỏ qua, bản ghi vẫn giữ); ném khi đọc lỗi
  /// (báo lỗi, không tạo bản thiếu).
  Future<Result<Uint8List>> pack({
    required NepnhaMode mode,
    required FamilySnapshot snapshot,
    required Future<List<int>?> Function(String path) readMedia,
    required DateTime createdAtUtc,
    String? password,
    bool includeLivingMedia = false,
  }) async {
    final pw = password ?? '';
    if (mode == NepnhaMode.full && pw.isEmpty) {
      return const Err(Unknown(NepnhaPasswordRequired()));
    }
    try {
      final data = mode == NepnhaMode.relatives
          ? ExportPolicy.forRelatives(
              snapshot,
              includeLivingMedia: includeLivingMedia,
            )
          : snapshot;
      final archive = Archive()
        ..add(
          ArchiveFile.string(
            'manifest.json',
            jsonEncode({
              'format': 'nepnha',
              'mode': mode.name,
              'schemaVersion': schemaVersion,
              'appVersion': appVersion,
              'createdAt': createdAtUtc.toUtc().toIso8601String(),
            }),
          ),
        )
        ..add(
          ArchiveFile.bytes(
            'family.json',
            utf8.encode(jsonEncode(snapshotToJson(data))),
          ),
        );
      for (final path in mediaPaths(data)) {
        final bytes = await readMedia(path);
        if (bytes != null) archive.add(ArchiveFile.bytes(path, bytes));
      }
      final zip = ZipEncoder().encodeBytes(archive);
      final out = BytesBuilder(copy: false)..add(magic);
      if (pw.isEmpty) {
        out
          ..addByte(0)
          ..add(zip);
        return Ok(out.toBytes());
      }
      final salt = _random(_saltLength);
      final header = BytesBuilder(copy: false)
        ..add(magic)
        ..addByte(1)
        ..add(_uint32(iterations))
        ..add(salt);
      final head = header.toBytes();
      final box = await _aes.encrypt(
        zip,
        secretKey: await _key(pw, salt, iterations),
        nonce: _random(_nonceLength),
        aad: head,
      );
      return Ok(
        (BytesBuilder(copy: false)
              ..add(head)
              ..add(box.nonce)
              ..add(box.cipherText)
              ..add(box.mac.bytes))
            .toBytes(),
      );
    } catch (e) {
      return Err(Unknown(e));
    }
  }

  /// Mở tệp `.nepnha`. Sai mật khẩu (hoặc tệp mã hóa mà không có mật khẩu)
  /// → `WrongPassword`; tệp của bản app mới hơn → `SchemaTooNew`; tệp hỏng →
  /// `Unknown`.
  Future<Result<NepnhaContent>> unpack(
    Uint8List bytes, {
    String? password,
  }) async {
    try {
      if (!_hasMagic(bytes) || bytes.length <= magic.length) {
        return const Err(Unknown(NepnhaCorrupt()));
      }
      final Uint8List zip;
      switch (bytes[magic.length]) {
        case 0:
          zip = Uint8List.sublistView(bytes, magic.length + 1);
        case 1:
          final pw = password ?? '';
          if (pw.isEmpty) return const Err(WrongPassword());
          final headLength = magic.length + 1 + 4 + _saltLength;
          if (bytes.length < headLength + _nonceLength + _macLength) {
            return const Err(Unknown(NepnhaCorrupt()));
          }
          final head = Uint8List.sublistView(bytes, 0, headLength);
          final rounds = ByteData.sublistView(
            bytes,
            magic.length + 1,
          ).getUint32(0);
          if (rounds < 1 || rounds > maxIterations) {
            return const Err(Unknown(NepnhaCorrupt()));
          }
          final salt = Uint8List.sublistView(
            bytes,
            headLength - _saltLength,
            headLength,
          );
          final nonce = Uint8List.sublistView(
            bytes,
            headLength,
            headLength + _nonceLength,
          );
          final box = SecretBox(
            Uint8List.sublistView(
              bytes,
              headLength + _nonceLength,
              bytes.length - _macLength,
            ),
            nonce: nonce,
            mac: Mac(Uint8List.sublistView(bytes, bytes.length - _macLength)),
          );
          try {
            zip = Uint8List.fromList(
              await _aes.decrypt(
                box,
                secretKey: await _key(pw, salt, rounds),
                aad: head,
              ),
            );
          } on SecretBoxAuthenticationError {
            return const Err(WrongPassword());
          }
        default:
          return const Err(Unknown(NepnhaCorrupt()));
      }
      final archive = ZipDecoder().decodeBytes(zip);
      final manifest = archive.findFile('manifest.json');
      final family = archive.findFile('family.json');
      if (manifest == null || family == null) {
        return const Err(Unknown(NepnhaCorrupt()));
      }
      final m =
          jsonDecode(utf8.decode(manifest.content)) as Map<String, dynamic>;
      if (m['format'] != 'nepnha') return const Err(Unknown(NepnhaCorrupt()));
      if ((m['schemaVersion'] as int) > schemaVersion) {
        return const Err(SchemaTooNew());
      }
      final mode = NepnhaMode.values.byName(m['mode'] as String);
      final snapshot = snapshotFromJson(
        jsonDecode(utf8.decode(family.content)) as Map<String, dynamic>,
      );
      final media = <String, Uint8List>{};
      for (final path in mediaPaths(snapshot)) {
        if (archive.findFile(path) case final f?) media[path] = f.content;
      }
      return Ok((mode: mode, snapshot: snapshot, media: media));
    } catch (e) {
      return Err(Unknown(e));
    }
  }

  AesGcm get _aes => _crypto.aesGcm(secretKeyLength: 32);

  Future<SecretKey> _key(String password, List<int> salt, int rounds) => _crypto
      .pbkdf2(macAlgorithm: Hmac.sha256(), iterations: rounds, bits: 256)
      .deriveKeyFromPassword(password: password, nonce: salt);

  static final _rng = Random.secure();
  static List<int> _random(int n) => List.generate(n, (_) => _rng.nextInt(256));

  static bool _hasMagic(Uint8List bytes) {
    if (bytes.length < magic.length) return false;
    for (var i = 0; i < magic.length; i++) {
      if (bytes[i] != magic[i]) return false;
    }
    return true;
  }

  static Uint8List _uint32(int v) =>
      (ByteData(4)..setUint32(0, v)).buffer.asUint8List();
}

/// Mọi tệp media mà [s] tham chiếu (ảnh người, ghi âm), không trùng.
Set<String> mediaPaths(FamilySnapshot s) => {
  for (final p in s.persons) ?p.photoPath,
  for (final r in s.recordings) r.filePath,
};

/// Chế độ "Sao lưu của tôi" thiếu mật khẩu (`Unknown.cause`).
final class NepnhaPasswordRequired {
  const NepnhaPasswordRequired();
}

/// Tệp không phải `.nepnha` hoặc đã hỏng (`Unknown.cause`).
final class NepnhaCorrupt {
  const NepnhaCorrupt();
}

// ---------------------------------------------------------------------------
// family.json: FamilySnapshot ↔ JSON. Enum ghi theo tên; ngày dương/âm là
// object; thời điểm là ISO-8601 UTC.

Map<String, dynamic> snapshotToJson(FamilySnapshot s) => {
  'household': {
    'id': s.household.id,
    'name': s.household.name,
    'regionDefault': s.household.regionDefault.name,
  },
  'persons': [
    for (final p in s.persons)
      {
        'id': p.id,
        'fullName': p.fullName,
        'isUnknownName': p.isUnknownName,
        'gender': p.gender.name,
        'fatherId': p.fatherId,
        'motherId': p.motherId,
        'birthOrder': p.birthOrder,
        'birthYear': p.birthYear,
        'hometown': p.hometown,
        'burialPlace': p.burialPlace,
        'biography': p.biography,
        'photoPath': p.photoPath,
        'isLiving': p.isLiving,
        'isSelf': p.isSelf,
        'needsInfo': p.needsInfo,
      },
  ],
  'marriages': [
    for (final m in s.marriages)
      {
        'id': m.id,
        'personAId': m.personAId,
        'personBId': m.personBId,
        'orderIndex': m.orderIndex,
      },
  ],
  'deathDates': [
    for (final d in s.deathDates)
      {
        'personId': d.personId,
        'solarDate': _solar(d.solarDate),
        'lunarDate': _lunar(d.lunarDate),
        'estimatedYear': d.estimatedYear,
        'region': d.region?.name,
        'calendarTz': d.calendarTz?.name,
        'status': d.status.name,
        'verified': d.verified,
        'confirmedBy': d.confirmedBy,
        'confirmedAt': d.confirmedAt?.toUtc().toIso8601String(),
      },
  ],
  'dateSources': [
    for (final d in s.dateSources)
      {'id': d.id, 'personId': d.personId, 'kind': d.kind.name, 'note': d.note},
  ],
  'recordings': [
    for (final r in s.recordings)
      {
        'id': r.id,
        'tellerId': r.tellerId,
        'subjectId': r.subjectId,
        'promptId': r.promptId,
        'filePath': r.filePath,
        'consentRecorded': r.consentRecorded,
        'durationSeconds': r.durationSeconds,
        'createdAt': r.createdAt.toUtc().toIso8601String(),
      },
  ],
  'familyRules': {
    'householdId': s.familyRules.householdId,
    'tienThuongEnabled': s.familyRules.tienThuongEnabled,
    'day30Rule': s.familyRules.day30Rule?.name,
    'leapMonthRule': s.familyRules.leapMonthRule?.name,
    'reminderHour': s.familyRules.reminderHour,
    'holidaysEnabled': s.familyRules.holidaysEnabled,
  },
  'customRules': [
    for (final c in s.customRules)
      {
        'id': c.id,
        'householdId': c.householdId,
        'title': c.title,
        'body': c.body,
      },
  ],
};

FamilySnapshot snapshotFromJson(Map<String, dynamic> j) {
  final h = j['household'] as Map<String, dynamic>;
  final r = j['familyRules'] as Map<String, dynamic>;
  List<Map<String, dynamic>> list(String key) =>
      (j[key] as List).cast<Map<String, dynamic>>();
  return FamilySnapshot(
    household: Household(
      id: h['id'] as String,
      name: h['name'] as String,
      regionDefault: Region.values.byName(h['regionDefault'] as String),
    ),
    persons: [
      for (final p in list('persons'))
        Person(
          id: p['id'] as String,
          fullName: p['fullName'] as String,
          isUnknownName: p['isUnknownName'] as bool,
          gender: Gender.values.byName(p['gender'] as String),
          fatherId: p['fatherId'] as String?,
          motherId: p['motherId'] as String?,
          birthOrder: p['birthOrder'] as int?,
          birthYear: p['birthYear'] as int?,
          hometown: p['hometown'] as String?,
          burialPlace: p['burialPlace'] as String?,
          biography: p['biography'] as String?,
          photoPath: p['photoPath'] as String?,
          isLiving: p['isLiving'] as bool,
          isSelf: p['isSelf'] as bool,
          needsInfo: p['needsInfo'] as bool,
        ),
    ],
    marriages: [
      for (final m in list('marriages'))
        Marriage(
          id: m['id'] as String,
          personAId: m['personAId'] as String,
          personBId: m['personBId'] as String,
          orderIndex: m['orderIndex'] as int,
        ),
    ],
    deathDates: [
      for (final d in list('deathDates'))
        DeathDate(
          personId: d['personId'] as String,
          solarDate: _toSolar(d['solarDate']),
          lunarDate: _toLunar(d['lunarDate']),
          estimatedYear: d['estimatedYear'] as int?,
          region: _byName(Region.values, d['region']),
          calendarTz: _byName(CalendarTz.values, d['calendarTz']),
          status: DateStatus.values.byName(d['status'] as String),
          verified: d['verified'] as bool,
          confirmedBy: d['confirmedBy'] as String?,
          confirmedAt: _time(d['confirmedAt']),
        ),
    ],
    dateSources: [
      for (final d in list('dateSources'))
        DateSource(
          id: d['id'] as String,
          personId: d['personId'] as String,
          kind: DateSourceKind.values.byName(d['kind'] as String),
          note: d['note'] as String?,
        ),
    ],
    recordings: [
      for (final x in list('recordings'))
        Recording(
          id: x['id'] as String,
          tellerId: x['tellerId'] as String,
          subjectId: x['subjectId'] as String,
          promptId: x['promptId'] as String?,
          filePath: x['filePath'] as String,
          consentRecorded: x['consentRecorded'] as bool,
          durationSeconds: x['durationSeconds'] as int,
          createdAt: _time(x['createdAt'])!,
        ),
    ],
    familyRules: FamilyRules(
      householdId: r['householdId'] as String,
      tienThuongEnabled: r['tienThuongEnabled'] as bool,
      day30Rule: _byName(Day30Rule.values, r['day30Rule']),
      leapMonthRule: _byName(LeapMonthRule.values, r['leapMonthRule']),
      reminderHour: r['reminderHour'] as int,
      holidaysEnabled: (r['holidaysEnabled'] as List).cast<String>(),
    ),
    customRules: [
      for (final c in list('customRules'))
        CustomRule(
          id: c['id'] as String,
          householdId: c['householdId'] as String,
          title: c['title'] as String,
          body: c['body'] as String,
        ),
    ],
  );
}

Map<String, int>? _solar(SolarDate? d) =>
    d == null ? null : {'year': d.year, 'month': d.month, 'day': d.day};

Map<String, Object>? _lunar(LunarDate? d) => d == null
    ? null
    : {'year': d.year, 'month': d.month, 'day': d.day, 'isLeap': d.isLeap};

SolarDate? _toSolar(Object? v) => switch (v) {
  null => null,
  final Map<String, dynamic> m => SolarDate(
    m['year'] as int,
    m['month'] as int,
    m['day'] as int,
  ),
  _ => throw const FormatException('solarDate'),
};

LunarDate? _toLunar(Object? v) => switch (v) {
  null => null,
  final Map<String, dynamic> m => LunarDate(
    m['year'] as int,
    m['month'] as int,
    m['day'] as int,
    isLeap: m['isLeap'] as bool,
  ),
  _ => throw const FormatException('lunarDate'),
};

DateTime? _time(Object? v) =>
    v == null ? null : DateTime.parse(v as String).toUtc();

T? _byName<T extends Enum>(List<T> values, Object? name) =>
    name == null ? null : values.byName(name as String);
