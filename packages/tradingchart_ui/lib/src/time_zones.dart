/// What the user can choose: the app's own zone, that of this device, UTC and
/// every offset in use. No cities: their summer time needs a database.
const chartTimeZones = <String>[
  'Default', 'Device', 'UTC', //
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
/// the device is the one at [now]. Throws [ArgumentError] for others.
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
  final minutes =
      int.parse(zone.substring(4, 6)) * 60 + int.parse(zone.substring(7));
  return Duration(minutes: zone[3] == '-' ? -minutes : minutes);
}
