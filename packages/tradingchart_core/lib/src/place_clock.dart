const _hour = Duration.millisecondsPerHour;
const _day = Duration.millisecondsPerDay;

/// When summer time begins and ends in a year, in UTC, where the clock is
/// [standard] milliseconds ahead of UTC.
typedef _Summer = (int begin, int end) Function(int year, int standard);

/// The [nth] Sunday of a month at midnight; 0: its last one.
int _sunday(int year, int month, int nth) {
  final from = nth == 0
      ? DateTime.utc(year, month + 1, 0 - 6)
      : DateTime.utc(year, month, 1 + 7 * (nth - 1));
  return from.millisecondsSinceEpoch + (7 - from.weekday) % 7 * _day;
}

(int, int) _america(int year, int standard) => (
      _sunday(year, 3, 2) + 2 * _hour - standard,
      _sunday(year, 11, 1) + _hour - standard
    );
(int, int) _europe(int year, int standard) =>
    (_sunday(year, 3, 0) + _hour, _sunday(year, 10, 0) + _hour);
(int, int) _australia(int year, int standard) => (
      _sunday(year, 10, 1) + 2 * _hour - standard,
      _sunday(year, 4, 1) + 2 * _hour - standard
    );
(int, int) _newZealand(int year, int standard) => (
      _sunday(year, 9, 0) + 2 * _hour - standard,
      _sunday(year, 4, 1) + 2 * _hour - standard
    );

/// By their rules of today: right since 2010, and since 2024 for some with
/// [_fixed] hours that had other ones before. Places whose rules are not here,
/// such as Cairo, are not known.
final _rules = <(double, _Summer), String>{
  (-5, _america): 'America/New_York America/Toronto America/Detroit US/Eastern',
  (-6, _america): 'America/Chicago US/Central',
  (-7, _america): 'America/Denver US/Mountain',
  (-8, _america): 'America/Los_Angeles US/Pacific',
  (-9, _america): 'America/Anchorage America/Juneau',
  (-4, _america): 'America/Halifax',
  (0, _europe): 'Europe/London Europe/Dublin Europe/Lisbon',
  (1, _europe): 'Europe/Berlin Europe/Paris Europe/Madrid Europe/Rome '
      'Europe/Amsterdam Europe/Brussels Europe/Luxembourg Europe/Zurich '
      'Europe/Vienna Europe/Prague Europe/Budapest Europe/Belgrade '
      'Europe/Warsaw Europe/Copenhagen Europe/Stockholm Europe/Oslo '
      'Europe/Malta',
  (2, _europe): 'Europe/Athens Europe/Helsinki Europe/Riga Europe/Tallinn '
      'Europe/Vilnius Europe/Bucharest Europe/Sofia Europe/Kiev Europe/Kyiv '
      'Asia/Nicosia',
  (10, _australia): 'Australia/Sydney Australia/Melbourne Australia/Hobart '
      'Australia/Canberra Australia/ACT Australia/NSW Australia/Victoria',
  (9.5, _australia): 'Australia/Adelaide',
  (12, _newZealand): 'Pacific/Auckland',
};
final _fixed = <double, String>{
  -10: 'Pacific/Honolulu US/Hawaii',
  -7: 'America/Phoenix',
  -6: 'America/Mexico_City America/El_Salvador',
  -5: 'America/Bogota America/Lima America/Panama',
  -4: 'America/Caracas',
  -3: 'America/Argentina/Buenos_Aires America/Buenos_Aires America/Sao_Paulo',
  0: 'UTC GMT Etc/UTC Etc/GMT Atlantic/Reykjavik Africa/Accra',
  1: 'Africa/Lagos Africa/Algiers Africa/Tunis',
  2: 'Africa/Johannesburg',
  3: 'Europe/Istanbul Asia/Istanbul Europe/Moscow Africa/Nairobi Asia/Riyadh '
      'Asia/Kuwait Asia/Bahrain Asia/Qatar Asia/Baghdad',
  3.5: 'Asia/Tehran',
  4: 'Asia/Dubai Asia/Muscat Asia/Baku Asia/Tbilisi Asia/Yerevan',
  5: 'Asia/Karachi Asia/Tashkent Asia/Almaty Asia/Ashgabat',
  5.5: 'Asia/Kolkata Asia/Calcutta Asia/Colombo',
  5.75: 'Asia/Kathmandu Asia/Katmandu',
  6: 'Asia/Dhaka',
  6.5: 'Asia/Yangon Asia/Rangoon',
  7: 'Asia/Jakarta Asia/Bangkok Asia/Ho_Chi_Minh Asia/Saigon Asia/Phnom_Penh',
  8: 'Asia/Singapore Asia/Kuala_Lumpur Asia/Manila Asia/Hong_Kong '
      'Asia/Shanghai Asia/Chongqing Asia/Taipei Asia/Makassar Asia/Brunei '
      'Australia/Perth',
  9: 'Asia/Tokyo Asia/Seoul Asia/Jayapura',
  9.5: 'Australia/Darwin',
  10: 'Australia/Brisbane Pacific/Guam',
};

/// The clock of a place, with its summer time. Without a database: the rules of
/// today, right since 2010 for most places.
final class PlaceClock {
  PlaceClock._(double hours, [this._summer])
      : _standard = (hours * _hour).round();

  static final _all = <String, PlaceClock?>{
    for (final MapEntry(key: (hours, summer), value: names) in _rules.entries)
      for (final name in names.split(' ')) name: PlaceClock._(hours, summer),
    for (final MapEntry(key: hours, value: names) in _fixed.entries)
      for (final name in names.split(' ')) name: PlaceClock._(hours),
  };

  static final _distance =
      RegExp(r'^(?:UTC|GMT)?([+-])(\d{1,2})(?::?([0-5]\d))?$');

  /// Of a name such as `America/New_York` or `UTC+5:30`; null: not known.
  static PlaceClock? of(String name) => _all[name] ??= () {
        final m = _distance.firstMatch(name.replaceAll(' ', ''));
        if (m == null) return null;
        final hours = int.parse(m[2]!) + int.parse(m[3] ?? '0') / 60;
        return hours > 14 ? null : PlaceClock._(m[1] == '-' ? -hours : hours);
      }();

  final int _standard;
  final _Summer? _summer;
  int _year = 0, _begin = 0, _end = 0;

  /// How far it is ahead of UTC at [utc], in milliseconds.
  int offset(int utc) {
    final summer = _summer;
    if (summer == null) return _standard;
    final year =
        DateTime.fromMillisecondsSinceEpoch(utc + _standard, isUtc: true).year;
    if (year != _year) {
      final (begin, end) = summer(year, _standard);
      _begin = begin;
      _end = end;
      _year = year;
    }
    final on = _begin < _end
        ? utc >= _begin && utc < _end
        : utc >= _begin || utc < _end;
    return on ? _standard + _hour : _standard;
  }

  int local(int utc) => utc + offset(utc);

  /// When its clock shows [local].
  int utc(int local) {
    final near = local - offset(local - _standard);
    return local - offset(near);
  }

  /// What its clock shows, as if that was UTC.
  DateTime date(int utc) =>
      DateTime.fromMillisecondsSinceEpoch(local(utc), isUtc: true);
}
