import 'dart:math' as math;

import 'bar.dart';

const _minute = Duration.millisecondsPerMinute;
const _day = Duration.millisecondsPerDay;

enum BarUnit {
  /// 1 to 59.
  second('S', Duration.millisecondsPerSecond, 59),

  /// 1 to 1440.
  minute('', _minute, 1440),

  /// 1 to 365.
  day('D', _day, 365),

  /// 1 to 52, from Monday.
  week('W', 7 * _day, 52),

  /// 1 to 12, from the 1st.
  month('M', 30 * _day, 12);

  const BarUnit(this._letter, this._ms, this._max);

  final String _letter;

  /// About; exact except for months.
  final int _ms;
  final int _max;
}

/// The length of a bar: 30 seconds, 5 minutes, 1 day, 3 months. All times are
/// UTC milliseconds.
final class Timeframe implements Comparable<Timeframe> {
  /// Throws [ArgumentError] when [count] is outside the limits of [unit].
  Timeframe(this.unit, this.count) {
    if (count < 1 || count > unit._max) {
      throw ArgumentError.value(count, 'count', 'must be 1 to ${unit._max}');
    }
  }

  Timeframe.seconds(int count) : this(BarUnit.second, count);
  Timeframe.minutes(int count) : this(BarUnit.minute, count);

  /// Reads [text]: `30S`, `15` (minutes), `1D`, `1W`, `3M`. Throws
  /// [FormatException] for anything else.
  factory Timeframe.parse(String text) {
    final m = RegExp(r'^(\d{1,4})([SDWM]?)$').firstMatch(text);
    if (m != null) {
      final unit = BarUnit.values.firstWhere((u) => u._letter == m[2]);
      final count = int.parse(m[1]!);
      if (count >= 1 && count <= unit._max) return Timeframe(unit, count);
    }
    throw FormatException('not a timeframe', text);
  }

  /// Reads what a person types: `30s`, `5` or `5m`, `2h`, `1d`, `3M`. Null
  /// when it is not a timeframe. A small `m` is minutes, a big one months.
  static Timeframe? read(String typed) {
    final m = RegExp(r'^(\d{1,4}) ?([a-zA-Z]?)$').firstMatch(typed.trim());
    if (m == null) return null;
    var count = int.parse(m[1]!);
    final letter = m[2]!;
    if (letter == 'h' || letter == 'H') count *= 60;
    final unit = switch (letter) {
      '' || 'm' || 'h' || 'H' => BarUnit.minute,
      's' || 'S' => BarUnit.second,
      'd' || 'D' => BarUnit.day,
      'w' || 'W' => BarUnit.week,
      'M' => BarUnit.month,
      _ => null,
    };
    return unit == null || count < 1 || count > unit._max
        ? null
        : Timeframe(unit, count);
  }

  final BarUnit unit;
  final int count;

  /// For [Timeframe.parse] and JSON.
  String get text => '$count${unit._letter}';

  /// To show: `30s`, `15m`, `4h`, `1D`, `3M`.
  String get label => switch (unit) {
        BarUnit.second => '${count}s',
        BarUnit.minute => count % 60 == 0 ? '${count ~/ 60}h' : '${count}m',
        _ => text,
      };

  /// How long a bar is; months count 30 days. See [next] for the exact end.
  Duration get duration => Duration(milliseconds: count * unit._ms);

  /// The start of the bar that holds [time]. Seconds and minutes count from
  /// midnight, so the last bar of a day can be shorter.
  int start(int time) {
    final day = (time / _day).floor(); // also before 1970
    switch (unit) {
      case BarUnit.second || BarUnit.minute:
        final length = count * unit._ms, from = day * _day;
        return from + (time - from) ~/ length * length;
      case BarUnit.day:
        return (day - day % count) * _day;
      case BarUnit.week: // 1970-01-01 was a Thursday
        final week = ((day + 3) / 7).floor();
        return ((week - week % count) * 7 - 3) * _day;
      case BarUnit.month:
        final d = DateTime.fromMillisecondsSinceEpoch(time, isUtc: true);
        final month = d.year * 12 + d.month - 1;
        return _month(month - month % count);
    }
  }

  /// The start of the bar after the one that starts at [start].
  int next(int start) {
    switch (unit) {
      case BarUnit.second || BarUnit.minute:
        final midnight = ((start / _day).floor() + 1) * _day;
        return math.min(start + count * unit._ms, midnight);
      case BarUnit.day || BarUnit.week:
        return start + count * unit._ms;
      case BarUnit.month:
        final d = DateTime.fromMillisecondsSinceEpoch(start, isUtc: true);
        return _month(d.year * 12 + d.month - 1 + count);
    }
  }

  static int _month(int m) =>
      DateTime.utc(m ~/ 12, m % 12 + 1).millisecondsSinceEpoch;

  /// Whether whole bars of [smaller] fit into each bar of this one.
  bool canBuildFrom(Timeframe smaller) {
    if (smaller == this) return false;
    bool short(BarUnit u) => u.index <= BarUnit.minute.index;
    if (short(smaller.unit)) {
      final small = smaller.count * smaller.unit._ms;
      return (short(unit) ? count * unit._ms : _day) % small == 0;
    }
    if (smaller.unit == unit) return count % smaller.count == 0;
    return smaller.unit == BarUnit.day && smaller.count == 1 && !short(unit);
  }

  /// By length.
  @override
  int compareTo(Timeframe other) {
    final c = duration.compareTo(other.duration);
    return c != 0 ? c : unit.index - other.unit.index;
  }

  @override
  bool operator ==(Object other) =>
      other is Timeframe && other.unit == unit && other.count == count;

  @override
  int get hashCode => Object.hash(unit, count);

  @override
  String toString() => text;
}

/// One price at one moment; [volume] is what was traded with it, or 0.
typedef PriceTick = ({int time, double price, double volume});

/// From a server's day to the UTC day it is meant for: bars of whole days
/// that start at 22:00 belong to the next date.
int _shift(int time) {
  final late = time % _day;
  return late > _day ~/ 2 ? _day - late : -late;
}

/// The day, at midnight UTC, that a bar of whole days is meant for when it
/// starts at [time]: a server's Monday can start on Sunday at 22:00 UTC.
int tradingDay(int time) => time + _shift(time);

bool _wholeDays(Timeframe t) => t.unit.index >= BarUnit.day.index;

/// Whether the bars after one at [last] go on from it in equal steps: whole
/// days, and shorter bars of a server that does not count from midnight UTC,
/// such as 4 hours from 22:00 or 1 hour from 14:30.
bool _goesOn(int last, Timeframe t) => switch (t.unit) {
      BarUnit.day || BarUnit.week => true,
      BarUnit.month => false,
      _ => t.start(last) != last,
    };

/// The end of the bar of [t] that starts at [start], also when the server's
/// days do not start at midnight UTC.
int barEnd(int start, Timeframe t) {
  if (t.unit == BarUnit.month) {
    final s = _shift(start);
    return t.next(start + s) - s;
  }
  if (_goesOn(start, t)) return start + t.duration.inMilliseconds;
  return t.next(start);
}

/// Joins [bars] of the smaller timeframe [from], oldest first, into bars of
/// [t]. A first one that may miss its beginning is left out, unless the bars
/// are [complete]: there are no older ones. Bars of whole days that do not
/// start at midnight UTC keep their hour.
List<Bar> joinBars(List<Bar> bars, Timeframe from, Timeframe t,
    {bool complete = false}) {
  final out = <Bar>[];
  if (bars.isEmpty) return out;
  // Daylight saving can move the hour from bar to bar.
  int shift(Bar b) => _wholeDays(from) ? _shift(b.time) : 0;
  final first = bars.first.time + shift(bars.first);
  // Bars before this are the rest of one that may miss its beginning.
  final start = t.start(first);
  final skip = complete || start == first ? start : t.next(start);
  var end = skip;
  for (final b in bars) {
    final time = b.time + shift(b);
    if (time < skip) continue;
    if (time < end) {
      final last = out.last;
      out.last = Bar(
          time: last.time,
          open: last.open,
          high: math.max(last.high, b.high),
          low: math.min(last.low, b.low),
          close: b.close,
          volume: last.volume + b.volume);
      continue;
    }
    final start = t.start(time);
    end = t.next(start);
    out.add(Bar(
        time: start - shift(b),
        open: b.open,
        high: b.high,
        low: b.low,
        close: b.close,
        volume: b.volume));
  }
  return out;
}

/// The bar that starts with [tick].
Bar firstBar(PriceTick tick, Timeframe t) => Bar(
    time: t.start(tick.time),
    open: tick.price,
    high: tick.price,
    low: tick.price,
    close: tick.price,
    volume: tick.volume);

/// The newest bar after [tick]: [last] changed, or the next one. Null for a
/// tick from before [last]. Bars that do not start on the UTC grid go on from
/// [last].
Bar? addTick(Bar last, PriceTick tick, Timeframe t) {
  if (tick.time < last.time) return null;
  if (tick.time >= barEnd(last.time, t)) {
    final int start;
    if (_goesOn(last.time, t)) {
      final length = t.duration.inMilliseconds;
      start = last.time + (tick.time - last.time) ~/ length * length;
    } else {
      final s = _wholeDays(t) ? _shift(last.time) : 0;
      start = t.start(tick.time + s) - s;
    }
    return Bar(
        time: start,
        open: tick.price,
        high: tick.price,
        low: tick.price,
        close: tick.price,
        volume: tick.volume);
  }
  return Bar(
      time: last.time,
      open: last.open,
      high: math.max(last.high, tick.price),
      low: math.min(last.low, tick.price),
      close: tick.price,
      volume: last.volume + tick.volume);
}
