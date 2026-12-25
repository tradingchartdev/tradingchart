import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:tradingchart_widget/tradingchart_widget.dart';

class _Reads extends Indicator {
  final from = <int>[];
  @override
  String get id => 'reads';
  @override
  String get title => 'Reads';
  @override
  IndicatorPlacement get placement => IndicatorPlacement.overlay;
  @override
  List<PlotSpec> get plots => const [LinePlot(name: 'a', color: 0xFF000000)];
  @override
  void compute(BarData bars, int fromIndex, List<Float64List> out) =>
      from.add(fromIndex);
  @override
  Map<String, Object?> toJson() => {'type': 'reads'};
}

void main() {
  test('a price of a longer bar never computes all of the chart again', () {
    Bar bar(int t) => Bar(time: t, open: 1, high: 1, low: 1, close: 1);
    final x = _Reads();
    final c = TradingChartController(volume: false)
      ..setBars([for (var i = 0; i < 10; i++) bar(1000 + i * 100)])
      ..addIndicator(x);
    addTearDown(c.dispose);
    int last(int? from) {
      c.setOtherBars('reads', const [], from: from);
      return x.from.last;
    }

    expect(last(null), 0);
    expect(last(1450), 4);
    // It began before the first bar, as a month does on a short chart.
    expect(last(500), 1);
    expect(last(1000), 1);
    c.setBars([bar(1000)]);
    expect(last(500), 0);
  });
}
