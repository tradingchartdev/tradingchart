import 'dart:math' as math;
import 'dart:typed_data';

/// Read-only min/max lookup over an index range.
abstract interface class RangeQuery {
  /// Min and max over `first..last` inclusive.
  ({double low, double high}) query(int first, int last);
}

/// Range min/max over a growing array: an iterative segment tree with
/// O(log n) query and point update. Non-finite values are ignored.
final class RangeMinMax implements RangeQuery {
  RangeMinMax() {
    _alloc(1);
  }

  late int _size;
  late Float64List _min;
  late Float64List _max;

  void _alloc(int leaves) {
    _size = 1;
    while (_size < leaves) {
      _size <<= 1;
    }
    _min = Float64List(2 * _size)..fillRange(0, 2 * _size, double.infinity);
    _max = Float64List(2 * _size)
      ..fillRange(0, 2 * _size, double.negativeInfinity);
  }

  /// Rebuilds from [length] values.
  void build(
      int length, double Function(int i) low, double Function(int i) high) {
    _alloc(length);
    final min = _min, max = _max, size = _size;
    for (var i = 0; i < length; i++) {
      final l = low(i), h = high(i);
      if (l.isFinite) min[size + i] = l; // the others are empty by now
      if (h.isFinite) max[size + i] = h;
    }
    _rebuildParents(length);
  }

  /// Sets index [i], growing when [i] is past the current room.
  void set(int i, double low, double high) {
    if (i >= _size) _grow(i + 1);
    var p = _size + i;
    _min[p] = _finiteOr(low, double.infinity);
    _max[p] = _finiteOr(high, double.negativeInfinity);
    for (p >>= 1; p >= 1; p >>= 1) {
      _min[p] = math.min(_min[2 * p], _min[2 * p + 1]);
      _max[p] = math.max(_max[2 * p], _max[2 * p + 1]);
    }
  }

  /// Min of lows and max of highs over [first]..[last] inclusive.
  /// `(infinity, -infinity)` when every value there was ignored.
  @override
  ({double low, double high}) query(int first, int last) {
    var lo = double.infinity, hi = double.negativeInfinity;
    var l = first + _size, r = last + _size + 1;
    while (l < r) {
      if (l.isOdd) {
        lo = math.min(lo, _min[l]);
        hi = math.max(hi, _max[l]);
        l++;
      }
      if (r.isOdd) {
        r--;
        lo = math.min(lo, _min[r]);
        hi = math.max(hi, _max[r]);
      }
      l >>= 1;
      r >>= 1;
    }
    return (low: lo, high: hi);
  }

  void _grow(int leaves) {
    final oldMin = _min, oldMax = _max, oldSize = _size;
    _alloc(leaves * 2);
    _min.setRange(_size, _size + oldSize, oldMin, oldSize);
    _max.setRange(_size, _size + oldSize, oldMax, oldSize);
    _rebuildParents(oldSize);
  }

  /// Those above the first [length] leaves; the others stay empty.
  void _rebuildParents(int length) {
    final min = _min, max = _max;
    var first = _size >> 1, last = (_size + length - 1) >> 1;
    for (; first >= 1; first >>= 1, last >>= 1) {
      for (var p = first; p <= last; p++) {
        // Much faster than math.min, and no value here is NaN.
        final a = min[2 * p], b = min[2 * p + 1];
        final c = max[2 * p], d = max[2 * p + 1];
        min[p] = a < b ? a : b;
        max[p] = c > d ? c : d;
      }
    }
  }
}

double _finiteOr(double v, double fallback) => v.isFinite ? v : fallback;
