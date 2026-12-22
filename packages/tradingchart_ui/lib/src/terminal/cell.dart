import 'package:flutter/widgets.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'compare.dart';
import 'loader.dart';

/// One chart of a terminal while it is in the layout.
final class ChartCell {
  ChartCell(this.index, this.controller, this.loader, this.feed)
      : look = controller.template,
        comparison = controller.comparison;

  /// Its place in the layout, and in the saved charts.
  final int index;
  final TradingChartController controller;

  /// Others for another source.
  ChartLoader loader;
  CompareFeed feed;

  /// Keeps the chart when it moves to another place of the screen.
  final area = GlobalKey();

  /// What was saved last of the chart.
  ChartTemplate look;
  Comparison comparison;

  /// The symbol whose drawings are on the chart.
  String? drawn;

  /// Counts up with every symbol to open and at the end: older answers are
  /// dropped.
  int run = 0;

  /// The first symbol is looked for, could not be found, or there is none.
  LoadStatus? noSymbol;

  /// It was shown, so its symbol is open or on its way.
  bool started = false;

  int? _precision;
  late PriceFormatter _format;

  /// The same function while the precision is the same: the chart makes new
  /// painters for another one.
  PriceFormatter get format {
    final digits = loader.symbol?.precision ?? 2;
    if (digits != _precision) {
      _precision = digits;
      _format = (p) => p.toStringAsFixed(digits);
    }
    return _format;
  }
}
