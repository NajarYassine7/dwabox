/// Injectable source of the current time.
///
/// Production code uses [SystemClock]; tests use a fake implementation so
/// expiry, low-stock and schedule logic stay deterministic.
abstract interface class Clock {
  DateTime now();
}

class SystemClock implements Clock {
  const SystemClock();

  @override
  DateTime now() => DateTime.now();
}

/// Returns a new [DateTime] at midnight (local time) for [value].
DateTime dateOnly(DateTime value) => DateTime(value.year, value.month, value.day);

/// Formats a date as `yyyy-MM-dd`, the storage format for intake logs.
String isoDate(DateTime value) {
  final d = dateOnly(value);
  final month = d.month.toString().padLeft(2, '0');
  final day = d.day.toString().padLeft(2, '0');
  return '${d.year}-$month-$day';
}

/// Parses a `yyyy-MM-dd` string into a local midnight [DateTime].
DateTime parseIsoDate(String value) {
  final parts = value.split('-');
  if (parts.length != 3) {
    throw FormatException('Date invalide: $value');
  }
  return DateTime(
    int.parse(parts[0]),
    int.parse(parts[1]),
    int.parse(parts[2]),
  );
}
