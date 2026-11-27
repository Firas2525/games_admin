/// Utility for handling timestamps and timezone formatting for GMT+3 (UTC+3)
class AppTimeUtils {
  static const Duration gmtOffset = Duration(hours: 3);

  /// Converts any DateTime (UTC, local, or naive) into exact GMT+3 (UTC+3)
  static DateTime toGmt3(DateTime dt) {
    return dt.toUtc().add(gmtOffset);
  }

  /// Parses arbitrary raw date (ISO string, int, null) safely into exact GMT+3
  static DateTime? parseToGmt3(dynamic raw) {
    if (raw == null) return null;
    final str = raw.toString().trim();
    if (str.isEmpty) return null;
    try {
      DateTime? dt;
      // If ISO string without timezone offset or Z, append Z so Dart knows it's UTC from server
      if (str.contains('T') && !str.endsWith('Z') && !str.contains('+') && !RegExp(r'T.*\d{2}-\d{2}').hasMatch(str)) {
        dt = DateTime.tryParse('${str}Z');
      }
      dt ??= DateTime.tryParse(str);
      if (dt == null) return null;
      return dt.toUtc().add(gmtOffset);
    } catch (_) {
      return null;
    }
  }

  /// Formats date and time into GMT+3 standard Arabic/English string
  /// Example: "2026/11/08 - 03:45"
  static String formatGmt3(DateTime dt, {bool withSeconds = false}) {
    final g = toGmt3(dt);
    final y = g.year;
    final m = g.month.toString().padLeft(2, '0');
    final d = g.day.toString().padLeft(2, '0');
    final hr = g.hour.toString().padLeft(2, '0');
    final min = g.minute.toString().padLeft(2, '0');
    if (withSeconds) {
      final sec = g.second.toString().padLeft(2, '0');
      return '$y/$m/$d - $hr:$min:$sec';
    }
    return '$y/$m/$d - $hr:$min';
  }

  /// Formats date and time into 12-hour format with AM/PM (ص/م) strictly in GMT+3:
  /// Example: "2026/11/27 • 02:48 م"
  static String formatGmt3Arabic12h(dynamic raw) {
    final dt = parseToGmt3(raw);
    if (dt == null) return raw?.toString() ?? 'غير محدد';

    final y = dt.year;
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final hour = dt.hour;
    final minute = dt.minute.toString().padLeft(2, '0');
    final isPm = hour >= 12;
    final hour12 = (hour % 12 == 0) ? 12 : (hour % 12);
    final period = isPm ? 'م' : 'ص';

    return '$y/$m/$d • $hour12:$minute $period';
  }

  /// Parses arbitrary raw date (ISO string, int, null) and formats into GMT+3
  static String formatRawGmt3(dynamic raw, {bool withSeconds = false}) {
    final dt = parseToGmt3(raw);
    if (dt == null) return raw?.toString() ?? '---';
    return formatGmt3(dt, withSeconds: withSeconds);
  }
}
