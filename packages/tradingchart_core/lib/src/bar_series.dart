import 'dart:math' as math;
import 'dart:typed_data';

import 'bar.dart';

/// Read-only view of bars, oldest first. Accessors such as [close] do not
/// check the index: callers keep `0 <= i < length`.
abstract interface class BarData {
  int get length;
  bool get isEmpty;
  double time(int i);
  double open(int i);
  double high(int i);
  double low(int i);
  double close(int i);
  double volume(int i);
  Bar operator [](int i);
}

/// Places on the time axis: `i` is where bar `i` starts. Between two bars in
/// proportion, outside them in steps of `step` ms. They need a bar.
extension BarTimes on BarData {
  /// How many bars start at or before [time].
  int countUntil(num time) {
    final b = this;
    // Drawings ask thousands of times per frame.
    if (b is BarSeries) return b._countUntil(time.toDouble());
    var lo = 0, hi = length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      this.time(mid) <= time ? lo = mid + 1 : hi = mid;
    }
    return lo;
  }

  double timeAt(double index, double step) {
    final last = length - 1;
    if (index <= 0) return time(0) + index * step;
    if (index >= last) return time(last) + (index - last) * step;
    final i = index.floor(), from = time(i);
    return from + (index - i) * (time(i + 1) - from);
  }

  /// The inverse of [timeAt].
  double indexAt(double time, double step) {
    final i = countUntil(time) - 1;
    if (i < 0) return (time - this.time(0)) / step;
    final from = this.time(i);
    final length = i == this.length - 1 ? step : this.time(i + 1) - from;
    return i + (time - from) / length;
  }
}

/// Columnar OHLCV storage: one [Float64List] per field, with free room at
/// both ends so [prepend] (older history) and [append] (live bars) rarely copy.
///
/// Times are UTC milliseconds stored as doubles (exact up to 2^53; Int64List
/// does not exist on the web). Accessors such as [close] do not check the
/// index: callers keep `0 <= i < length`.
final class BarSeries implements BarData {
  static const _minCapacity = 256;

  List<Float64List> _cols = List.generate(6, (_) => Float64List(_minCapacity));
  int _start = _minCapacity ~/ 2;
  int _length = 0;

  @override
  int get length => _length;
  @override
  bool get isEmpty => _length == 0;

  @override
  double time(int i) => _cols[0][_start + i];
  @override
  double open(int i) => _cols[1][_start + i];
  @override
  double high(int i) => _cols[2][_start + i];
  @override
  double low(int i) => _cols[3][_start + i];
  @override
  double close(int i) => _cols[4][_start + i];
  @override
  double volume(int i) => _cols[5][_start + i];

  /// The last answer of [_countUntil]: the next point of a drawing is mostly
  /// at the same bar or the one after it.
  int _near = 0;

  int _countUntil(double time) {
    final times = _cols[0], start = _start;
    var lo = 0, hi = _length;
    for (var k = _near; k > 0 && k < hi && k <= _near + 1; k++) {
      if (times[start + k - 1] <= time && time < times[start + k]) {
        return _near = k;
      }
    }
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      times[start + mid] <= time ? lo = mid + 1 : hi = mid;
    }
    return _near = lo;
  }

  @override
  Bar operator [](int i) {
    RangeError.checkValidIndex(i, this, 'i', _length);
    return Bar(
      time: time(i).toInt(),
      open: open(i),
      high: high(i),
      low: low(i),
      close: close(i),
      volume: volume(i),
    );
  }

  /// Replaces everything with [bars] (strictly increasing time).
  void setAll(List<Bar> bars) {
    _validate(bars);
    final capacity = math.max(_minCapacity, bars.length * 2);
    _cols = List.generate(6, (_) => Float64List(capacity));
    _start = (capacity - bars.length) ~/ 2;
    for (var k = 0; k < bars.length; k++) {
      _put(_start + k, bars[k]);
    }
    _length = bars.length;
  }

  /// Inserts older [bars] before the first bar.
  void prepend(List<Bar> bars) {
    if (bars.isEmpty) return;
    _validate(bars);
    if (_length > 0 && bars.last.time >= time(0)) {
      throw ArgumentError('prepended bars must be older than the first bar');
    }
    _ensureRoom(front: bars.length, back: 0);
    _start -= bars.length;
    for (var k = 0; k < bars.length; k++) {
      _put(_start + k, bars[k]);
    }
    _length += bars.length;
  }

  /// Adds a bar newer than the last one.
  void append(Bar bar) {
    _validate([bar]);
    if (_length > 0 && bar.time <= time(_length - 1)) {
      throw ArgumentError('appended bar must be newer than the last bar');
    }
    _ensureRoom(front: 0, back: 1);
    _put(_start + _length, bar);
    _length++;
  }

  /// Replaces the last bar; [bar] must have the same time.
  void updateLast(Bar bar) {
    if (_length == 0 || bar.time != time(_length - 1)) {
      throw ArgumentError(
          'updateLast needs a bar with the same time as the last bar');
    }
    _validate([bar]);
    _put(_start + _length - 1, bar);
  }

  void _ensureRoom({required int front, required int back}) {
    final capacity = _cols[0].length;
    if (_start >= front && capacity - _start - _length >= back) return;
    final next = math.max(_minCapacity, (_length + front + back) * 2);
    final start = front + (next - _length - front - back) ~/ 2;
    _cols = [
      for (final col in _cols)
        Float64List(next)..setRange(start, start + _length, col, _start),
    ];
    _start = start;
  }

  void _put(int at, Bar b) {
    _cols[0][at] = b.time.toDouble();
    _cols[1][at] = b.open;
    _cols[2][at] = b.high;
    _cols[3][at] = b.low;
    _cols[4][at] = b.close;
    _cols[5][at] = b.volume;
  }

  static void _validate(List<Bar> bars) {
    for (var k = 0; k < bars.length; k++) {
      final b = bars[k];
      if (!(b.open.isFinite &&
          b.high.isFinite &&
          b.low.isFinite &&
          b.close.isFinite &&
          b.volume.isFinite)) {
        throw ArgumentError('bar $k has a non-finite value: $b');
      }
      if (b.low > b.high) throw ArgumentError('bar $k has low > high: $b');
      if (b.volume < 0) throw ArgumentError('bar $k has negative volume: $b');
      if (k > 0 && b.time <= bars[k - 1].time) {
        throw ArgumentError(
            'bars must be in strictly increasing time order (index $k)');
      }
    }
  }
}
