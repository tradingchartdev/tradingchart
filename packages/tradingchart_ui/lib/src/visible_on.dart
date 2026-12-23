import 'package:tradingchart_widget/tradingchart_widget.dart';

/// The units a drawing can be shown on, with their names and highest counts.
const intervalUnits = {
  TimeframeUnit.seconds: ('Seconds', 59),
  TimeframeUnit.minutes: ('Minutes', 59),
  TimeframeUnit.hours: ('Hours', 24),
  TimeframeUnit.days: ('Days', 366),
  TimeframeUnit.weeks: ('Weeks', 52),
  TimeframeUnit.months: ('Months', 12),
};

/// The ranges that hold [interval], and with [above] or [below] also every
/// longer or shorter one.
List<TimeframeRange> rangesAt(Duration interval,
    {bool above = false, bool below = false}) {
  const day = Duration.millisecondsPerDay;
  final real = interval.inMilliseconds;
  // Months are 28 to 31 days long; 4 weeks are weeks.
  final ms = real > 28 * day && real <= 31 * day ? 30 * day : real;
  final own = TimeframeUnit.values.lastWhere((u) => ms % u.ms == 0, orElse: () {
    return TimeframeUnit.seconds;
  });
  final n = ms ~/ own.ms < 1 ? 1 : ms ~/ own.ms;
  return [
    for (final MapEntry(key: unit, value: (_, max)) in intervalUnits.entries)
      if (unit == own)
        TimeframeRange(unit, below ? 1 : n, above && max > n ? max : n)
      else if (above && (ms / unit.ms).ceil() <= max && unit.ms > own.ms)
        TimeframeRange(unit, (ms / unit.ms).ceil(), max)
      else if (above && unit.ms < own.ms && ms ~/ unit.ms < max)
        TimeframeRange(unit, ms ~/ unit.ms + 1, max)
      else if (below && ms >= unit.ms)
        TimeframeRange(unit, 1, ms ~/ unit.ms < max ? ms ~/ unit.ms : max),
  ];
}
