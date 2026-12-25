import 'dart:math';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:tradingchart_ui/tradingchart_ui.dart';

import 'sample_data.dart';

void main() =>
    runApp(MaterialApp(theme: ThemeData.dark(), home: const CustomIndicator()));

class CustomIndicator extends StatefulWidget {
  const CustomIndicator({super.key});

  @override
  State<CustomIndicator> createState() => _CustomIndicatorState();
}

class _CustomIndicatorState extends State<CustomIndicator> {
  final controller = TradingChartController(pricePrecision: 2);

  @override
  void initState() {
    super.initState();
    // #region use
    controller
      ..setBars(sampleBars())
      ..addIndicator(HighLowBand(20));
    // #endregion
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My own indicator')),
      body: TradingChart(controller: controller),
    );
  }
}

// #region indicator
/// The highest high and the lowest low of the last [period] bars.
class HighLowBand extends Indicator {
  HighLowBand(this.period);

  factory HighLowBand.fromJson(Map<String, Object?> json) =>
      HighLowBand(json['period']! as int);

  final int period;

  @override
  String get id => 'highLowBand_$period';

  /// On the price. For a pane of its own: [IndicatorPlacement.pane].
  @override
  IndicatorPlacement get placement => IndicatorPlacement.overlay;

  @override
  List<PlotSpec> get plots => [
    LinePlot(name: 'High $period', color: 0xFF26C6DA, width: 2),
    LinePlot(name: 'Low $period', color: 0xFFFFA726, width: 2),
  ];

  /// Shades the room between plot 0 and plot 1.
  @override
  List<PlotFill> get fills => const [PlotFill.plots(0, 1, color: 0x1A26C6DA)];

  /// Writes the value of bar i into out[plot][i], from bar [fromIndex] on.
  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) {
    for (var i = fromIndex; i < bars.length; i++) {
      var high = double.nan, low = double.nan;
      if (i >= period - 1) {
        high = bars.high(i);
        low = bars.low(i);
        for (var k = i - period + 1; k < i; k++) {
          high = max(high, bars.high(k));
          low = min(low, bars.low(k));
        }
      }
      out[0][i] = high;
      out[1][i] = low;
    }
  }

  /// For saving. A settings window can be made from it too.
  @override
  Map<String, Object?> toJson() => {'type': 'highLowBand', 'period': period};
}
// #endregion
