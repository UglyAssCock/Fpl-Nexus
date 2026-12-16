import 'package:intl/intl.dart';

/// Display formatting helpers.
class Fmt {
  Fmt._();

  static final _int = NumberFormat.decimalPattern('en');
  static final _compact = NumberFormat.compact(locale: 'en');

  /// FPL prices are tenths of a million: 62 → "£6.2m".
  static String price(int tenths) => '£${(tenths / 10).toStringAsFixed(1)}m';

  static String priceShort(int tenths) => (tenths / 10).toStringAsFixed(1);

  static String number(num? n) => n == null ? '—' : _int.format(n);

  static String compact(num? n) => n == null ? '—' : _compact.format(n);

  static String rank(int? r) => (r == null || r == 0) ? '—' : _int.format(r);

  static String pct(double v, {int digits = 1}) => '${v.toStringAsFixed(digits)}%';

  static String dec(double v, {int digits = 1}) => v.toStringAsFixed(digits);

  static String signed(int v) => v > 0 ? '+$v' : '$v';

  static String kickoff(DateTime? d) =>
      d == null ? 'TBC' : DateFormat('EEE d MMM · HH:mm').format(d);

  static String date(DateTime? d) =>
      d == null ? '—' : DateFormat('d MMM yyyy').format(d);

  static String dayHeader(DateTime d) => DateFormat('EEEE d MMMM').format(d);

  static String time(DateTime? d) => d == null ? '—' : DateFormat('HH:mm').format(d);

  static String dateTime(DateTime? d) =>
      d == null ? '—' : DateFormat('d MMM, HH:mm').format(d);

  /// Countdown such as "2d 04h 13m" or "04:13:22".
  static String countdown(Duration d) {
    if (d.isNegative) return 'Passed';
    final days = d.inDays;
    final h = d.inHours.remainder(24).toString().padLeft(2, '0');
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (days > 0) return '${days}d ${h}h ${m}m';
    return '$h:$m:$s';
  }

  /// "Updated 3 min ago".
  static String ago(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inSeconds < 45) return 'just now';
    if (d.inMinutes < 60) return '${d.inMinutes} min ago';
    if (d.inHours < 24) return '${d.inHours} h ago';
    return '${d.inDays} d ago';
  }

  static String bytes(int b) {
    if (b < 1024) return '$b B';
    if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(1)} KB';
    return '${(b / 1024 / 1024).toStringAsFixed(1)} MB';
  }

  static String chipName(String? chip) => switch (chip) {
        'wildcard' => 'Wildcard',
        'freehit' => 'Free Hit',
        'bboost' => 'Bench Boost',
        '3xc' => 'Triple Captain',
        'manager' => 'Assistant Manager',
        null || '' => 'None',
        _ => chip,
      };
}
