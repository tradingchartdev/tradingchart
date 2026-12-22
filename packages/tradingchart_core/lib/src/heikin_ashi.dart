import 'dart:math' as math;
import 'dart:typed_data';

import 'bar.dart';
import 'bar_series.dart';

/// Heikin Ashi bars over [source], which supplies time and volume.
///
/// Call [rebuild] after the source is replaced or gets older bars, and
/// [update] after its last bar is replaced or one bar is appended.
final class HeikinAshi implements BarData {
  HeikinAshi(this.source) {
    rebuild();
  }

  final BarData source;
  var _o = Float64List(0), _h = Float64List(0);
  var _l = Float64List(0), _c = Float64List(0);
  int _length = 0;

  @override
  int get length => _length;
  @override
  bool get isEmpty => _length == 0;
  @override
  double time(int i) => source.time(i);
  @override
  double open(int i) => _o[i];
  @override
  double high(int i) => _h[i];
  @override
  double low(int i) => _l[i];
  @override
  double close(int i) => _c[i];
  @override
  double volume(int i) => source.volume(i);

  @override
  Bar operator [](int i) {
    RangeError.checkValidIndex(i, this, 'i', _length);
    return Bar(
      time: time(i).toInt(),
      open: _o[i],
      high: _h[i],
      low: _l[i],
      close: _c[i],
      volume: volume(i),
    );
  }

  /// Recomputes every bar.
  void rebuild() {
    _length = 0;
    _room(source.length);
    for (var i = 0; i < source.length; i++) {
      _put(i);
    }
    _length = source.length;
  }

  /// Recomputes the last bar, appending one when the source grew by one.
  void update() {
    final n = source.length;
    if (n == 0 || (n != _length && n != _length + 1)) return rebuild();
    _room(n);
    _put(n - 1);
    _length = n;
  }

  void _put(int i) {
    final o = source.open(i), h = source.high(i);
    final l = source.low(i), c = source.close(i);
    final hc = (o + h + l + c) / 4;
    final ho = i == 0 ? (o + c) / 2 : (_o[i - 1] + _c[i - 1]) / 2;
    _o[i] = ho;
    _c[i] = hc;
    _h[i] = math.max(h, math.max(ho, hc));
    _l[i] = math.min(l, math.min(ho, hc));
  }

  void _room(int n) {
    if (_o.length >= n) return;
    final capacity = math.max(256, n * 2);
    Float64List grow(Float64List old) =>
        Float64List(capacity)..setRange(0, _length, old);
    _o = grow(_o);
    _h = grow(_h);
    _l = grow(_l);
    _c = grow(_c);
  }
}
