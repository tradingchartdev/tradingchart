import 'dart:math' as math;

/// Places for tags of [height] near [wanted] (centres), inside [top] to
/// [bottom], over no other and not over [taken]. Null: there is no room.
List<double?> spreadTags(List<double> wanted, double height,
    {required double top,
    required double bottom,
    ({double top, double bottom})? taken}) {
  final out = List<double?>.filled(wanted.length, null);
  final order = [for (var i = 0; i < wanted.length; i++) i]..sort((a, b) {
      final by = wanted[a].compareTo(wanted[b]);
      return by != 0 ? by : a - b;
    });
  int room(double lo, double hi) =>
      math.max(0, ((hi - lo) / height + 1e-9).floor());
  void place(Iterable<int> some, double lo, double hi) {
    final ids = some.take(room(lo, hi)).toList(), ys = <double>[];
    var least = lo + height / 2, most = hi - height / 2;
    for (final i in ids) {
      ys.add(math.max(wanted[i], least));
      least = ys.last + height;
    }
    for (var k = ids.length - 1; k >= 0; k--) {
      final y = math.min(ys[k], most);
      out[ids[k]] = y;
      most = y - height;
    }
  }

  if (taken == null) {
    place(order, top, bottom);
    return out;
  }
  final above = room(top, taken.top), below = room(taken.bottom, bottom);
  final price = taken.top + height / 2;
  var n = math.min(above, order.where((i) => wanted[i] < price).length);
  n = math.max(n, math.min(above, order.length - below));
  place(order.take(n), top, taken.top);
  place(order.skip(n), taken.bottom, bottom);
  return out;
}
