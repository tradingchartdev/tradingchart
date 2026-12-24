import 'dart:ui' show Offset, Rect;

import 'package:tradingchart_core/tradingchart_core.dart';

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

  /// How far [price] is from the top of the chart; null when it does not show,
  /// also while another pane hides the prices.
  double? priceToY(double price) {
    final p = _prices;
    if (p == null) return null;
    final y = p.scale.priceToY(price);
    return y >= p.box.top && y < p.box.bottom ? y : null;
  }

  /// The price at [y] from the top of the chart; null outside the prices.
  double? yToPrice(double y) {
    final p = _prices;
    if (p == null || y < p.box.top || y >= p.box.bottom) return null;
    final price = p.scale.yToPrice(y);
    return price.isFinite ? price : null;
  }

  ({Rect box, PriceScale scale})? get _prices {
    final scene = ChartScene.last(this);
    final i = scene?.panes.indexWhere((p) => p.isMain) ?? -1;
    return i < 0
        ? null
        : (box: scene!.frame.panes[i], scale: scene.panes[i].price);
  }
}
