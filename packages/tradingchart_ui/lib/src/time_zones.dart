import 'package:tradingchart_core/tradingchart_core.dart' show PlaceClock;

/// What the user can choose: the app's own zone, that of this device, UTC,
/// cities with their summer time, and every offset in use.
const chartTimeZones = <String>[
  'Default', 'Device', 'UTC', //
  'America/Los_Angeles', 'America/Chicago', 'America/New_York',
  'America/Sao_Paulo', 'Europe/London', 'Africa/Lagos', 'Europe/Berlin',
  'Africa/Johannesburg', 'Europe/Athens', 'Europe/Istanbul', 'Europe/Moscow',
  'Asia/Dubai', 'Asia/Karachi', 'Asia/Kolkata', 'Asia/Colombo',
  'Asia/Kathmandu', 'Asia/Dhaka', 'Asia/Bangkok', 'Asia/Jakarta',
  'Asia/Singapore', 'Asia/Hong_Kong', 'Asia/Manila', 'Asia/Tokyo',
  'Australia/Sydney', 'Pacific/Auckland',
  'UTC-12:00', 'UTC-11:00', 'UTC-10:00', 'UTC-09:30', 'UTC-09:00',
  'UTC-08:00', 'UTC-07:00', 'UTC-06:00', 'UTC-05:00', 'UTC-04:00',
  'UTC-03:30', 'UTC-03:00', 'UTC-02:30', 'UTC-02:00', 'UTC-01:00',
  'UTC+01:00', 'UTC+02:00', 'UTC+03:00', 'UTC+03:30', 'UTC+04:00',
  'UTC+04:30', 'UTC+05:00', 'UTC+05:30', 'UTC+05:45', 'UTC+06:00',
  'UTC+06:30', 'UTC+07:00', 'UTC+08:00', 'UTC+08:45', 'UTC+09:00',
  'UTC+09:30', 'UTC+10:00', 'UTC+10:30', 'UTC+11:00', 'UTC+12:00',
  'UTC+12:45', 'UTC+13:00', 'UTC+13:45', 'UTC+14:00',
];

/// The offset of [zone], one of [chartTimeZones]; null for `Default`. That of
/// the device and of cities is the one at [now]; [clockOf] has it for each
/// time. Throws [ArgumentError] for others.
Duration? timeZoneOf(String zone, DateTime now) {
  if (!chartTimeZones.contains(zone)) {
    throw ArgumentError.value(zone, 'zone', 'not in chartTimeZones');
  }
  switch (zone) {
    case 'Default':
      return null;
    case 'Device':
      return now.toLocal().timeZoneOffset;
    case 'UTC':
      return Duration.zero;
  }
  if (zone.contains('/')) {
    return Duration(
        milliseconds: PlaceClock.of(zone)!.offset(now.millisecondsSinceEpoch));
  }
  final minutes =
      int.parse(zone.substring(4, 6)) * 60 + int.parse(zone.substring(7));
  return Duration(minutes: zone[3] == '-' ? -minutes : minutes);
}

/// How far [zone], one of [chartTimeZones], is ahead of UTC at a time (both
/// ms), for `TradingChartController.offsetAt`. Null for `Default`.
int Function(int time)? clockOf(String zone) => switch (zone) {
      'Default' => null,
      'Device' => deviceClock,
      'UTC' => _noOffset,
      _ => PlaceClock.of(zone)?.offset,
    };

/// How far the clock of this device is ahead of UTC at [time] (both ms).
int deviceClock(int time) =>
    DateTime.fromMillisecondsSinceEpoch(time).timeZoneOffset.inMilliseconds;

int _noOffset(int time) => 0;

/// `New York (UTC-05:00)`, with the offset at [now]; others as they are.
String timeZoneName(String zone, DateTime now) {
  if (!zone.contains('/')) return zone;
  final m = timeZoneOf(zone, now)!.inMinutes;
  String two(int n) => '$n'.padLeft(2, '0');
  final off = '${m < 0 ? '-' : '+'}${two(m.abs() ~/ 60)}:${two(m.abs() % 60)}';
  return '${zone.split('/').last.replaceAll('_', ' ')} (UTC$off)';
}
