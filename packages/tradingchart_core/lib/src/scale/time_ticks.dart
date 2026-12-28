import '../bar_series.dart';
import '../timeframe.dart';

const _minute = 60000;
const _hour = 60 * _minute;
const _day = 24 * _hour;
const _week = 7 * _day;
const _dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _monthNames = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// Distance between time-axis labels: a fixed [ms], or whole calendar
/// [months] when [months] > 0.
final class TimeStep {
  const TimeStep.ms(this.ms) : months = 0;
  const TimeStep.months(this.months) : ms = 0;

  final int ms;
  final int months;

  int get approxMs => months > 0 ? months * 30 * _day : ms;
}

const timeSteps = [
  TimeStep.ms(5000),
  TimeStep.ms(10000),
  TimeStep.ms(15000),
  TimeStep.ms(30000),
  TimeStep.ms(_minute),
  TimeStep.ms(5 * _minute),
  TimeStep.ms(15 * _minute),
  TimeStep.ms(30 * _minute),
  TimeStep.ms(_hour),
  TimeStep.ms(2 * _hour),
  TimeStep.ms(4 * _hour),
  TimeStep.ms(6 * _hour),
  TimeStep.ms(12 * _hour),
  TimeStep.ms(_day),
  TimeStep.ms(2 * _day),
  TimeStep.ms(_week),
  TimeStep.months(1),
  TimeStep.months(3),
  TimeStep.months(6),
  TimeStep.months(12),
];

/// Smallest step whose labels land at least [minLabelPx] apart.
TimeStep pickTimeStep(double msPerPx, double minLabelPx) =>
    timeSteps.firstWhere((s) => s.approxMs >= msPerPx * minLabelPx,
        orElse: () => timeSteps.last);

/// The period that lines on the chart separate, for bars of [interval]: days,
/// weeks from 4 hours, months from 1 day and years from 1 month.
TimeStep periodStep(Duration interval) => switch (interval.inHours) {
      < 4 => const TimeStep.ms(_day),
      < 23 => const TimeStep.ms(_week), // a day can be 23 hours long
      < 28 * 24 => const TimeStep.months(1),
      _ => const TimeStep.months(12),
    };

/// Which label bucket [localMs] falls in. Weeks start on Monday.
int timeBucket(int localMs, TimeStep step) {
  if (step.months > 0) {
    final d = DateTime.fromMillisecondsSinceEpoch(localMs, isUtc: true);
    return (d.year * 12 + d.month - 1) ~/ step.months;
  }
  // 1970-01-01 was a Thursday; shifting by 3 days puts week edges on Monday.
  final shifted = step.ms == _week ? localMs + 3 * _day : localMs;
  return (shifted / step.ms).floor();
}

/// Bars in [first]..[last] that start a new bucket: where labels go. Bars of
/// [wholeDays] count as their [tradingDay], without [offsetMs].
/// [offsetAt] takes the place of [offsetMs] where that is not always the same.
List<int> timeTickIndices(
    BarData bars, int first, int last, TimeStep step, int offsetMs,
    {bool wholeDays = false, int Function(int time)? offsetAt}) {
  int bucket(int i) {
    final t = bars.time(i).toInt();
    return timeBucket(
        wholeDays ? tradingDay(t) : t + (offsetAt?.call(t) ?? offsetMs), step);
  }

  final out = <int>[];
  final from = first > 0 ? first - 1 : 0;
  var prev = bucket(from);
  for (var i = first; i <= last; i++) {
    final b = bucket(i);
    if (b != prev) out.add(i);
    prev = b;
  }
  return out;
}

/// What begins with a bar at [localMs] when the bar before it is at
/// [previousMs]: 2 a month, 1 a day, 0 neither.
int timeRank(int localMs, int previousMs) {
  bool begins(TimeStep step) =>
      timeBucket(localMs, step) != timeBucket(previousMs, step);
  return begins(const TimeStep.months(1))
      ? 2
      : begins(const TimeStep.ms(_day))
          ? 1
          : 0;
}

/// Short axis label for a tick at [localMs]. With the time of the bar before
/// it, [previousMs], the first bar of a day or a month has its name also when
/// it is later than midnight or the 1st, as after a weekend.
String formatTimeLabel(int localMs, TimeStep step, {int? previousMs}) {
  final d = DateTime.fromMillisecondsSinceEpoch(localMs, isUtc: true);
  final month = _monthNames[d.month - 1];
  if (step.months >= 12) return '${d.year}';
  if (step.months > 0) return d.month == 1 ? '${d.year}' : month;
  final rank = previousMs == null ? null : timeRank(localMs, previousMs);
  if (step.ms >= _day) {
    return (rank == null ? d.day == 1 : rank == 2) ? month : '${d.day}';
  }
  if (rank == null ? localMs % _day == 0 : rank > 0) return '${d.day} $month';
  return _clock(d);
}

/// Date and time in numbers, as in a field: `2026-12-21 14:05`.
String formatTimeFull(int localMs) {
  final d = DateTime.fromMillisecondsSinceEpoch(localMs, isUtc: true);
  return '${d.year}-${_two(d.month)}-${_two(d.day)} '
      '${_clock(d)}';
}

/// Label for the crosshair: `Mon 21 Dec 2026 14:05`, for a [wholeDay] without
/// the time.
String formatTimeLong(int localMs, {bool wholeDay = false}) {
  final d = DateTime.fromMillisecondsSinceEpoch(localMs, isUtc: true);
  return '${_dayNames[d.weekday - 1]} ${d.day} ${_monthNames[d.month - 1]} '
      '${d.year}${wholeDay ? '' : ' ${_clock(d)}'}';
}

/// `14:05`, or `14:05:30` with seconds.
String _clock(DateTime d) => '${_two(d.hour)}:${_two(d.minute)}'
    '${d.second == 0 ? '' : ':${_two(d.second)}'}';

String _two(int n) => n.toString().padLeft(2, '0');
