# tradingchart_widget

Fast, customisable financial candlestick charts for Flutter.

- Candles, volume, SMA/EMA overlays, crosshair with axis labels, legend, last-price line
- Pan, fling, pinch, mouse wheel and trackpad zoom anchored at the pointer
- Live updates and on-demand history loading
- Themes and templates as plain JSON
- No dependencies besides Flutter; runs on Android, iOS, web, macOS, Windows and Linux
- Frame cost stays flat from 10k to 200k bars (about 3.7 ms build + raster at p90 on an Apple M1)

## Quick start

```
flutter pub add tradingchart_widget
```

```dart
import 'package:tradingchart_widget/tradingchart_widget.dart';

final controller = TradingChartController(pricePrecision: 5);
controller.setBars(bars);            // List<Bar>, oldest first, UTC ms
controller.addIndicator(Ema(20));

TradingChart(
  controller: controller,
  onNeedHistory: (oldestTime) async =>
      controller.prependBars(await api.barsBefore(oldestTime)),
);

// Live: same time replaces the last bar, a newer time appends.
socket.listen((bar) => controller.updateLast(bar));
```

The package never fetches data: use any REST, WebSocket or other source.

## Formatting prices and times

```dart
// Declare once (top level, static or a State field), not inline in build().
String formatPrice(double p) => '\$${p.toStringAsFixed(2)}';

TradingChart(controller: controller, priceFormatter: formatPrice);
```

A formatter written inline in `build()` is a new function on every rebuild, so
the chart has to rebuild its painters each time. Keep it in one place and the
chart stays at full speed.

## Templates

```dart
final json = jsonEncode(controller.template.toJson());
controller.applyTemplate(ChartTemplate.fromJson(jsonDecode(json), IndicatorRegistry()));
```

## Custom indicators

Implement `Indicator` (fill `out[plot][i]` from `fromIndex` onwards) and register its JSON
`type` with `IndicatorRegistry.register` so templates can rebuild it.

Live demo, guides and benchmarks: https://flutter.tradingchart.dev
