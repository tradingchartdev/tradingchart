import 'dart:math' as math;
import 'dart:ui';

/// Pane heights for [total] pixels split by [weights]. Every pane gets at
/// least [ChartFrame.minPaneHeight] when there is room for all of them,
/// taken from the taller panes in proportion to what they have above it.
List<double> paneHeights(double total, List<double> weights) {
  final sum = weights.fold(0.0, (a, b) => a + b);
  final h = [for (final w in weights) sum > 0 ? total * w / sum : 0.0];
  const min = ChartFrame.minPaneHeight;
  if (total < min * weights.length) return h;
  var need = 0.0, spare = 0.0;
  for (final x in h) {
    if (x < min) {
      need += min - x;
    } else {
      spare += x - min;
    }
  }
  if (need == 0) return h;
  return [for (final x in h) x < min ? min : x - need * (x - min) / spare];
}

/// Where the panes, their price axes and the time axis go in the chart box.
final class ChartFrame {
  const ChartFrame._(this.panes, this.axes, this.timeAxis, this.dividers);

  /// [only]: this pane takes all the room, the others have no height.
  factory ChartFrame.of(Size size, List<double> weights, {int? only}) {
    final w = math.max(0.0, size.width - priceAxisWidth);
    final n = weights.length;
    final gap = only == null ? dividerHeight : 0.0;
    final avail = math.max(0.0, size.height - timeAxisHeight - gap * (n - 1));
    final heights = only == null
        ? paneHeights(avail, weights)
        : [for (var i = 0; i < n; i++) i == only ? avail : 0.0];
    final panes = <Rect>[], axes = <Rect>[], dividers = <double>[];
    var y = 0.0;
    for (var i = 0; i < n; i++) {
      panes.add(Rect.fromLTWH(0, y, w, heights[i]));
      axes.add(Rect.fromLTWH(w, y, size.width - w, heights[i]));
      y += heights[i];
      if (only == null && i < n - 1) {
        dividers.add(y + dividerHeight / 2);
        y += dividerHeight;
      }
    }
    return ChartFrame._(
        panes,
        axes,
        Rect.fromLTWH(0, y, size.width, math.max(0.0, size.height - y)),
        dividers);
  }

  static const priceAxisWidth = 64.0;
  static const timeAxisHeight = 24.0;
  static const dividerHeight = 6.0;
  static const minPaneHeight = 40.0;

  /// Share of a pane's height used by an own-scale indicator (volume).
  static const ownScaleShare = 0.2;

  final List<Rect> panes;
  final List<Rect> axes;
  final Rect timeAxis;

  /// Centre y of the divider below pane i.
  final List<double> dividers;

  double get plotWidth => panes.first.width;

  /// Pane whose plot contains [p], or null.
  int? paneAt(Offset p) {
    for (var i = 0; i < panes.length; i++) {
      if (panes[i].contains(p)) return i;
    }
    return null;
  }

  /// Pane whose price axis contains [p], or null.
  int? axisAt(Offset p) {
    for (var i = 0; i < axes.length; i++) {
      if (axes[i].contains(p)) return i;
    }
    return null;
  }

  /// Divider at most [reach] from [y], or null.
  int? dividerAt(double y, [double reach = dividerHeight / 2]) {
    for (var i = 0; i < dividers.length; i++) {
      if ((y - dividers[i]).abs() <= reach) return i;
    }
    return null;
  }
}
