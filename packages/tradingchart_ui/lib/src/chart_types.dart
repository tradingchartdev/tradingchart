import 'package:tradingchart_widget/tradingchart_widget.dart';

import 'icons.dart';

/// The name and picture of each chart type, in the order of the menu.
const chartTypes = <ChartType, (String, UiIconData)>{
  ChartType.bars: ('Bars', UiIcons.bars),
  ChartType.candles: ('Candles', UiIcons.candles),
  ChartType.hollowCandles: ('Hollow candles', UiIcons.candles),
  ChartType.line: ('Line', UiIcons.line),
  ChartType.lineWithMarkers: ('Line with markers', UiIcons.markers),
  ChartType.stepLine: ('Step line', UiIcons.steps),
  ChartType.area: ('Area', UiIcons.area),
  ChartType.hlcArea: ('HLC area', UiIcons.area),
  ChartType.baseline: ('Baseline', UiIcons.baseline),
  ChartType.columns: ('Columns', UiIcons.columns),
  ChartType.highLow: ('High-low', UiIcons.highLow),
  ChartType.heikinAshi: ('Heikin Ashi', UiIcons.candles),
  ChartType.renko: ('Renko', UiIcons.renko),
  ChartType.range: ('Range bars', UiIcons.range),
};
