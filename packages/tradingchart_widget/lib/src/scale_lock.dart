import 'dart:ui' show Offset;

import 'controller.dart';
import 'render/scene.dart';

/// Needs a chart that shows the controller; before that nothing is found and
/// nothing is locked.
extension ScaleLock on TradingChartController {
  /// Keeps pane [paneId]'s scale as the chart shows it now, or lets it go: it
  /// then stays where it is until the user moves it.
  void lockScale(String paneId, bool locked) {
    final pane = panes.panes.where((p) => p.id == paneId).firstOrNull;
    if (pane == null || pane.scale.locked == locked) return;
    final s = pane.scale;
    final double min, max;
    if (s.auto) {
      final shown = ChartScene.last(this)
          ?.panes
          .where((p) => p.pane.id == paneId)
          .firstOrNull
          ?.price;
      if (shown == null || !(shown.min < shown.max)) return;
      (min, max) = (shown.min, shown.max);
    } else {
      (min, max) = (s.min!, s.max!);
    }
    setScale(paneId, s.manual(min, max, locked: locked));
  }

  /// The id of the pane at [local] in the chart, also on its price axis.
  String? paneAt(Offset local) {
    final frame = ChartScene.last(this)?.frame;
    final i = frame?.paneAt(local) ?? frame?.axisAt(local);
    return i == null ? null : panes.panes[i].id;
  }
}
