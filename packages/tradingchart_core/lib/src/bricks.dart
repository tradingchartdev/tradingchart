import 'dart:math' as math;
import 'dart:typed_data';

import 'bar.dart';
import 'bar_series.dart';
import 'model/chart_type.dart';

/// Bars that a move of the price makes, not time: [ChartType.renko] or
/// [ChartType.range]. Made of the closes of [source].
///
/// The last one always forms: its close is the last price. Those that the last
/// bar of [source] made can vanish until it is over: see [settled]. Call
/// [rebuild] after the source is replaced or gets older bars, and [update]
/// after its last bar is replaced or one bar is appended.
final class Bricks implements BarData {
  /// [size]: the move, above 0; null: [usualSize]. [days]: the bars of [source]
  /// are a day or longer.
  Bricks(this.source, this.type, {double? size, this.days = false})
      : assert(type.isBricks),
        _wanted = size ?? usualSize(source),
        _size = 1 {
    rebuild();
  }

  /// With more than this the size doubles, until there are fewer.
  static const most = 20000;

  /// With more than this in one bar the price jumps: it was a wrong one, or
  /// the size does not fit the symbol.
  static const mostInBar = 200;

  static const _day = 86400000;

  final BarData source;
  final ChartType type;
  final bool days;
  final double _wanted;

  double _size;

  /// The move that makes one.
  double get size => _size;

  final _cols = List.generate(6, (_) => Float64List(256));
  int _length = 0;

  /// How many bars of [source] are in here.
  int _read = 0;

  /// Those before this one can no longer change.
  int get settled => _settled;
  int _settled = 0;

  // The one that forms. Renko counts in steps of the size: no rounding errors.
  int _top = 0, _bottom = 0;
  double _start = 0, _open = 0, _high = 0, _low = 0, _close = 0, _volume = 0;

  /// All that was made, also those that were jumped over.
  int _made = 0;
  late (int, int, double, double, double, double, double, double) _saved;

  bool get _renko => type == ChartType.renko;

  /// The usual move of the last 14 full bars, in two digits.
  static double usualSize(BarData bars) {
    final n = bars.length;
    if (n == 0) return 1;
    final to = math.max(1, n - 1), from = math.max(0, to - 14);
    var sum = 0.0;
    for (var i = from; i < to; i++) {
      final before = i == 0 ? bars.close(0) : bars.close(i - 1);
      sum += math.max(bars.high(i), before) - math.min(bars.low(i), before);
    }
    final usual = sum / (to - from);
    final size = usual > 0 ? usual : bars.close(n - 1).abs() / 1000;
    return size > 0 ? double.parse(size.toStringAsPrecision(2)) : 1;
  }

  @override
  int get length => _length;
  @override
  bool get isEmpty => _length == 0;
  @override
  double time(int i) => _cols[0][i];
  @override
  double open(int i) => _cols[1][i];
  @override
  double high(int i) => _cols[2][i];
  @override
  double low(int i) => _cols[3][i];
  @override
  double close(int i) => _cols[4][i];
  @override
  double volume(int i) => _cols[5][i];

  @override
  Bar operator [](int i) {
    RangeError.checkValidIndex(i, this, 'i', _length);
    return Bar(
        time: time(i).toInt(),
        open: open(i),
        high: high(i),
        low: low(i),
        close: close(i),
        volume: volume(i));
  }

  void rebuild() {
    _size = _wanted;
    final n = source.length;
    while (true) {
      _length = _made = 0;
      for (var i = 0; i < n - 1 && _made <= most; i++) {
        _add(i);
      }
      if (_made <= most) break;
      _size *= 2;
    }
    _read = n;
    _settled = _length;
    if (n > 0) _last();
  }

  /// The first one that is not what it was: all before it are.
  int update() {
    final n = source.length;
    if (n == 0 || _read == 0 || (n != _read && n != _read + 1)) {
      rebuild();
      return 0;
    }
    final from = _settled, was = _length;
    final old = [for (final c in _cols) c.sublist(from, was)];
    _length = from;
    final s = _saved;
    _top = s.$1;
    _bottom = s.$2;
    _start = s.$3;
    _open = s.$4;
    _high = s.$5;
    _low = s.$6;
    _close = s.$7;
    _volume = s.$8;
    if (n > _read) {
      _add(n - 2);
      _settled = _length;
      _read = n;
    }
    _last();
    var same = from;
    while (same < was &&
        same < _length &&
        Iterable<int>.generate(6)
            .every((k) => old[k][same - from] == _cols[k][same])) {
      same++;
    }
    return same;
  }

  /// The running bar of the source, and the one that forms.
  void _last() {
    _saved = (_top, _bottom, _start, _open, _high, _low, _close, _volume);
    _add(_read - 1);
    _emit(_high, _low, _close);
  }

  void _add(int i) {
    final t = source.time(i), price = source.close(i);
    if (i == 0) {
      _begin(t, price);
    } else if (!_renko && _period(t) != _period(source.time(i - 1))) {
      // Else each bar would depend on where the history begins.
      _emit(_high, _low, _close);
      _begin(t, price);
    }
    _volume += source.volume(i);
    if (_renko) {
      _high = math.max(_high, source.high(i));
      _low = math.min(_low, source.low(i));
    }
    // Prices such as 0.1 + 0.2 are not exact.
    final near = _size * 1e-6;
    for (var made = 1;; made++) {
      final bool up;
      final double to;
      if (_renko) {
        up = price >= (_top + 1) * _size - near;
        if (!up && price > (_bottom - 1) * _size + near) break;
        to = (up ? _top + 1 : _bottom - 1) * _size;
      } else {
        up = price > _low + _size + near;
        if (!up && price >= _high - _size - near) break;
        to = up ? _low + _size : _high - _size;
      }
      _made++;
      if (made > mostInBar) {
        _begin(_start, price);
        break;
      }
      if (_renko) {
        _open = (up ? _top : _bottom) * _size;
        up ? _bottom = _top++ : _top = _bottom--;
      }
      _emit(up ? to : _high, up ? _low : to, to);
      _start = t + made;
      _open = _high = _low = to;
      _volume = 0;
    }
    _high = math.max(_high, price);
    _low = math.min(_low, price);
    _close = price;
  }

  void _begin(double time, double price) {
    _start = time;
    _volume = 0;
    _top = _bottom = (price / _size).round();
    _open = _renko ? _top * _size : price;
    _high = math.max(_open, price);
    _low = math.min(_open, price);
    _close = price;
  }

  /// A week, from Sunday; a year for days.
  int _period(double time) => days
      ? DateTime.fromMillisecondsSinceEpoch(time.toInt(), isUtc: true).year
      : (time ~/ _day + 4) ~/ 7;

  void _emit(double high, double low, double close) {
    if (_length == _cols[0].length) {
      for (var k = 0; k < 6; k++) {
        _cols[k] = Float64List(_length * 2)..setRange(0, _length, _cols[k]);
      }
    }
    final values = [
      _start,
      _open,
      math.max(high, _open),
      math.min(low, _open),
      close,
      _volume
    ];
    for (var k = 0; k < 6; k++) {
      _cols[k][_length] = values[k];
    }
    _length++;
  }
}
