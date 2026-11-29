/// Đồng hồ tiêm vào service để test được theo ngày cố định (architecture.md §6.1).
abstract interface class Clock {
  DateTime nowUtc();
}
