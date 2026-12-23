# tradingchart_indicators

50 technical indicators for [tradingchart_widget](https://pub.dev/packages/tradingchart_widget), in
pure Dart. [tradingchart_ui](https://pub.dev/packages/tradingchart_ui) already includes them, with an
indicator picker and settings.

- All of MetaTrader's standard indicators, with its formulas and first settings
- Live: a tick computes only the last bar
- Every setting is plain JSON, and works as a template on any platform
- Flat prices and missing volume never give infinite values

## Quick start

```dart
import 'package:tradingchart_indicators/tradingchart_indicators.dart';

controller
  ..addIndicator(Bollinger(20))                 // on the chart
  ..addIndicator(Rsi(14, upper: 80, lower: 20)) // in its own pane
  ..addIndicator(Macd(fast: 8, slow: 21));
```

## Indicators

| | |
|---|---|
| Averages | `Wma` `Hma` `Rma` `Dema` `Tema` `Vwma` `AdaptiveAverage` `Vidya` `FractalAverage` |
| Trend | `Bollinger` `Keltner` `Donchian` `Envelopes` `ParabolicSar` `Supertrend` `Ichimoku` `Vwap` `Adx` `Alligator` `Fractals` |
| Oscillators | `Rsi` `Macd` `Stochastic` `StochRsi` `Kdj` `Cci` `WilliamsR` `Roc` `Momentum` `AwesomeOscillator` `Trix` `AcceleratorOscillator` `Gator` `BullsPower` `BearsPower` `DeMarker` `RelativeVigor` `Osma` |
| Volatility | `Atr` `BollingerPercentB` `BollingerWidth` `StandardDeviation` |
| Volume | `Obv` `Mfi` `ChaikinMoneyFlow` `Pvt` `AccumulationDistribution` `ForceIndex` `ChaikinOscillator` `MarketFacilitation` |

`Sma`, `Ema` and `Volume` are in tradingchart_core.

Good to know:

- Exponential averages start from the plain average of their first bars.
- `Vwap` starts again every day, week or month at midnight UTC; `hourOffset` is the
  time zone to use instead: with 2 (UTC+2), days start at 22:00 UTC.
- `Osma` smooths the MACD line with a plain average, as MetaTrader does; the columns of
  `Macd` use an exponential one.
- A dot of `Fractals` is only known two bars later.
- `Vwap` and `Vwma` show nothing where the bars have no volume.

## Saving

```dart
final json = jsonEncode(controller.template.toJson());
controller.applyTemplate(
    ChartTemplate.fromJson(jsonDecode(json), IndicatorRegistry(catalogFactories)));
```

With indicators of your own: `IndicatorRegistry({...catalogFactories, 'mine': Mine.fromJson})`.

## Your own picker

`indicatorCatalog` lists every indicator with an id, a name, a category and a function that makes it:

```dart
for (final e in indicatorCatalog)
  ListTile(title: Text(e.name), onTap: () => controller.addIndicator(e.create())),
```

## Without a chart

Needs tradingchart_core in your pubspec too:

```dart
import 'dart:typed_data';

import 'package:tradingchart_core/tradingchart_core.dart';
import 'package:tradingchart_indicators/tradingchart_indicators.dart';

final bars = BarSeries()..setAll(myBars);
final rsi = Rsi(14);
final out = [
  for (var k = 0; k < rsi.plots.length + rsi.hiddenCount; k++) Float64List(bars.length),
];
rsi.compute(bars, 0, out); // out[0][i] is the RSI at bar i, NaN before it starts
```
