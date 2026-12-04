/// Chuỗi tiếng Việt của màn Xuất sổ và nội dung Sổ gia phả PDF (ADR-007).
abstract final class PdfExportStrings {
  static const screenTitle = 'Xuất sổ gia phả';
  static const intro =
      'Sổ gia phả – nếp nhà dạng PDF: bìa, cây theo đời, hồ sơ từng người, '
      'lịch giỗ và lễ tết năm tới, nếp nhà, danh mục lời kể, nguồn của các ngày mất.';
  static const privacy = 'Người còn sống chỉ ghi họ tên và quan hệ.';
  static const share = 'Tạo và chia sẻ PDF';
  static const busy = 'Đang tạo sổ…';
  static const done = 'Đã tạo sổ gia phả';

  static const bookTitle = 'Sổ gia phả – nếp nhà';
  static const coverPrivacy =
      'Bản chia sẻ cho họ hàng: người còn sống chỉ ghi họ tên và quan hệ.';
  static String coverDate(String d) => 'Lập ngày $d';
  static String page(int n, int total) => 'Trang $n/$total';

  static const tree = 'Cây theo đời';
  static const profiles = 'Hồ sơ từng người';
  static const calendar = 'Lịch giỗ và lễ tết năm tới';
  static const rules = 'Nếp nhà';
  static const stories = 'Danh mục lời kể';
  static const sources = 'Nguồn của các ngày mất';

  static const noPeople = 'Chưa có người nào';
  static const noCalendar = 'Chưa có ngày giỗ, lễ tết nào';
  static const noStories = 'Chưa có lời kể nào';
  static const noDeaths = 'Chưa có ngày mất nào';

  static const unknownName = 'Chưa rõ tên';
  static const unknownGeneration = 'Chưa rõ đời';
  static String generation(int n) => 'Đời $n';

  static const male = 'Nam';
  static const female = 'Nữ';
  static String gender(String g) => 'Giới tính: $g';
  static String birthYear(int y) => 'Năm sinh: $y';
  static String hometown(String x) => 'Quê quán: $x';
  static String father(String n) => 'Cha: $n';
  static String mother(String n) => 'Mẹ: $n';
  static String spouse(String n) => 'Vợ/chồng: $n';
  static String deathDate(String d) => 'Ngày mất: $d';
  static String burial(String x) => 'Nơi an táng: $x';
  static String biography(String x) => 'Tiểu sử: $x';

  static const leap = ' nhuận';
  static String lunar(String d) => '$d âm lịch';
  static String solar(String d) => '$d dương lịch';
  static String around(int y) => 'khoảng năm $y';
  static const unknownDate = 'chưa rõ';

  static String gio(String date, String name, String lunar) =>
      '$date · Giỗ $name ($lunar âm lịch)';
  static String tienThuong(String date, String name) =>
      '$date · Tiên thường $name';
  static String holiday(String date, String label) => '$date · $label';
  static String needsRule(String name) =>
      'Chưa tính được ngày giỗ của $name: nhà chưa chọn quy tắc';

  static const yes = 'Có';
  static const no = 'Không';
  static const noHolidays = 'không';

  static String story(String teller, String subject) =>
      'Lời kể của $teller về $subject';
  static String storyMeta(String date, int min, int sec) =>
      'Ghi ngày $date · $min phút $sec giây';

  static String status(String s) => 'Tình trạng: $s';
  static const statusNone = 'Chưa có';
  static const statusEstimated = 'Ước tính';
  static const statusNeedsConfirmation = 'Cần xác nhận';
  static const statusConfirmed = 'Đã xác nhận';
  static const statusVariant = 'Có dị bản';
  static String source(String s) => 'Nguồn: $s';
  static const tombstone = 'Bia mộ';
  static const document = 'Giấy tờ';
  static const oral = 'Lời kể';
  static const noSource = 'Nguồn: chưa ghi';
}
